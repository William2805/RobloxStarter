--!strict

-- Diagnóstico optativo em Play. Os modelos e atributos de teste desaparecem ao parar.
local Validacao = {}

function Validacao.Executar(): any
    assert(game:GetService("RunService"):IsRunning(), "Requer Play")
    local jogadores = game:GetService("Players")
    local combate = require(script.Parent.Parent.Services.CombatService)
    local inimigos = require(script.Parent.Parent.Services.EnemyService)
    local parry = require(script.Parent.Parent.Services.Criaturas.ServicoParry)
    local configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental)
    local jogador = assert(jogadores:GetPlayers()[1], "Jogador ausente")
    local personagem = assert(jogador.Character)
    local humanoide = assert(personagem:FindFirstChildOfClass("Humanoid"))
    local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
    local sala = workspace.RUM_RuntimeDungeon.Encounter_03_Arena
    local identificador = "ValidacaoElemental"
    local resultados = {}
    inimigos:EncerrarEncontro("Encounter_03") -- Evita sobrepor o chefe aguardando ao espécime temporário.
    local modelo = inimigos:CriarEncontro({
        EncounterId = identificador,
        SocketId = identificador,
        Room = sala,
        RoomBounds = sala.RoomBounds,
        EnemyAnchor = sala.EnemyAnchor,
        LootAnchor = sala.LootAnchor,
        AguardarOcupante = true,
        Ocupante = jogador,
    }, "CaveGuardian", function() end)
    assert(modelo, "Encontro de teste já existe")
    local raizMonstro = modelo.PrimaryPart :: BasePart
    local monstro = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
    local invulnerabilidade = personagem:FindFirstChildOfClass("ForceField")
    if invulnerabilidade then
        invulnerabilidade:Destroy()
    end
    humanoide.MaxHealth = 10000
    humanoide.Health = 10000

    local function posicionar(distancia: number)
        local posicao = raizMonstro.Position + raizMonstro.CFrame.LookVector * distancia
        personagem:PivotTo(CFrame.lookAt(posicao, raizMonstro.Position))
    end
    local sucesso, erro = xpcall(function()
        task.wait(1)
        posicionar(6)
        raiz.Anchored = true
        assert(inimigos:AtivarEncontro(identificador, jogador))
        combate:DefinirBloqueio(jogador, false)
        -- Entrada ainda está em reprodução: dano deve cancelar sua ação e atordoar.
        task.wait(0.15)
        assert(inimigos:AplicarDano(modelo, 1, jogador))
        assert(modelo:GetAttribute("Atordoado") == true)
        local prazo = modelo:GetAttribute("AtordoadoAte")
        assert(math.abs(prazo - os.clock() - 1) < 0.1)
        resultados.StunUmSegundo = true
        local limite = os.clock() + 20
        repeat
            posicionar(6)
            task.wait(0.1)
        until modelo:GetAttribute("ComboAtivo") or os.clock() > limite
        assert(modelo:GetAttribute("ComboAtivo"), "Combo não iniciado")
        local vida = monstro.Health
        inimigos:AplicarDano(
            modelo,
            1,
            jogador,
            { Direction = Vector3.zAxis, Knockback = 0, Variante = "Normal" }
        )
        assert(
            monstro.Health == vida - 1
                and modelo:GetAttribute("Atordoado") ~= true
                and modelo:GetAttribute("Ragdoll") ~= true
        )
        resultados.ComboNaoInterrompido = true
        -- Resolver diretamente permite testar os limites sem depender do sorteio da IA.
        local combo = modelo:GetAttribute("ComboElemental")
        local golpe = { Dano = 15, Alcance = 25, Combo = combo, ParryPermitido = true }
        combate:DefinirBloqueio(jogador, false)
        combate:DefinirBloqueio(jogador, true)
        local inicio = jogador:GetAttribute("InicioDefesaServidor")
        combate:DefinirBloqueio(jogador, true)
        assert(jogador:GetAttribute("InicioDefesaServidor") == inicio)
        for quantidade = 1, 4 do
            local resultado = combate:ResolverImpactoDetalhado(modelo, personagem, golpe)
            assert(resultado.Resultado == "Parry" and resultado.Dano == 0)
            assert(math.abs(parry.Obter(jogador, modelo, os.clock()) - quantidade * 0.1) < 0.0001)
        end
        resultados.ParryEBonus40 = true
        task.wait(0.22)
        local bloqueio = combate:ResolverImpactoDetalhado(modelo, personagem, golpe)
        assert(bloqueio.Resultado == "Bloqueio")
        resultados.DefesaMantidaNaoRenova = true
        modelo:SetAttribute("Bloqueando", true)
        local vidaAntes = monstro.Health
        local bloqueado =
            combate:ResolverImpactoDetalhado(personagem, modelo, { Dano = 10, Alcance = 25 })
        assert(
            bloqueado.Resultado == "Bloqueio"
                and monstro.Health == vidaAntes
                and parry.Obter(jogador, modelo, os.clock()) == 0.4
        )
        modelo:SetAttribute("Bloqueando", false)
        local acertou =
            combate:ResolverImpactoDetalhado(personagem, modelo, { Dano = 10, Alcance = 25 })
        assert(acertou.Resultado == "Acerto" and math.abs(acertou.Dano - 14) < 0.001)
        assert(parry.Obter(jogador, modelo, os.clock()) == 0)
        resultados.ConsumoSomenteAoCausarDano = true
        golpe.ignoraBloqueio = true
        golpe.QuebraBloqueio = true
        golpe.Finalizador = true
        local quarto = combate:ResolverImpactoDetalhado(modelo, personagem, golpe)
        assert(quarto.Resultado == "Acerto" and quarto.Dano == 15)
        resultados.QuartoRompeDefesa = true
        local osso = modelo:FindFirstChild("Deformacao_Hand_R_1", true) :: Bone
        resultados.AnimacaoDeforma = osso.Transform.Position.Magnitude > 0.01
        assert(resultados.AnimacaoDeforma, "Clipes não estão deformando o rig")
        inimigos:EncerrarEncontro(identificador)
        assert(modelo.Parent == nil and parry.Obter(jogador, modelo, os.clock()) == 0)
        resultados.EncerramentoCancela = true
    end, debug.traceback)
    raiz.Anchored = false
    inimigos:EncerrarEncontro(identificador)
    resultados.Sucesso = sucesso
    resultados.Erro = if sucesso then nil else tostring(erro)
    workspace:SetAttribute("ValidacaoElemental", game.HttpService:JSONEncode(resultados))
    return resultados
end

function Validacao.ValidarCombo(modalidade: string?): any
    assert(game:GetService("RunService"):IsRunning(), "Requer Play")
    local configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental)
    local servicos = script.Parent.Parent.Services
    local combate = require(servicos.CombatService)
    local inimigos = require(servicos.EnemyService)
    local Cerebro = require(servicos.Criaturas.CerebroCriatura)
    local Animador = require(servicos.EnemyAnimator)
    local definicao =
        require(game.ReplicatedStorage.Shared.Definitions.EnemyDefinitions).ObterPorId(
            "CaveGuardian"
        )
    local jogador = game.Players:GetPlayers()[1]
    local personagem = jogador.Character
    local limiteRecuperacao = os.clock() + 10
    while
        os.clock() < limiteRecuperacao
        and (
            jogador:GetAttribute("Ragdoll")
            or jogador:GetAttribute("Atordoado")
            or combate:EstaInvulneravel(jogador)
        )
    do
        task.wait(0.05)
    end
    assert(
        not jogador:GetAttribute("Ragdoll") and not jogador:GetAttribute("Atordoado"),
        "Jogador ainda se recuperando do teste anterior"
    )
    local sala = workspace.RUM_RuntimeDungeon.Encounter_01_Arena
    inimigos:EncerrarEncontro("Encounter_01")
    local modelo = game.ServerStorage.Content.Props.Creatures.CaveGuardian:Clone()
    modelo.Name = "EspecimeComboElemental"
    modelo.Parent = workspace
    modelo:PivotTo(sala.EnemyAnchor.CFrame * CFrame.new(0, 2.49, 0))
    modelo.PrimaryPart.Anchored = true
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    local animador = Animador.novo(modelo, humanoide, definicao.Animations)
    assert(animador:CarregarClipes(configuracao.Clipes))
    local estado = {
        Model = modelo,
        Definition = definicao,
        Animator = animador,
        Alive = true,
        RoomBounds = sala.RoomBounds,
    }
    local contatos = {}
    local clipes = {}
    local controlador = Cerebro.Novo(estado, {
        Remoto = game.ReplicatedStorage.Remotes.RequestAbility,
        ValidarAlvo = function()
            return true
        end,
        Resolver = function(atacante, alvo, impacto)
            local resultado = combate:ResolverImpactoDetalhado(atacante, alvo, impacto)
            table.insert(
                contatos,
                { Tempo = os.clock(), Resultado = resultado.Resultado, Dano = resultado.Dano }
            )
            return resultado
        end,
    })
    local trilha = humanoide.Animator.AnimationPlayed:Connect(function(ativa)
        table.insert(clipes, { Nome = ativa.Name, Tempo = os.clock() })
    end)
    local raiz = personagem.HumanoidRootPart
    local vida = personagem.Humanoid
    vida.MaxHealth = 10000
    vida.Health = 10000
    local protecao = personagem:FindFirstChildOfClass("ForceField")
    if protecao then
        protecao:Destroy()
    end
    combate:DefinirBloqueio(jogador, false)
    local limite = os.clock() + 5
    while not animador:ClipesProntos(configuracao.Clipes) and os.clock() < limite do
        task.wait(0.05)
    end
    raiz.Anchored = true
    local posicaoInicial = modelo.PrimaryPart.Position
    local posicaoAlvo = posicaoInicial
        + modelo.PrimaryPart.CFrame.LookVector * (if modalidade == "Dash" then 7 else 5)
    personagem:PivotTo(CFrame.lookAt(posicaoAlvo, posicaoInicial))
    local inicio = os.clock()
    if modalidade == "Dash" then
        modelo.PrimaryPart.Anchored = false
        modelo.PrimaryPart:SetNetworkOwner(nil)
        local plano = assert(
            controlador.Movimento:PlanejarFlanco(raiz),
            "Flanco indisponível na arena livre"
        )
        controlador.Executor:Dash(plano, personagem)
    else
        controlador.Executor:ComboM(personagem)
    end
    while
        controlador.Executor.Ativo
        and os.clock() - inicio < 6
        and (modalidade ~= "Dash" or controlador.Estado == "Dash")
    do
        if modalidade ~= "Dash" then
            local posicao = modelo.PrimaryPart.Position + modelo.PrimaryPart.CFrame.LookVector * 5
            personagem:PivotTo(CFrame.lookAt(posicao, modelo.PrimaryPart.Position))
        end
        task.wait(0.02)
    end
    local duracao = os.clock() - inicio
    local posicaoFinal = modelo.PrimaryPart.Position
    local dentro = controlador.Movimento:Dentro(posicaoFinal)
    local atras = (posicaoFinal - raiz.Position).Unit:Dot(-raiz.CFrame.LookVector)
    local esquivaEncerrada = modelo:GetAttribute("EsquivaElementalAte") == nil
    local encadeouCombo = controlador.Estado == "Combo"
        and modelo:GetAttribute("ComboAtivo") == true
    controlador:Destruir()
    trilha:Disconnect()
    animador:Destruir()
    modelo:Destroy()
    raiz.Anchored = false
    if modalidade == "Dash" then
        local deslocamento = (posicaoFinal - posicaoInicial).Magnitude
        local resultado = {
            Duracao = duracao,
            Deslocamento = deslocamento,
            SetorTraseiro = atras,
            Dentro = dentro,
            EsquivaEncerrada = esquivaEncerrada,
            EncadeouCombo = encadeouCombo,
            Sucesso = math.abs(duracao - 0.5) < 0.15
                and deslocamento > 1
                and deslocamento < 17
                and dentro
                and esquivaEncerrada
                and encadeouCombo,
        }
        workspace:SetAttribute("ValidacaoDashElemental", game.HttpService:JSONEncode(resultado))
        return resultado
    end
    local danoConfirmado = 0
    for _, contato in contatos do
        danoConfirmado += contato.Dano
    end
    local ordemCorreta = true
    for indice = 1, 4 do
        if not clipes[indice] or clipes[indice].Nome ~= "m" .. indice then
            ordemCorreta = false
        end
    end
    -- Regeneração do Humanoid pode ocorrer entre golpes; somam-se perdas efetivas confirmadas.
    local resultado = {
        Contatos = contatos,
        Clipes = clipes,
        Duracao = duracao,
        DanoConfirmado = danoConfirmado,
        Vida = vida.Health,
        Sucesso = #contatos == 4 and danoConfirmado == 60 and ordemCorreta and math.abs(
            duracao - 4.5
        ) < 0.3,
    }
    workspace:SetAttribute("ValidacaoComboCompleto", game.HttpService:JSONEncode(resultado))
    return resultado
end

return Validacao

--!strict

return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local servicos = script.Parent.Parent.Services:Clone()
    servicos.Name = "TesteAtaquesKitServidor"
    servicos.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte = servicos.CombatService.Source
        fonte = fonte:gsub(
            "local AnimadorAtaquesServidor = [^\n]+",
            "local AnimadorAtaquesServidor = ambiente.Animador"
        )
        fonte = fonte:gsub("local ServicoDash = [^\n]+", "local ServicoDash = ambiente.Dash")
        fonte = fonte:gsub(
            "local InventoryService: any = nil",
            "local InventoryService = ambiente.Inventario"
        )
        fonte =
            fonte:gsub("local RemotoCombate: RemoteEvent", "local RemotoCombate = ambiente.Remoto")
        fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo")
        fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
        servicos.CombatService.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        local adiados = {}
        local reproducoes = 0
        local confirmacoes = 0
        local equipada = true
        local definicao = require(
            game:GetService("ReplicatedStorage").Shared.Definitions.WeaponDefinitions
        ).ObterPorNivel(1)
        local ambiente: any = {
            Tempo = 10,
            Adiar = function(tempo: number, retorno: any)
                table.insert(adiados, { Tempo = tempo, Retorno = retorno })
            end,
            Animador = {
                Reproduzir = function()
                    reproducoes += 1
                    return true
                end,
                Parar = function() end,
            },
            Dash = {
                PermiteAtaque = function()
                    return false
                end,
                ObterFimDash = function()
                    return nil
                end,
                Liberar = function() end,
            },
            Inventario = {
                ObterDefinicaoArmaEquipada = function()
                    return if equipada then definicao else nil
                end,
            },
            Remoto = {
                FireClient = function()
                    assert(reproducoes > 0)
                    confirmacoes += 1
                end,
                FireAllClients = function()
                    assert(reproducoes > 0)
                end,
            },
        }
        local combate = require(servicos.CombatService)(ambiente)
        local personagem = Instance.new("Model")
        personagem.Parent = servicos
        local ferramenta = Instance.new("Tool")
        ferramenta.Parent = personagem
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Parent = personagem
        local jogador: any = {
            Parent = game:GetService("Players"),
            Character = personagem,
            GetAttribute = function(_jogador: any, nome: string)
                return personagem:GetAttribute(nome)
            end,
            SetAttribute = function(_jogador: any, nome: string, valor: any)
                personagem:SetAttribute(nome, valor)
            end,
        }
        local valido: (() -> boolean)? = nil
        local aplicar: ((Model) -> boolean)? = nil
        local posicaoConsulta: Vector3? = nil
        local direcaoImpacto: Vector3? = nil
        local obterFrenteAtaque: (() -> Vector3)? = nil
        combate.IniciarHitboxJogador = function(
            _combate: any,
            _jogador: any,
            frontal: boolean,
            predicado: any,
            retorno: any,
            _aoEncerrar: any,
            obterFrente: () -> Vector3
        )
            obterFrenteAtaque = obterFrente
            assert(not frontal)
            valido = predicado
            aplicar = retorno
            posicaoConsulta = raiz.Position
        end
        combate.ResolverImpacto = function(
            _combate: any,
            _atacante: Model,
            _alvo: Model,
            impacto: any
        )
            direcaoImpacto = impacto.Direcao
            return true
        end
        assert(combate:TentarAtaqueBasico(jogador, Vector3.zAxis, 1))
        assert(reproducoes == 1 and confirmacoes == 1 and posicaoConsulta == nil)
        assert(
            adiados[1].Tempo == 0.2,
            "Janela de acerto compartilha o preparo da animacao no servidor"
        )
        raiz.CFrame = CFrame.new(10, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
        ambiente.Tempo = 10.2
        adiados[1].Retorno()
        assert(
            posicaoConsulta == raiz.Position,
            "Consulta usa a posicao atual, nao a posicao do clique"
        )
        assert(
            not raiz:FindFirstChild("AvancoAtaque") and not raiz:FindFirstChild("ApoioAvancoAtaque"),
            "M1 nao cria impulso de avanco"
        )
        assert(
            not personagem:GetAttribute("RecuperandoAtaque") and humanoide.WalkSpeed > 0,
            "M1 comum nao bloqueia caminhada por avanco"
        )
        assert(valido and aplicar)
        local estaValido = valido :: () -> boolean
        local aoAlvo = aplicar :: (Model) -> boolean
        assert(estaValido())
        assert(obterFrenteAtaque)
        local frenteValidada = obterFrenteAtaque :: () -> Vector3
        assert(
            aoAlvo(personagem) and direcaoImpacto and direcaoImpacto:Dot(frenteValidada()) > 0.99,
            "Impacto usa a orientacao validada do ataque"
        )
        equipada = false
        assert(not estaValido(), "Desequipar invalida a hitbox imediatamente")
        equipada = true
        ferramenta.Parent = servicos
        assert(
            not estaValido(),
            "Trocar a instancia da arma invalida golpe mesmo com mesmo identificador"
        )
        ferramenta.Parent = personagem
        combate:InterromperJogador(jogador)
        assert(not estaValido(), "Stun ou ragdoll invalida a geracao do ataque")
    end)
    servicos:Destroy()
    assert(sucesso, erro)
end

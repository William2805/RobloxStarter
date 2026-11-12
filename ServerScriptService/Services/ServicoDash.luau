--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Ciclo = game:GetService("RunService")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local ConfiguracaoAtaques = require(Armazenamento.Shared.Config.ConfiguracaoAtaques)
local Combate = require(Armazenamento.Shared.Config.CombatConfig)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local RegrasCombate = require(Armazenamento.Shared.Combat.CombatRules)
local AnimadorDash = require(script.Parent.AnimadorDash)

local ServicoDash = {}
local servicoCombate: any
local inventario: any
local remoto: RemoteEvent
local ativos: { [Player]: any } = {}
local proximoIdentificador = 0

function ServicoDash.PodeAntecipar(jogador: Player, estado: any): boolean
    local dash = ativos[jogador]
    return dash ~= nil
        and dash.Estado == estado
        and dash.Modalidade == "Frente"
        and not dash.Cancelado
        and os.clock() >= dash.TerminaEm - Configuracao.JanelaAntecipacao
end

function ServicoDash.PermiteAtaque(jogador: Player, estado: any): boolean
    local dash = ativos[jogador]
    return dash ~= nil
        and not dash.Cancelado
        and dash.Estado == estado
        and estado.Action == "Dodging"
        and Regras.PermiteAtaque(dash.Modalidade)
        and os.clock() < dash.TerminaEm
end

function ServicoDash.RegistrarAtaque(jogador: Player, estado: any)
    local dash = ativos[jogador]
    if dash and dash.Estado == estado then
        dash.Atacando = true
    end
end

function ServicoDash.ObterFimDash(jogador: Player, estado: any): number?
    local dash = ativos[jogador]
    return if dash and not dash.Cancelado and dash.Estado == estado then dash.TerminaEm else nil
end

function ServicoDash.Inicializar(
    combate: any,
    servicoInventario: any,
    _inimigos: any,
    evento: RemoteEvent
)
    servicoCombate = combate
    inventario = servicoInventario
    remoto = evento
end

function ServicoDash.AjustarDirecao(jogador: Player, valor: any, identificador: any)
    local dash = ativos[jogador]
    local direcao = Regras.ObterDirecaoHorizontal(valor)
    if
        not dash
        or dash.Cancelado
        or not direcao
        or not Regras.IdentificadorCorresponde(identificador, dash.Identificador)
    then
        return
    end
    if not dash.EstaValido() or os.clock() >= dash.TerminaEm then
        return
    end
    if os.clock() - dash.AtualizadoEm < Configuracao.IntervaloDirecao then
        return
    end
    dash.AtualizadoEm = os.clock()
    dash.Direcao = direcao
end

function ServicoDash.Liberar(jogador: Player)
    local dash = ativos[jogador]
    if dash then
        dash.Encerrar("Interrompido")
    end
end

function ServicoDash.Parar()
    local jogadores = {}
    for jogador in ativos do
        table.insert(jogadores, jogador)
    end
    for _, jogador in jogadores do
        ServicoDash.Liberar(jogador)
    end
end

function ServicoDash.Tentar(
    jogador: Player,
    valor: any,
    modalidade: any,
    estado: any,
    estadoValido: () -> boolean,
    solicitacao: number?,
    evasivo: boolean?
): boolean
    local direcao = Regras.ObterDirecaoHorizontal(valor)
    if
        not direcao
        or not Regras.ModalidadeValida(modalidade)
        or (evasivo and not Regras.PermiteEvasivo(modalidade))
    then
        return false
    end
    local personagem = jogador.Character
    local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
    local agora = os.clock()
    if
        not personagem
        or not humanoide
        or not raiz
        or not raiz:IsA("BasePart")
        or ativos[jogador]
        or jogador:GetAttribute("RecuperandoCombo")
        or jogador:GetAttribute("Atordoado")
        or jogador:GetAttribute("Bloqueando")
        or raiz.Anchored
        or humanoide.Sit
        or humanoide.PlatformStand
        or not RegrasCombate.podeEsquivar(
            humanoide.Health > 0,
            jogador:GetAttribute("Ragdoll") == true,
            jogador:GetAttribute("CarryingVulnerableCargo") == true,
            estado.ActionEndsAt,
            if evasivo then 0 else estado.RecargasDash[Regras.ObterGrupoRecarga(modalidade)],
            agora
        )
    then
        return false
    end
    if not raiz:CanSetNetworkOwnership() then
        return false
    end
    raiz:SetNetworkOwner(jogador)
    local armaInicial = inventario:ObterDefinicaoArmaEquipada(jogador)
    estado.Generation += 1
    local geracao = estado.Generation
    local frontal = modalidade == "Frente"
    local inicioServidor = Mundo:GetServerTimeNow()
    proximoIdentificador += 1
    local dash: any = {
        Modalidade = modalidade,
        Direcao = direcao,
        Frente = Regras.ObterFrenteCamera(raiz.CFrame.LookVector, direcao),
        Estado = estado,
        Atacando = false,
        TerminaEm = agora + Regras.ObterDuracaoTotal(modalidade),
        Cancelado = false,
        Identificador = proximoIdentificador,
        AtualizadoEm = agora,
    }
    local conexao: RBXScriptConnection? = nil
    local hitbox: any = nil
    local trilha: AnimationTrack? = nil
    local ultimaPosicao = raiz.Position
    local ultimaObservacao = agora
    local golpeIniciado = false
    local inicioGolpe = 0
    local danoIniciado = false
    local ultimaConsultaContato = agora
    local ultimaOrientacao = agora

    local function valido(): boolean
        local armaAtual = inventario:ObterDefinicaoArmaEquipada(jogador)
        return not dash.Cancelado
            and estadoValido()
            and jogador.Character == personagem
            and personagem.Parent ~= nil
            and raiz.Parent ~= nil
            and humanoide.Health > 0
            and not humanoide.Sit
            and not humanoide.PlatformStand
            and not jogador:GetAttribute("Ragdoll")
            and not jogador:GetAttribute("Atordoado")
            and not jogador:GetAttribute("Bloqueando")
            and not jogador:GetAttribute("CarryingVulnerableCargo")
            and (not armaInicial or (armaAtual ~= nil and armaAtual.Id == armaInicial.Id))
            and Regras.MantemDash(
                geracao,
                estado.Generation,
                modalidade,
                dash.Atacando,
                estado.Action
            )
    end

    local function encerrar(motivo: string)
        if dash.Cancelado then
            return
        end
        dash.Cancelado = true
        if conexao then
            conexao:Disconnect()
        end
        if hitbox then
            hitbox.Encerrar()
        end
        if trilha then
            AnimadorDash.Parar(trilha)
        end
        if ativos[jogador] == dash then
            ativos[jogador] = nil
        end
        if jogador.Character == personagem then
            jogador:SetAttribute("DashEmAtaque", false)
            jogador:SetAttribute("GiroRecuperacaoDash", false)
            if estadoValido() then
                if estado.Action == "Dodging" then
                    estado.Action = "Idle"
                    estado.ActionEndsAt = os.clock()
                    jogador:SetAttribute("CombatAction", "Idle")
                end
                estado.InvulnerableStartsAt = 0
                estado.InvulnerableEndsAt = 0
            end
            servicoCombate:AtualizarMovimento(jogador)
        end
        remoto:FireAllClients(
            "DashEncerrado",
            jogador,
            modalidade,
            inicioServidor,
            dash.Identificador,
            motivo,
            personagem
        )
    end
    dash.EstaValido = valido
    dash.Encerrar = encerrar
    ativos[jogador] = dash
    if frontal then
        estado.ComboStage = 0
        estado.ComboExpiresAt = 0
        jogador:SetAttribute("ComboStage", 0)
    end
    estado.Action = "Dodging"
    estado.ActionEndsAt = dash.TerminaEm
    Regras.RegistrarUso(estado.RecargasDash, modalidade, agora)
    estado.InvulnerableStartsAt = agora + Combate.Dodge.IFrameDelay
    estado.InvulnerableEndsAt = estado.InvulnerableStartsAt + Combate.Dodge.IFrameDuration
    jogador:SetAttribute("CombatAction", "Dodging")
    jogador:SetAttribute("GiroRecuperacaoDash", false)
    remoto:FireAllClients(
        "DashIniciado",
        jogador,
        modalidade,
        inicioServidor,
        dash.Identificador,
        direcao,
        personagem,
        solicitacao
    )
    conexao = Ciclo.Heartbeat:Connect(function()
        if not valido() then
            encerrar("Interrompido")
            return
        end
        local agoraOrientacao = os.clock()
        if frontal then
            dash.Frente = Regras.SuavizarDirecao(
                dash.Frente,
                dash.Direcao,
                agoraOrientacao - ultimaOrientacao
            )
        end
        ultimaOrientacao = agoraOrientacao
        local tempo = agoraOrientacao - agora
        local posicao = raiz.Position
        local passo =
            Vector3.new(posicao.X - ultimaPosicao.X, 0, posicao.Z - ultimaPosicao.Z).Magnitude
        if
            not Regras.PosicaoValida(posicao)
            or not Regras.ValidarDeslocamento(
                modalidade,
                tempo,
                os.clock() - ultimaObservacao,
                0,
                passo,
                humanoide.WalkSpeed
            )
        then
            -- Cancela um impulso invalido. Colisao comum nunca reposiciona o personagem.
            if raiz:CanSetNetworkOwnership() then
                raiz:SetNetworkOwner(nil)
            end
            raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
            encerrar("MovimentoInvalido")
            task.delay(Configuracao.ToleranciaReplicacao, function()
                if raiz.Parent and not ativos[jogador] and raiz:CanSetNetworkOwnership() then
                    raiz:SetNetworkOwnershipAuto()
                end
            end)
            return
        end
        if passo > 0.001 then
            ultimaPosicao = posicao
            ultimaObservacao = os.clock()
        end
        if frontal and not golpeIniciado and tempo >= Configuracao.InicioContatoFrontal then
            local contato = false
            if os.clock() - ultimaConsultaContato >= Configuracao.IntervaloDirecao then
                ultimaConsultaContato = os.clock()
                contato = servicoCombate:ConsultarContatoDash(jogador)
            end
            if contato or tempo >= Configuracao.TempoAcerto then
                golpeIniciado = true
                inicioGolpe = os.clock()
                dash.TerminaEm = inicioGolpe
                    + math.max(Configuracao.DuracaoAnimacaoGolpeFrontal, Configuracao.DuracaoAtaque)
                estado.ActionEndsAt = dash.TerminaEm
                jogador:SetAttribute("DashEmAtaque", true)
                servicoCombate:AtualizarMovimento(jogador)
                trilha = AnimadorDash.IniciarGolpe(personagem)
                remoto:FireAllClients(
                    "DashContato",
                    jogador,
                    modalidade,
                    Mundo:GetServerTimeNow(),
                    dash.Identificador,
                    nil,
                    personagem
                )
            end
        end
        -- O contato inicia a animacao; o dano aguarda a pose de impacto do nosso clipe.
        if
            frontal
            and golpeIniciado
            and not danoIniciado
            and os.clock() >= inicioGolpe + Configuracao.MarcadorGolpe
        then
            danoIniciado = true
            hitbox = servicoCombate:IniciarHitboxJogador(
                jogador,
                true,
                valido,
                function(alvo: Model): boolean
                    if not armaInicial then
                        return false
                    end
                    return servicoCombate:ResolverImpacto(personagem, alvo, {
                        Dano = armaInicial.Damage,
                        Direcao = dash.Frente,
                        Alcance = ConfiguracaoAtaques.AlcanceValidacao,
                    })
                end,
                function(acertou: boolean)
                    if not valido() then
                        return
                    end
                    local fimAnimacao = inicioGolpe + Configuracao.DuracaoAnimacaoGolpeFrontal
                    dash.TerminaEm = math.max(
                        dash.TerminaEm,
                        if acertou
                            then fimAnimacao
                            else os.clock() + Configuracao.RecuperacaoErroFrontal
                    )
                    estado.ActionEndsAt = dash.TerminaEm
                    jogador:SetAttribute("DashEmAtaque", true)
                    jogador:SetAttribute("GiroRecuperacaoDash", true)
                    servicoCombate:AtualizarMovimento(jogador)
                    if trilha then
                        AnimadorDash.Recuperar(trilha, math.max(0, dash.TerminaEm - os.clock()))
                    end
                    remoto:FireAllClients(
                        "DashRecuperacao",
                        jogador,
                        modalidade,
                        Mundo:GetServerTimeNow(),
                        dash.Identificador,
                        dash.TerminaEm - os.clock(),
                        personagem
                    )
                end,
                function(): Vector3
                    return dash.Frente
                end
            )
        end
        if os.clock() >= dash.TerminaEm then
            -- A consulta final encerra antes de decidir a recuperacao por erro.
            if hitbox then
                hitbox.Encerrar()
            end
            if os.clock() >= dash.TerminaEm then
                encerrar("Concluido")
            end
        end
    end)
    return true
end

return ServicoDash

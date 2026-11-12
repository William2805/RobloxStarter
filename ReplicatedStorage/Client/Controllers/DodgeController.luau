--!strict

local Acoes = game:GetService("ContextActionService")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Entrada = game:GetService("UserInputService")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Animador = require(script.Parent.Parent.Animators.DodgeAnimator)
local Ataques = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local Movimento = require(script.Parent.MovimentoDash)
local remoto = Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
local Preparador = require(script.Parent.PreparadorAnimacoes)

local ControladorEsquiva = {}
local iniciado = false
local recargas = { Curto = 0, Frontal = 0 }
local proximaSolicitacao = 0
local pendente: { Identificador: number, Grupo: "Curto" | "Frontal", PrazoAnterior: number, Personagem: Model }? =
    nil
local identificadores: { [Player]: number } = {}
local encerrados: { [Player]: boolean } = {}
local ultimaFrente = Vector3.new(0, 0, -1)
local conexoes: { RBXScriptConnection } = {}
local interfaceEvasivo: ScreenGui? = nil
local controlesMovimento: any = nil

local function obterFrente(): Vector3
    local camera = Mundo.CurrentCamera
    local personagem = Jogadores.LocalPlayer.Character
    local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
    if not camera and raiz and raiz:IsA("BasePart") then
        ultimaFrente = Regras.ObterFrenteCamera(raiz.CFrame.LookVector, ultimaFrente)
    else
        ultimaFrente =
            Regras.ObterFrenteCamera(if camera then camera.CFrame.LookVector else nil, ultimaFrente)
    end
    return ultimaFrente
end

local function processarEsquiva(
    _nome: string,
    estado: Enum.UserInputState
): Enum.ContextActionResult
    if Entrada:GetFocusedTextBox() then
        return Enum.ContextActionResult.Pass
    end
    if estado ~= Enum.UserInputState.Begin then
        return Enum.ContextActionResult.Sink
    end
    local jogador = Jogadores.LocalPlayer
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    if jogador:GetAttribute("Ragdoll") then
        if
            not personagem
            or not humanoide
            or humanoide.Health <= 0
            or personagem:GetAttribute("AgarradoElemental")
            or jogador:GetAttribute("CarryingVulnerableCargo")
            or Mundo:GetServerTimeNow() < (jogador:GetAttribute("EvasivoDisponivelEm") or 0)
        then
            return Enum.ContextActionResult.Sink
        end
        local frente = obterFrente()
        local movimento = humanoide.MoveDirection
        if controlesMovimento then
            local entradaMovimento = controlesMovimento:GetMoveVector()
            movimento = frente * -entradaMovimento.Z
                + frente:Cross(Vector3.yAxis) * entradaMovimento.X
        end
        -- PlatformStand pode zerar MoveDirection; as teclas continuam indicando a intenção.
        local lateral = (if Entrada:IsKeyDown(Enum.KeyCode.D) then 1 else 0)
            - (if Entrada:IsKeyDown(Enum.KeyCode.A) then 1 else 0)
        local longitudinal = (if Entrada:IsKeyDown(Enum.KeyCode.W) then 1 else 0)
            - (if Entrada:IsKeyDown(Enum.KeyCode.S) then 1 else 0)
        if lateral ~= 0 or longitudinal ~= 0 then
            movimento = frente * longitudinal + frente:Cross(Vector3.yAxis) * lateral
        end
        local modalidade = Regras.ObterModalidade(movimento, frente)
        if not Regras.PermiteEvasivo(modalidade) then
            return Enum.ContextActionResult.Sink
        end
        proximaSolicitacao += 1
        remoto:FireServer(
            "Dodge",
            Regras.ObterDirecao(frente, modalidade),
            modalidade,
            proximaSolicitacao
        )
        return Enum.ContextActionResult.Sink
    end
    if
        not personagem
        or not Preparador.EstaPronto(personagem)
        or not humanoide
        or humanoide.Health <= 0
        or humanoide.Sit
        or jogador:GetAttribute("RecuperandoCombo")
        or jogador:GetAttribute("Ragdoll")
        or jogador:GetAttribute("CarryingVulnerableCargo")
        or jogador:GetAttribute("InventarioAberto")
        or jogador:GetAttribute("CombatAction") ~= "Idle"
        or Ataques.EstaOcupado()
        or Animador.EstaOcupado()
        or pendente ~= nil
    then
        return Enum.ContextActionResult.Sink
    end
    local frente = obterFrente()
    local modalidade = Regras.ObterModalidade(humanoide.MoveDirection, frente)
    local agora = os.clock()
    if not Regras.RecargaDisponivel(recargas, modalidade, agora) then
        return Enum.ContextActionResult.Sink
    end
    local grupo = Regras.ObterGrupoRecarga(modalidade)
    proximaSolicitacao += 1
    pendente = {
        Identificador = proximaSolicitacao,
        Grupo = grupo,
        PrazoAnterior = recargas[grupo],
        Personagem = personagem,
    }
    Regras.RegistrarUso(recargas, modalidade, agora)
    if modalidade == "Frente" then
        Ataques.ReiniciarCombo()
    end
    local identificadorPrevisto = proximaSolicitacao
    local inicio = Mundo:GetServerTimeNow()
    Movimento.Iniciar(
        personagem,
        modalidade,
        inicio,
        -proximaSolicitacao,
        Regras.ObterDirecao(frente, modalidade)
    )
    Animador.Registrar(personagem, modalidade, inicio)
    task.delay(2, function()
        if
            pendente
            and pendente.Identificador == identificadorPrevisto
            and pendente.Personagem == personagem
        then
            recargas[pendente.Grupo] = pendente.PrazoAnterior
            pendente = nil
            Movimento.Parar(false)
            Animador.Parar(personagem)
        end
    end)
    remoto:FireServer(
        "Dodge",
        Regras.ObterDirecao(frente, modalidade),
        modalidade,
        proximaSolicitacao
    )
    return Enum.ContextActionResult.Sink
end

function ControladorEsquiva.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local jogador = Jogadores.LocalPlayer
    task.spawn(function()
        local scriptsJogador = jogador:WaitForChild("PlayerScripts")
        local modulo = scriptsJogador:WaitForChild("PlayerModule", 5)
        if modulo and modulo:IsA("ModuleScript") then
            local sucesso, biblioteca = pcall(require, modulo)
            if
                sucesso
                and typeof(biblioteca) == "table"
                and typeof(biblioteca.GetControls) == "function"
            then
                if iniciado then
                    controlesMovimento = biblioteca:GetControls()
                end
            end
        end
    end)
    local interface = Instance.new("ScreenGui")
    interface.Name = "IndicadorEvasivo"
    interface.ResetOnSpawn = false
    interface.Parent = jogador:WaitForChild("PlayerGui")
    interfaceEvasivo = interface
    local indicador = Instance.new("TextLabel")
    indicador.Name = "Recarga"
    indicador.AnchorPoint = Vector2.new(0.5, 1)
    indicador.Position = UDim2.new(0.5, 0, 1, -5)
    indicador.Size = UDim2.fromOffset(180, 24)
    indicador.BackgroundTransparency = 1
    indicador.TextColor3 = Color3.fromRGB(221, 190, 120)
    indicador.TextStrokeTransparency = 0.35
    indicador.TextSize = 16
    indicador.Font = Enum.Font.Garamond
    indicador.Parent = interface
    table.insert(
        conexoes,
        remoto.OnClientEvent:Connect(
            function(
                acao: string,
                jogador: Player,
                modalidade: string,
                inicio: number,
                identificador: number,
                dado: any,
                personagem: Model,
                solicitacaoServidor: number?
            )
                if acao == "DashResposta" then
                    local solicitacao = pendente
                    if
                        jogador == Jogadores.LocalPlayer
                        and solicitacao
                        and solicitacao.Identificador == identificador
                    then
                        if dado ~= true then
                            recargas[solicitacao.Grupo] = solicitacao.PrazoAnterior
                            Movimento.Parar(false)
                            Animador.Parar(solicitacao.Personagem)
                        end
                        pendente = nil
                    end
                    return
                end
                if
                    acao ~= "DashIniciado"
                    and acao ~= "DashEncerrado"
                    and acao ~= "DashContato"
                    and acao ~= "DashRecuperacao"
                then
                    return
                end
                if typeof(identificador) ~= "number" or jogador.Character ~= personagem then
                    return
                end
                local anterior = identificadores[jogador] or 0
                if identificador < anterior then
                    return
                end
                if acao == "DashRecuperacao" then
                    if
                        identificador == anterior
                        and not encerrados[jogador]
                        and jogador == Jogadores.LocalPlayer
                        and typeof(dado) == "number"
                    then
                        Movimento.RecuperarFrontal(personagem)
                        Animador.Recuperar(personagem, inicio + dado)
                    end
                elseif acao == "DashContato" then
                    if identificador ~= anterior or encerrados[jogador] then
                        return
                    end
                    if jogador == Jogadores.LocalPlayer then
                        Movimento.FinalizarFrontal(personagem)
                        Animador.Contato(personagem, inicio)
                    end
                elseif acao == "DashIniciado" then
                    if identificador == anterior then
                        return
                    end
                    identificadores[jogador] = identificador
                    encerrados[jogador] = false
                    if jogador == Jogadores.LocalPlayer then
                        Regras.RegistrarUso(recargas, modalidade, os.clock())
                        if
                            pendente
                            and pendente.Identificador == solicitacaoServidor
                            and pendente.Personagem == personagem
                        then
                            Movimento.Confirmar(identificador)
                        else
                            Movimento.Iniciar(personagem, modalidade, inicio, identificador, dado)
                            Animador.Registrar(personagem, modalidade, inicio)
                        end
                    end
                elseif acao == "DashEncerrado" then
                    if identificador == anterior and encerrados[jogador] then
                        return
                    end
                    identificadores[jogador] = identificador
                    encerrados[jogador] = true
                    if jogador == Jogadores.LocalPlayer then
                        Movimento.Parar(dado ~= "Concluido")
                    end
                    if jogador == Jogadores.LocalPlayer then
                        Animador.Parar(personagem)
                    end
                end
            end
        )
    )
    local acumulado = 0
    table.insert(
        conexoes,
        Ciclo.Heartbeat:Connect(function(intervalo: number)
            acumulado += intervalo
            local restanteEvasivo = math.max(
                0,
                (jogador:GetAttribute("EvasivoDisponivelEm") or 0) - Mundo:GetServerTimeNow()
            )
            indicador.Text = if restanteEvasivo > 0
                then `Evasivo: {math.ceil(restanteEvasivo)}s`
                else "Evasivo pronto"
            if jogador:GetAttribute("Ragdoll") then
                local restante = math.max(
                    0,
                    (jogador:GetAttribute("EvasivoDisponivelEm") or 0) - Mundo:GetServerTimeNow()
                )
                Acoes:SetTitle(
                    "RUM_Dodge",
                    if restante > 0 then `EVASIVO {math.ceil(restante)}` else "EVASIVO"
                )
            else
                Acoes:SetTitle("RUM_Dodge", "DASH")
            end
            local identificador, direcao = Movimento.ObterDirecaoDesejada()
            if identificador and direcao and acumulado >= Configuracao.IntervaloDirecao then
                acumulado = 0
                remoto:FireServer("AjustarDash", direcao, identificador)
            end
        end)
    )
    table.insert(
        conexoes,
        Jogadores.LocalPlayer.CharacterRemoving:Connect(function(personagem: Model)
            pendente = nil
            recargas = { Curto = 0, Frontal = 0 }
            Movimento.Parar(true)
            Animador.Parar(personagem)
        end)
    )
    table.insert(
        conexoes,
        Jogadores.PlayerRemoving:Connect(function(jogador: Player)
            identificadores[jogador] = nil
            encerrados[jogador] = nil
        end)
    )
    Acoes:BindAction("RUM_Dodge", processarEsquiva, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
    Acoes:SetTitle("RUM_Dodge", "DASH")
    Acoes:SetPosition("RUM_Dodge", UDim2.new(1, -270, 1, -105))
end

function ControladorEsquiva.Parar()
    iniciado = false
    controlesMovimento = nil
    Movimento.Parar(true)
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    Acoes:UnbindAction("RUM_Dodge")
    if interfaceEvasivo then
        interfaceEvasivo:Destroy()
        interfaceEvasivo = nil
    end
    Animador.PararTodos()
    pendente = nil
    recargas = { Curto = 0, Frontal = 0 }
end

return ControladorEsquiva

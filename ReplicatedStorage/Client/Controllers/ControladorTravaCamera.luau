--!strict

local Jogadores = game:GetService("Players")
local Entrada = game:GetService("UserInputService")
local Acoes = game:GetService("ContextActionService")
local Ciclo = game:GetService("RunService")

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoAtaques)
local EstadoTrava =
    require(game:GetService("ReplicatedStorage").Client.Controllers.EstadoTravaCamera)

local Controlador = {}
local ativo = false
local iniciado = false
local humanoideAnterior: Humanoid? = nil
local deslocamentoAnterior = Vector3.zero
local rotacaoAnterior = true
local controlaRotacao = false
local controlaMouse = false
local comportamentoAnterior = Enum.MouseBehavior.Default
local conexaoRemocao: RBXScriptConnection? = nil
local alinhamentosSuspensos: { [AlignOrientation]: boolean } = {}

local function restaurarAlinhamentos()
    for alinhamento, habilitado in alinhamentosSuspensos do
        if alinhamento.Parent then
            alinhamento.Enabled = habilitado
        end
    end
    table.clear(alinhamentosSuspensos)
end

local function liberarMouse()
    if controlaMouse then
        Entrada.MouseBehavior = comportamentoAnterior
        controlaMouse = false
    end
end

local function restaurar()
    EstadoTrava.DefinirPersonagem(nil)
    restaurarAlinhamentos()
    if humanoideAnterior and humanoideAnterior.Parent then
        local personagem = humanoideAnterior.Parent
        personagem:SetAttribute("RotacaoAutomaticaAnteriorCamera", nil)
        humanoideAnterior.CameraOffset = deslocamentoAnterior
        if
            controlaRotacao
            and humanoideAnterior.Health > 0
            and not humanoideAnterior.PlatformStand
            and not personagem:GetAttribute("Ragdoll")
            and not personagem:GetAttribute("HabilidadeEspadaAtiva")
            and not personagem:GetAttribute("CapturadoHabilidade")
            and not personagem:GetAttribute("OrientacaoDashAtiva")
            and not personagem:GetAttribute("OrientacaoMiraAtiva")
            and not personagem:GetAttribute("OrientacaoGolpeAtiva")
        then
            humanoideAnterior.AutoRotate = rotacaoAnterior
        end
    end
    humanoideAnterior = nil
    controlaRotacao = false
    liberarMouse()
end

function Controlador.DefinirAtivo(valor: boolean)
    if ativo == valor then
        return
    end
    ativo = valor
    if not ativo then
        restaurar()
    end
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    Acoes:BindActionAtPriority(
        "RUM_TravaCamera",
        function(_nome, estado)
            if Entrada:GetFocusedTextBox() then
                return Enum.ContextActionResult.Pass
            end
            if estado == Enum.UserInputState.Begin then
                Controlador.DefinirAtivo(not ativo)
            end
            return Enum.ContextActionResult.Sink
        end,
        false,
        Enum.ContextActionPriority.High.Value + 20,
        Enum.KeyCode.LeftControl,
        Enum.KeyCode.RightControl
    )
    conexaoRemocao = Jogadores.LocalPlayer.CharacterRemoving:Connect(restaurar)
    -- A camera padrao decide novamente sobre primeira pessoa e botao direito.
    -- Ela nunca recebe nosso LockCenter como o comportamento anterior do mouse.
    Ciclo:BindToRenderStep(
        "RUM_TravaCameraAntes",
        Enum.RenderPriority.Camera.Value - 1,
        liberarMouse
    )
    Ciclo:BindToRenderStep(
        "RUM_TravaCamera",
        Enum.RenderPriority.Camera.Value + 1,
        function(intervalo: number)
            local jogador = Jogadores.LocalPlayer
            local recuperando = jogador:GetAttribute("RecuperandoCombo") == true
                or jogador:GetAttribute("GiroRecuperacaoDash") == true
            if not ativo and not recuperando then
                restaurar()
                return
            end
            local personagem = jogador.Character
            local humanoide = if personagem
                then personagem:FindFirstChildOfClass("Humanoid")
                else nil
            local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
            local camera = workspace.CurrentCamera
            if
                not personagem
                or not humanoide
                or not raiz
                or not raiz:IsA("BasePart")
                or not camera
                or humanoide.Health <= 0
            then
                restaurar()
                return
            end
            local suspenso = Entrada:GetFocusedTextBox() ~= nil
                or camera.CameraType == Enum.CameraType.Scriptable
            if suspenso then
                restaurar()
                return
            end
            if humanoideAnterior ~= humanoide then
                restaurar()
                humanoideAnterior = humanoide
                deslocamentoAnterior = humanoide.CameraOffset
            end
            if ativo then
                if not controlaMouse then
                    comportamentoAnterior = Entrada.MouseBehavior
                end
                Entrada.MouseBehavior = Enum.MouseBehavior.LockCenter
                controlaMouse = true
                humanoide.CameraOffset = deslocamentoAnterior + Vector3.new(1.75, 0, 0)
            end
            local ragdoll = jogador:GetAttribute("Ragdoll")
                or personagem:GetAttribute("Ragdoll")
                or humanoide.PlatformStand
            local habilidade = jogador:GetAttribute("HabilidadeEspadaAtiva")
                or jogador:GetAttribute("CapturadoHabilidade")
            EstadoTrava.DefinirPersonagem(
                if ativo and not ragdoll and not habilidade then personagem else nil
            )
            local impedido = ragdoll
                or habilidade
                or (
                    not ativo
                    and (
                        jogador:GetAttribute("Atordoado")
                        or (not recuperando and (jogador:GetAttribute("CombatAction") == "Dodging" or personagem:GetAttribute(
                            "DashLocal"
                        )))
                        or personagem:GetAttribute("OrientacaoDashAtiva")
                        or personagem:GetAttribute("OrientacaoMiraAtiva")
                        or personagem:GetAttribute("OrientacaoGolpeAtiva")
                        or humanoide.Sit
                    )
                )
            if impedido then
                restaurarAlinhamentos()
                -- Preserva a rotacao original durante ragdoll; a recuperacao retoma a trava.
                if not ragdoll and not habilidade and controlaRotacao then
                    if
                        not personagem:GetAttribute("OrientacaoDashAtiva")
                        and not personagem:GetAttribute("OrientacaoMiraAtiva")
                        and not personagem:GetAttribute("OrientacaoGolpeAtiva")
                    then
                        humanoide.AutoRotate = rotacaoAnterior
                    end
                    controlaRotacao = false
                    personagem:SetAttribute("RotacaoAutomaticaAnteriorCamera", nil)
                end
                return
            end
            if not controlaRotacao then
                local anterior = personagem:GetAttribute("RotacaoAutomaticaAnteriorDash")
                if typeof(anterior) ~= "boolean" then
                    anterior = personagem:GetAttribute("RotacaoAutomaticaAnteriorMira")
                end
                if typeof(anterior) ~= "boolean" then
                    anterior = personagem:GetAttribute("RotacaoAutomaticaAnteriorGolpe")
                end
                rotacaoAnterior = if typeof(anterior) == "boolean"
                    then anterior
                    else humanoide.AutoRotate
                personagem:SetAttribute("RotacaoAutomaticaAnteriorCamera", rotacaoAnterior)
                controlaRotacao = true
            end
            if ativo then
                -- O golpe e criado no servidor. A suspensao e apenas visual, no cliente local.
                for _, objeto in raiz:GetChildren() do
                    if objeto:IsA("AlignOrientation") and objeto.Name == "OrientacaoGolpe" then
                        if alinhamentosSuspensos[objeto] == nil then
                            alinhamentosSuspensos[objeto] = objeto.Enabled
                        end
                        objeto.Enabled = false
                    end
                end
            end
            humanoide.AutoRotate = false
            local frente = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
            if frente.Magnitude > 0.001 then
                local destino = CFrame.lookAt(raiz.Position, raiz.Position + frente.Unit)
                raiz.CFrame = if recuperando and not ativo
                    then raiz.CFrame:Lerp(
                        destino,
                        1 - math.exp(-Configuracao.RespostaGiroRecuperacao * math.max(0, intervalo))
                    )
                    else destino
            end
        end
    )
end

function Controlador.Parar()
    Controlador.DefinirAtivo(false)
    restaurar()
    if conexaoRemocao then
        conexaoRemocao:Disconnect()
        conexaoRemocao = nil
    end
    Ciclo:UnbindFromRenderStep("RUM_TravaCameraAntes")
    Ciclo:UnbindFromRenderStep("RUM_TravaCamera")
    Acoes:UnbindAction("RUM_TravaCamera")
    iniciado = false
end

return Controlador

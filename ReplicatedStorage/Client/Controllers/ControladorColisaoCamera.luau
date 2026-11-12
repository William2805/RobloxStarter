--!strict

local Ciclo = game:GetService("RunService")
local Colecao = game:GetService("CollectionService")
local Jogadores = game:GetService("Players")
local Mundo = game:GetService("Workspace")

local Controlador = {}
local iniciado = false
local conexoes: { RBXScriptConnection } = {}
local parametros = RaycastParams.new()
local cameraAnterior: Camera?
local quadroDesejado: CFrame?
local quadroCorrigido: CFrame?
local raioCamera = 0.45
local margemParede = 0.15

-- Respeita colisores invisíveis, sem tornar RoomBounds, luzes ou marcadores obstáculos.
function Controlador.Resolver(origem: Vector3, destino: Vector3, consulta: RaycastParams): Vector3
    local deslocamento = destino - origem
    if deslocamento.Magnitude <= 0.01 then
        return destino
    end
    local contato = Mundo:Spherecast(origem, raioCamera, deslocamento, consulta)
    if not contato then
        return destino
    end
    local distancia = math.max(0, contato.Distance - margemParede)
    return origem + deslocamento.Unit * math.min(distancia, deslocamento.Magnitude)
end

local function restaurar()
    if
        cameraAnterior
        and quadroDesejado
        and quadroCorrigido
        and cameraAnterior.CFrame == quadroCorrigido
    then
        cameraAnterior.CFrame = quadroDesejado
    end
    cameraAnterior = nil
    quadroDesejado = nil
    quadroCorrigido = nil
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.RespectCanCollide = true

    local function atualizarSalas()
        parametros.FilterDescendantsInstances = Colecao:GetTagged("EncounterRoom")
    end

    atualizarSalas()
    table.insert(conexoes, Colecao:GetInstanceAddedSignal("EncounterRoom"):Connect(atualizarSalas))
    table.insert(
        conexoes,
        Colecao:GetInstanceRemovedSignal("EncounterRoom"):Connect(atualizarSalas)
    )
    Ciclo:BindToRenderStep(
        "RUM_ColisaoCameraAntes",
        Enum.RenderPriority.Camera.Value - 2,
        restaurar
    )
    -- Depois da câmera padrão, da trava lateral e do tremor do combate.
    Ciclo:BindToRenderStep("RUM_ColisaoCamera", Enum.RenderPriority.Camera.Value + 10, function()
        local camera = Mundo.CurrentCamera
        local jogador = Jogadores.LocalPlayer
        local personagem = jogador.Character
        local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
        if
            not camera
            or camera.CameraType ~= Enum.CameraType.Custom
            or not humanoide
            or humanoide.Health <= 0
        then
            return
        end
        local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
        local origem = if raiz and raiz:IsA("BasePart")
            then raiz.Position + Vector3.new(0, 1.5, 0)
            else camera.Focus.Position
        local desejado = camera.CFrame
        local destino = Controlador.Resolver(origem, desejado.Position, parametros)
        if (destino - desejado.Position).Magnitude > 0.001 then
            cameraAnterior = camera
            quadroDesejado = desejado
            quadroCorrigido = desejado + (destino - desejado.Position)
            camera.CFrame = quadroCorrigido
        end
    end)
end

function Controlador.Parar()
    iniciado = false
    Ciclo:UnbindFromRenderStep("RUM_ColisaoCameraAntes")
    Ciclo:UnbindFromRenderStep("RUM_ColisaoCamera")
    restaurar()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
end

return Controlador

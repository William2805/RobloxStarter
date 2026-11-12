--!strict

local Ciclo = game:GetService("RunService")
local Jogadores = game:GetService("Players")

local Tremor = {}
local tempo = 0
local intensidade = 0
local duracaoAtual = 0.18
local ativo = false
local cameraAnterior: Camera? = nil
local quadroAnterior: CFrame? = nil
local deslocamento = CFrame.identity

local function remover()
    if cameraAnterior and quadroAnterior and cameraAnterior.CFrame == quadroAnterior then
        cameraAnterior.CFrame *= deslocamento:Inverse()
    end
    cameraAnterior = nil
    quadroAnterior = nil
    deslocamento = CFrame.identity
end

function Tremor.Disparar(finalizador: boolean?, forca: number?, duracao: number?)
    tempo = 0
    intensidade = forca or (if finalizador then 0.007 else 0.004)
    duracaoAtual = duracao or 0.18
    if ativo then
        return
    end
    ativo = true
    Ciclo:BindToRenderStep("RUM_RemoverTremor", Enum.RenderPriority.Camera.Value - 1, remover)
    Ciclo:BindToRenderStep(
        "RUM_TremorCombate",
        Enum.RenderPriority.Camera.Value + 2,
        function(intervalo)
            tempo += intervalo
            local camera = workspace.CurrentCamera
            local personagem = Jogadores.LocalPlayer.Character
            local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
            if
                tempo >= duracaoAtual
                or not camera
                or camera.CameraType == Enum.CameraType.Scriptable
                or not humanoide
                or humanoide.Health <= 0
            then
                Tremor.Parar()
                return
            end
            local forca = intensidade * (1 - tempo / duracaoAtual) ^ 2
            deslocamento =
                CFrame.Angles(math.sin(tempo * 85) * forca, 0, math.sin(tempo * 65) * forca * 0.5)
            camera.CFrame *= deslocamento
            cameraAnterior = camera
            quadroAnterior = camera.CFrame
        end
    )
end

function Tremor.Parar()
    remover()
    Ciclo:UnbindFromRenderStep("RUM_RemoverTremor")
    Ciclo:UnbindFromRenderStep("RUM_TremorCombate")
    ativo = false
end

return Tremor

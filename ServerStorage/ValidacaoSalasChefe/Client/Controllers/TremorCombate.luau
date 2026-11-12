local exigirOriginal = require
local function exigirModulo(modulo)
 local recipiente = game.ServerStorage:FindFirstChild("ValidacaoSalasChefe")
 if recipiente and typeof(modulo) == "Instance" then
  for _, par in {
   {game.ReplicatedStorage.Shared, recipiente.Shared},
   {game.ReplicatedStorage.Client, recipiente.Client},
   {game.ServerScriptService.Services, recipiente.Services},
  } do
   if modulo:IsDescendantOf(par[1]) then
    local nomes = {}
    local atual = modulo
    while atual ~= par[1] do table.insert(nomes,1,atual.Name); atual=atual.Parent end
    modulo=par[2]
    for _, nome in nomes do modulo=modulo[nome] end
    break
   end
  end
 end
 return exigirOriginal(modulo)
end
local require = exigirModulo
--!strict
local Ciclo = game:GetService("RunService")
local Jogadores = game:GetService("Players")
local Tremor = {}
local tempo = 0
local intensidade = 0
local ativo = false
local cameraAnterior: Camera? = nil
local quadroAnterior: CFrame? = nil
local deslocamento = CFrame.identity

local function remover()
 if cameraAnterior and quadroAnterior and cameraAnterior.CFrame == quadroAnterior then
  cameraAnterior.CFrame *= deslocamento:Inverse()
 end
 cameraAnterior = nil; quadroAnterior = nil; deslocamento = CFrame.identity
end

function Tremor.Disparar(finalizador: boolean?)
 tempo = 0
 intensidade = if finalizador then 0.007 else 0.004
 if ativo then return end
 ativo = true
 Ciclo:BindToRenderStep("RUM_RemoverTremor", Enum.RenderPriority.Camera.Value - 1, remover)
 Ciclo:BindToRenderStep("RUM_TremorCombate", Enum.RenderPriority.Camera.Value + 2, function(intervalo)
  tempo += intervalo
  local camera = workspace.CurrentCamera
  local personagem = Jogadores.LocalPlayer.Character
  local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
  if tempo >= 0.18 or not camera or camera.CameraType == Enum.CameraType.Scriptable
   or not humanoide or humanoide.Health <= 0 then Tremor.Parar(); return end
  local forca = intensidade * (1 - tempo / 0.18) ^ 2
  deslocamento = CFrame.Angles(math.sin(tempo * 85) * forca, 0, math.sin(tempo * 65) * forca * 0.5)
  camera.CFrame *= deslocamento
  cameraAnterior = camera; quadroAnterior = camera.CFrame
 end)
end

function Tremor.Parar()
 remover()
 Ciclo:UnbindFromRenderStep("RUM_RemoverTremor")
 Ciclo:UnbindFromRenderStep("RUM_TremorCombate")
 ativo = false
end
return Tremor

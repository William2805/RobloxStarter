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

local ImpulsoHorizontal = {}

function ImpulsoHorizontal.Criar(raiz: BasePart, velocidade: Vector3, nome: string, forca: number): (LinearVelocity, Attachment)
	local apoio = Instance.new("Attachment")
	apoio.Name = "Apoio" .. nome
	apoio.Parent = raiz
	local impulso = Instance.new("LinearVelocity")
	impulso.Name = nome
	impulso.Attachment0 = apoio
	impulso.RelativeTo = Enum.ActuatorRelativeTo.World
	impulso.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	impulso.PrimaryTangentAxis = Vector3.xAxis
	impulso.SecondaryTangentAxis = Vector3.zAxis
	impulso.ForceLimitsEnabled = true
	impulso.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	impulso.MaxPlanarAxesForce = Vector2.new(forca, forca)
	impulso.PlaneVelocity = Vector2.new(velocidade.X, velocidade.Z)
	impulso.Parent = raiz
	return impulso, apoio
end

return ImpulsoHorizontal

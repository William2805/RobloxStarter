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

local Impulsos = require(game:GetService("ReplicatedStorage").Shared.Utils.ImpulsoHorizontal)
return function()
	local raiz = Instance.new("Part")
	local sucesso, erro = pcall(function()
		local impulso, apoio = Impulsos.Criar(raiz, Vector3.new(120, 99, -20), "TesteImpulso", 80000)
		assert(impulso.Attachment0==apoio and apoio.Parent==raiz)
		assert(impulso.VelocityConstraintMode==Enum.VelocityConstraintMode.Plane)
		assert(impulso.PlaneVelocity==Vector2.new(120,-20),"Impulso horizontal nao interfere em gravidade ou salto")
		assert(impulso.ForceLimitsEnabled and impulso.MaxPlanarAxesForce==Vector2.new(80000,80000))
		assert(raiz.CFrame==CFrame.identity,"Criar impulso nao teleporta o personagem")
	end)
	raiz:Destroy()
	assert(sucesso,erro)
end

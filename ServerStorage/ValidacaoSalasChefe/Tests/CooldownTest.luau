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

local Cooldown = require(game:GetService("ReplicatedStorage").Shared.Utils.Cooldown)

-- Confirma o comportamento do cooldown antes do primeiro uso, durante a espera e exatamente no limite de liberação.
return function()
	assert(Cooldown.estaDisponivel(nil, 10, 4), "primeiro uso deve estar liberado")
	assert(not Cooldown.estaDisponivel(10, 13.99, 4), "cooldown deve bloquear antes do limite")
	assert(Cooldown.estaDisponivel(10, 14, 4), "cooldown deve liberar exatamente no limite")
end

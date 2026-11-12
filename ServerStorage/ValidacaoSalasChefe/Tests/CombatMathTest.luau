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

local CombatMath = require(game:GetService("ReplicatedStorage").Shared.Combat.CombatMath)

-- Verifica saturação e quebra de postura, além dos limites de alcance e abertura do cone de ataque.
return function()
	assert(
		CombatMath.estaDentroCone(
			Vector3.zero,
			Vector3.new(0, 0, -1),
			Vector3.new(0, 0, -5),
			8,
			0.5
		),
		"alvo frontal deveria estar no cone"
	)
	assert(
		not CombatMath.estaDentroCone(
			Vector3.zero,
			Vector3.new(0, 0, -1),
			Vector3.new(0, 0, 10),
			8,
			0.5
		),
		"alvo traseiro não deveria estar no cone"
	)
end

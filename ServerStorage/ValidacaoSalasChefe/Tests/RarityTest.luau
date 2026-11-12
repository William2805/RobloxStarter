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

local RarityDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.RarityDefinitions)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarity = require(ReplicatedStorage.Shared.Loot.Rarity)
-- Verifica pesos ajustados por sorte, distribuição padrão e sorteios determinísticos entre raridades.
return function()
	local total = 0
	for _, rarity in RarityDefinitions.ObterOrdem() do
		total += assert(RarityDefinitions.ObterPorId(rarity)).Chance
	end
	assert(math.abs(total - 100) < 0.0001, "chances-base precisam somar exatamente 100%")
	assert(
		assert(RarityDefinitions.ObterPorId("Secret")).Chance == 0.1,
		"Secret precisa permanecer na distribuição"
	)
	for _, expected in RarityDefinitions.ObterOrdem() do
		local weights = {}
		for _, rarity in RarityDefinitions.ObterOrdem() do
			weights[rarity] = if rarity == expected then 1 else 0
		end
		assert(
			Rarity.sortear(weights, 0, Random.new(734)) == expected,
			`roll determinístico falhou para {expected}`
		)
	end
	assert(Rarity.calcularPesoAjustado(10, "Common", 500) == 10, "Luck não deve alterar Common")
	assert(Rarity.calcularPesoAjustado(10, "Uncommon", 100) == 20, "Luck de Uncommon incorreta")
	assert(Rarity.calcularPesoAjustado(10, "Secret", 100) == 640, "Luck de Secret incorreta")
	assert(Rarity.calcularPesoAjustado(10, "Rare", 999) == 360, "Luck precisa ser limitada a 500")
end

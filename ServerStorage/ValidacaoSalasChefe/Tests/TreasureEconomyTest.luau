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

local TreasureDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local RarityDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.RarityDefinitions)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TreasureEconomy = require(ReplicatedStorage.Shared.Loot.TreasureEconomy)
-- Valida faixas de renda, duração de abertura, sanitização e recompensas de reciclagem dos tesouros.
return function()
	for _, definition in TreasureDefinitions.ObterTodos() do
		local rewardId = definition.Id
		local rarity = assert(RarityDefinitions.ObterPorId(definition.Rarity), "RUM: raridade desconhecida")
		local first = TreasureEconomy.sortearRenda(rewardId, Random.new(919))
		local second = TreasureEconomy.sortearRenda(rewardId, Random.new(919))
		assert(first == second, `{rewardId}: renda com mesma seed deve ser determinística`)
		assert(
			first >= rarity.IncomeMin and first <= rarity.IncomeMax,
			`{rewardId}: renda fora da faixa`
		)
		assert(
			first >= math.max(rarity.IncomeMin, math.floor(definition.BaseIncomePerSecond * 0.85)),
			`{rewardId}: variação abaixo de -15%`
		)
		assert(
			first <= math.min(rarity.IncomeMax, math.ceil(definition.BaseIncomePerSecond * 1.15)),
			`{rewardId}: variação acima de +15%`
		)
		assert(
			TreasureEconomy.sanitizarRenda(rewardId, first) == first,
			`{rewardId}: renda persistida não pode sofrer reroll`
		)
		local opening = TreasureEconomy.calcularSegundosAbertura(rewardId, first)
		assert(
			opening >= rarity.OpeningSeconds and opening <= math.ceil(rarity.OpeningSeconds * 1.5),
			`{rewardId}: abertura fora do limite`
		)
	end
	assert(
		TreasureEconomy.calcularSegundosAbertura("ForbiddenRelic", 20000) == 45,
		"Secret mínimo precisa abrir em 45s"
	)
	assert(
		TreasureEconomy.calcularSegundosAbertura("ForbiddenRelic", 40000) == 68,
		"Secret máximo precisa usar +50% arredondado"
	)
	local secret = TreasureEconomy.sortearReciclagem("ForbiddenRelic", Random.new(55))
	assert(secret.DungeonIron >= 50 and secret.DungeonIron <= 75, "Ferro Secret fora da faixa")
	assert(
		secret.ArcaneCrystal >= 15 and secret.ArcaneCrystal <= 25,
		"Cristal Secret fora da faixa"
	)
	assert(
		secret.LegendaryMaterial >= 2 and secret.LegendaryMaterial <= 3,
		"Material Secret fora da faixa"
	)
end

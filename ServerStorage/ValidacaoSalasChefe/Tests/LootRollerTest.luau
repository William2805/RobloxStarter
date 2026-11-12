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
local LootTableDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.LootTableDefinitions)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LootRoller = require(ReplicatedStorage.Shared.Loot.LootRoller)
-- Confirma que o sorteio ponderado retorna recompensas válidas e reage à sorte sem alterar as tabelas de configuração.
return function()
	for _, definition in LootTableDefinitions.ObterTodos() do
		local tableId = definition.Id
		local total = 0
		for _, rarity in RarityDefinitions.ObterOrdem() do
			total += definition.RarityWeights[rarity]
			local pool = definition.RewardsByRarity[rarity]
			assert(pool and #pool > 0, `{tableId} precisa de itens para {rarity}`)
			for _, rewardId in pool do
				assert(
					assert(TreasureDefinitions.ObterPorId(rewardId)).Rarity == rarity,
					`{rewardId} está na faixa errada`
				)
			end
		end
		assert(math.abs(total - 100) < 0.0001, `{tableId} precisa somar 100%`)
		assert(
			table.find(definition.RewardsByRarity.Secret, "ForbiddenRelic"),
			"Secret precisa sortear ForbiddenRelic"
		)
	end
	local first = LootRoller.sortear("Tier1", 125, Random.new(12345))
	local second = LootRoller.sortear("Tier1", 125, Random.new(12345))
	assert(first == second, "loot com seed e Luck iguais precisa ser determinístico")
	assert(TreasureDefinitions.ObterPorId(first) ~= nil, "roll precisa retornar recompensa válida")
end

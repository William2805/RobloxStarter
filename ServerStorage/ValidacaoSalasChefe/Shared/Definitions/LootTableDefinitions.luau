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

local Types = require(script.Parent.Parent.Types)
local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)
local RarityDefinitions = require(script.Parent.RarityDefinitions)

local function criarTabelaLoot(
	id: string,
	tier: number,
	common: { string },
	uncommon: { string },
	rare: { string }
): Types.LootTableDefinition
	local weights: { [Types.Rarity]: number } = {}
	for _, rarity in RarityDefinitions.ObterTodos() do
		weights[rarity.Id] = rarity.Chance
	end
	return {
		Id = id,
		Tier = tier,
		RarityWeights = weights,
		RewardsByRarity = {
			Common = common,
			Uncommon = uncommon,
			Rare = rare,
			Epic = { "ArcaneReliquary" },
			Mythic = { "DungeonHeart" },
			Legendary = { "LostKingCrown" },
			Secret = { "ForbiddenRelic" },
		},
	}
end

local byId: { [string]: Types.LootTableDefinition } = {
	Tier1 = criarTabelaLoot(
		"Tier1",
		1,
		{ "CommonRelic", "CrackedRelic", "CopperIdol" },
		{ "UncommonRelic", "MossCrystal" },
		{ "AncientRune" }
	),
	Tier2 = criarTabelaLoot(
		"Tier2",
		2,
		{ "IronRelic", "BuriedGem" },
		{ "AzureCrystal" },
		{ "LostSigil" }
	),
	Tier3 = criarTabelaLoot(
		"Tier3",
		3,
		{ "GuardianFragment" },
		{ "ArcaneIdol", "VioletHeart" },
		{ "GuardianCrown" }
	),
}
local all: { Types.LootTableDefinition } = {}
for _, definition in byId do
	table.insert(all, definition)
end
table.sort(all, function(a, b)
	return a.Id < b.Id
end)
congelarProfundamente(all)
congelarProfundamente(byId)

local LootTableDefinitions = {}

function LootTableDefinitions.ObterPorId(id: string): Types.LootTableDefinition?
	return byId[id]
end

function LootTableDefinitions.ObterTodos(): { Types.LootTableDefinition }
	return all
end

return table.freeze(LootTableDefinitions)

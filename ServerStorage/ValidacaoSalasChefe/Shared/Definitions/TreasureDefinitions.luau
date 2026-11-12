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

local function criarTesouro(
	id: string,
	displayName: string,
	rarity: Types.Rarity,
	baseIncome: number,
	modelId: string
): Types.TreasureDefinition
	local rarityDefinition = RarityDefinitions.ObterPorId(rarity)
	assert(rarityDefinition, `RUM: raridade desconhecida {rarity}`)
	return {
		Id = id,
		DisplayName = displayName,
		Rarity = rarity,
		BaseIncomePerSecond = baseIncome,
		SalvageRewards = rarityDefinition.SalvageRewards,
		ModelId = modelId,
		CarryOffset = CFrame.new(0, 0.2, 1.15) * CFrame.Angles(0, math.pi, math.rad(8)),
		WeightClass = rarityDefinition.WeightClass,
		VisualConfig = rarityDefinition.VisualConfig,
	}
end

local byId: { [string]: Types.TreasureDefinition } = {
	CommonRelic = criarTesouro("CommonRelic", "Relíquia Comum", "Common", 25, "CommonRelic"),
	UncommonRelic = criarTesouro(
		"UncommonRelic",
		"Relíquia Incomum",
		"Uncommon",
		150,
		"UncommonRelic"
	),
	CrackedRelic = criarTesouro(
		"CrackedRelic",
		"Relíquia Rachada",
		"Common",
		30,
		"CrackedRelic"
	),
	CopperIdol = criarTesouro("CopperIdol", "Ídolo de Cobre", "Common", 50, "CopperIdol"),
	MossCrystal = criarTesouro(
		"MossCrystal",
		"Cristal de Musgo",
		"Uncommon",
		200,
		"MossCrystal"
	),
	AncientRune = criarTesouro("AncientRune", "Runa Antiga", "Rare", 600, "AncientRune"),
	IronRelic = criarTesouro("IronRelic", "Relíquia de Ferro", "Common", 75, "IronRelic"),
	BuriedGem = criarTesouro("BuriedGem", "Gema Soterrada", "Common", 100, "BuriedGem"),
	AzureCrystal = criarTesouro(
		"AzureCrystal",
		"Cristal Azul",
		"Uncommon",
		350,
		"AzureCrystal"
	),
	LostSigil = criarTesouro("LostSigil", "Sigilo Perdido", "Rare", 1000, "LostSigil"),
	GuardianFragment = criarTesouro(
		"GuardianFragment",
		"Fragmento do Guardião",
		"Common",
		150,
		"GuardianFragment"
	),
	ArcaneIdol = criarTesouro("ArcaneIdol", "Ídolo Arcano", "Uncommon", 450, "ArcaneIdol"),
	VioletHeart = criarTesouro(
		"VioletHeart",
		"Coração Violeta",
		"Uncommon",
		500,
		"VioletHeart"
	),
	GuardianCrown = criarTesouro(
		"GuardianCrown",
		"Coroa do Guardião",
		"Rare",
		1500,
		"GuardianCrown"
	),
	ArcaneReliquary = criarTesouro(
		"ArcaneReliquary",
		"Relicário Arcano",
		"Epic",
		2500,
		"ArcaneReliquary"
	),
	DungeonHeart = criarTesouro(
		"DungeonHeart",
		"Coração da Masmorra",
		"Mythic",
		5000,
		"DungeonHeart"
	),
	LostKingCrown = criarTesouro(
		"LostKingCrown",
		"Coroa do Rei Perdido",
		"Legendary",
		10000,
		"LostKingCrown"
	),
	ForbiddenRelic = criarTesouro(
		"ForbiddenRelic",
		"Relíquia Proibida",
		"Secret",
		30000,
		"ForbiddenRelic"
	),
}
local all: { Types.TreasureDefinition } = {}
for _, definition in byId do
	table.insert(all, definition)
end
table.sort(all, function(a, b)
	return a.Id < b.Id
end)
congelarProfundamente(all)
congelarProfundamente(byId)

local TreasureDefinitions = {}

function TreasureDefinitions.ObterPorId(id: string): Types.TreasureDefinition?
	return byId[id]
end

function TreasureDefinitions.ObterTodos(): { Types.TreasureDefinition }
	return all
end

return table.freeze(TreasureDefinitions)

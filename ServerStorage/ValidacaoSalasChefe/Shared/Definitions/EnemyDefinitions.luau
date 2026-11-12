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

local function criarAnimacoesMonstro(
	folderName: string,
	attackHitTime: number,
	deathDuration: number
): Types.EnemyAnimationSet
	return {
		FolderName = folderName,
		Idle = "Idle",
		Walk = "Walk",
		Attack = "Attack",
		Death = "Death",
		AttackHitTime = attackHitTime,
		DeathDuration = deathDuration,
	}
end

local byId: { [string]: Types.EnemyDefinition } = {
	CaveCrawler = {
		Id = "CaveCrawler",
		DisplayName = "Rastejante da Caverna",
		TemplateName = "CaveCrawler",
		LootTableId = "Tier1",
		Rarity = "Common",
		DifficultyTier = 1,
		SpawnWeight = 50,
		MaxHealth = 40,
		Damage = 6,
		AttackCooldown = 1.5,
		AggroRange = 28,
		AttackRange = 4.5,
		WalkSpeed = 9,
		RespawnSeconds = 15,
		LeashRadius = 30,
		Animations = criarAnimacoesMonstro("CaveCrawler", 19 / 30, 2.2),
	} :: Types.EnemyDefinition,
	StoneBrute = {
		Id = "StoneBrute",
		DisplayName = "Brutamontes de Pedra",
		TemplateName = "StoneBrute",
		LootTableId = "Tier2",
		Rarity = "Uncommon",
		DifficultyTier = 2,
		SpawnWeight = 35,
		MaxHealth = 80,
		Damage = 10,
		AttackCooldown = 1.2,
		AggroRange = 32,
		AttackRange = 4.5,
		WalkSpeed = 10,
		RespawnSeconds = 20,
		LeashRadius = 34,
		Animations = criarAnimacoesMonstro("StoneBrute", 33 / 30, 3.5),
	} :: Types.EnemyDefinition,
	CaveGuardian = {
		Id = "CaveGuardian",
		DisplayName = "Guardião da Caverna",
		TemplateName = "CaveGuardian",
		LootTableId = "Tier3",
		Rarity = "Rare",
		DifficultyTier = 3,
		SpawnWeight = 15,
		MaxHealth = 140,
		Damage = 15,
		AttackCooldown = 1,
		AggroRange = 38,
		AttackRange = 5,
		WalkSpeed = 11,
		RespawnSeconds = 30,
		LeashRadius = 38,
		Animations = criarAnimacoesMonstro("CaveGuardian", 26 / 30, 6),
	} :: Types.EnemyDefinition,
}
local all: { Types.EnemyDefinition } = {}
for _, definition in byId do
	table.insert(all, definition)
end
table.sort(all, function(a, b)
	return a.Id < b.Id
end)
congelarProfundamente(all)
congelarProfundamente(byId)

local EnemyDefinitions = {}

function EnemyDefinitions.ObterPorId(id: string): Types.EnemyDefinition?
	return byId[id]
end

function EnemyDefinitions.ObterTodos(): { Types.EnemyDefinition }
	return all
end

return table.freeze(EnemyDefinitions)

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

local Shared = game:GetService("ReplicatedStorage").Shared
local Definitions = Shared.Definitions
local EnemyDefinitions = require(Definitions.EnemyDefinitions)
local TreasureDefinitions = require(Definitions.TreasureDefinitions)
local RarityDefinitions = require(Definitions.RarityDefinitions)
local LootTableDefinitions = require(Definitions.LootTableDefinitions)
local EncounterRoomDefinitions = require(Definitions.EncounterRoomDefinitions)
local MaterialDefinitions = require(Definitions.MaterialDefinitions)
local CombatConfig = require(Shared.Config.CombatConfig)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local LootRoller = require(Shared.Loot.LootRoller)
local congelarProfundamente = require(Shared.Utils.DeepFreeze)

return function()
	-- Os catálogos preservam identidade, referências válidas e ordem pública.
	for _, catalog in { EnemyDefinitions, TreasureDefinitions, LootTableDefinitions, MaterialDefinitions } do
		local previous = ""
		for _, definition in catalog.ObterTodos() do
			assert(definition.Id > previous, "catálogo deve ser ordenado por ID")
			assert(catalog.ObterPorId(definition.Id) == definition, "consulta deve preservar a referência")
			previous = definition.Id
		end
		assert(catalog.ObterPorId("Unknown") == nil, "ID desconhecido deve retornar nil")
	end
	for index, rarity in RarityDefinitions.ObterOrdem() do
		assert(RarityDefinitions.ObterTodos()[index].Id == rarity, "ordem econômica deve ser preservada")
	end
	assert(EncounterRoomDefinitions.ObterTodos()[1].Id == "SmallGrotto")
	assert(EncounterRoomDefinitions.ObterTodos()[2].Id == "StoneArena")
	assert(EncounterRoomDefinitions.ObterTodos()[3].Id == "CrystalDen")
	for _, enemy in EnemyDefinitions.ObterTodos() do
		assert(LootTableDefinitions.ObterPorId(enemy.LootTableId), "inimigo precisa de tabela de loot válida")
	end
	for _, reward in TreasureDefinitions.ObterTodos() do
		assert(RarityDefinitions.ObterPorId(reward.Rarity), "tesouro precisa de raridade válida")
		for _, salvage in reward.SalvageRewards do
			assert(MaterialDefinitions.ObterPorId(salvage.MaterialId), "material de desmontagem desconhecido")
		end
	end
	local first = LootTableDefinitions.ObterPorId("Tier1")
	local second = LootTableDefinitions.ObterPorId("Tier2")
	assert(first and second)
	assert(first.RarityWeights ~= second.RarityWeights, "cada tier deve possuir seus próprios pesos")
	for _, rarity in RarityDefinitions.ObterTodos() do
		assert(first.RarityWeights[rarity.Id] == rarity.Chance, "pesos devem vir do catálogo de raridades")
	end

	-- A imutabilidade inclui tabelas aninhadas e listas expostas pela API.
	assert(not pcall(function() CombatConfig.Dodge.Distance = 999 end))
	assert(not pcall(function() TreasureConfig.CarryWeightMultipliers.Light = 999 end))
	assert(not pcall(function() first.RewardsByRarity.Common[1] = "Unknown" end))
	assert(not pcall(function() EnemyDefinitions.ObterTodos()[1].Animations.AttackHitTime = 999 end))
	assert(not pcall(function() table.remove(RarityDefinitions.ObterOrdem()) end))
	assert(not pcall(function() LootRoller.sortear("Unknown", 0, Random.new(1)) end))

	-- O congelamento aceita ciclos, referências compartilhadas e pais já congelados.
	local child = { Value = 1 }
	local cyclic: any = { Child = child, Other = child }
	cyclic.Self = cyclic
	table.freeze(cyclic)
	assert(congelarProfundamente(cyclic) == cyclic)
	assert(cyclic.Child == cyclic.Other and table.isfrozen(child))
	assert(congelarProfundamente(cyclic) == cyclic)
	local instance = Instance.new("Folder")
	assert(congelarProfundamente({ Instance = instance }).Instance == instance)
	instance:Destroy()
end

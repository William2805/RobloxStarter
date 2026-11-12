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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProfileSchema = require(ReplicatedStorage.Shared.Data.ProfileSchema)
-- Testa criação e sanitização de perfis, migração de campos e prevenção de cargas duplicadas ou inválidas.
return function()
	local migrated = ProfileSchema.sanitizar({
		SchemaVersion = 3,
		Cash = -50,
		PedestalCapacity = 2,
		Pedestals = {
			["1"] = { InstanceId = "valid-guid", DefinitionId = "LostKingCrown" },
			["2"] = { InstanceId = "bad", DefinitionId = "RemovedTreasure" },
			["99"] = { InstanceId = "outside", DefinitionId = "CommonRelic" },
		},
		Upgrades = { Workshop = 9 },
		Equipment = { WeaponLevel = 99 },
		Luck = 42,
		Materials = { DungeonIron = 8, ArcaneCrystal = -5 },
		SecuredCargo = {
			{
				InstanceId = "cargo-1",
				Kind = "Chest",
				RewardId = "MossCrystal",
				Tier = 1,
				Rarity = "Common",
				AcquiredAt = 100,
			},
			{
				InstanceId = "cargo-1",
				Kind = "Chest",
				RewardId = "AncientRune",
				Tier = 1,
				AcquiredAt = 101,
			},
			{ InstanceId = "invalid", Kind = "Chest", RewardId = "RemovedTreasure", Tier = 1 },
		},
	}, 1234)
	assert(migrated.SchemaVersion == 4, "migração precisa usar schema V4")
	assert(migrated.Stats.Luck == 42, "V4 precisa preservar Luck legado")
	assert(
		#migrated.SecuredCargo == 1,
		"migração precisa descartar GUID duplicado e recompensa inválida"
	)
	assert(migrated.SecuredCargo[1].Rarity == "Uncommon", "raridade segura deve vir do servidor")
	assert(
		migrated.SecuredCargo[1].IncomePerSecond == assert(TreasureDefinitions.ObterPorId("MossCrystal")).BaseIncomePerSecond,
		"carga V3 deve receber renda-base"
	)
	assert(
		migrated.Cash == 0 and migrated.PedestalCapacity == 6,
		"valores inválidos precisam ser normalizados"
	)
	assert(migrated.Pedestals["1"].State == "Displayed", "pedestal V3 deve migrar como exposto")
	assert(migrated.Pedestals["1"].IncomePerSecond == 10000, "pedestal V3 deve usar renda-base")
	assert(
		migrated.Materials.DungeonIron == 8 and migrated.Materials.ArcaneCrystal == 0,
		"materiais precisam ser sanitizados"
	)
	assert(
		migrated.Upgrades.Workshop == 1 and migrated.Equipment.WeaponLevel == 2,
		"níveis devem ser limitados"
	)
	assert(
		ProfileSchema.podePosicionar(
			migrated,
			2,
			{ InstanceId = "new-guid", DefinitionId = "UncommonRelic" }
		),
		"slot válido deve aceitar tesouro"
	)
	assert(
		not ProfileSchema.podePosicionar(
			migrated,
			7,
			{ InstanceId = "new-guid", DefinitionId = "CommonRelic" }
		),
		"slot acima da capacidade deve ser recusado"
	)
	assert(
		not ProfileSchema.podePosicionar(
			migrated,
			2,
			{ InstanceId = "valid-guid", DefinitionId = "CommonRelic" }
		),
		"GUID duplicado deve ser recusado"
	)
	assert(
		ProfileSchema.encontrarCargaSegura(migrated, "cargo-1") ~= nil,
		"carga segura válida precisa ser encontrada"
	)
	assert(
		ProfileSchema.podeAdicionarCargaSegura(
			migrated,
			{ InstanceId = "cargo-2", RewardId = "AncientRune" }
		),
		"nova carga válida deve caber"
	)
	local full = ProfileSchema.criarPadrao(0)
	for index = 1, 100 do
		table.insert(full.SecuredCargo, { InstanceId = `full-{index}`, RewardId = "CommonRelic" })
	end
	assert(
		not ProfileSchema.podeAdicionarCargaSegura(
			full,
			{ InstanceId = "overflow", RewardId = "CommonRelic" }
		),
		"inventário deve parar em 100"
	)
end

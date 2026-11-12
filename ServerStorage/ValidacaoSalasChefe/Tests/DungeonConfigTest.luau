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

local DungeonConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DungeonConfig)
local EnemyDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)
local EncounterRoomDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.EncounterRoomDefinitions)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DungeonService = require(game.ServerStorage.ValidacaoSalasChefe.Services.DungeonService)

-- Verifica a integridade das definições de inimigos, salas, animações e tabelas usadas para gerar a masmorra.
return function()
	assert(DungeonConfig.ActiveEncounters == 5, "a mina precisa de cinco encontros")
	assert(#EncounterRoomDefinitions.ObterTodos() == 3, "precisa haver três módulos provisórios")
	assert(assert(EnemyDefinitions.ObterPorId("CaveCrawler")).SpawnWeight == 50, "peso do CaveCrawler incorreto")
	assert(assert(EnemyDefinitions.ObterPorId("StoneBrute")).SpawnWeight == 35, "peso do StoneBrute incorreto")
	assert(assert(EnemyDefinitions.ObterPorId("CaveGuardian")).SpawnWeight == 15, "peso do CaveGuardian incorreto")
	assert(
		assert(EnemyDefinitions.ObterPorId("CaveCrawler")).Animations.FolderName == "CaveCrawler",
		"animações do CaveCrawler incorretas"
	)
	assert(assert(EnemyDefinitions.ObterPorId("StoneBrute")).Animations.AttackHitTime > 0, "impacto do StoneBrute ausente")
	assert(
		assert(EnemyDefinitions.ObterPorId("CaveGuardian")).Animations.DeathDuration > 0,
		"morte do CaveGuardian ausente"
	)
	local validEnemies = { CaveCrawler = true, StoneBrute = true, CaveGuardian = true }
	local validRooms = { SmallGrotto = true, StoneArena = true, CrystalDen = true }
	assert(
		validEnemies[DungeonService.EscolherIdDefinicaoInimigo(Random.new(1234))] == true,
		"sorteio deve retornar inimigo configurado"
	)
	assert(
		validRooms[DungeonService.EscolherDefinicaoSala(Random.new(4321)).Id] == true,
		"sorteio deve retornar sala configurada"
	)
end


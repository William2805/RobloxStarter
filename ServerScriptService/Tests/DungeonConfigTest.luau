--!strict

local DungeonConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DungeonConfig)
local EnemyDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)
local EncounterRoomDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.EncounterRoomDefinitions)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DungeonService = require(game:GetService("ServerScriptService").Services.DungeonService)

-- Verifica a integridade das definições de inimigos, salas, animações e tabelas usadas para gerar a masmorra.

return function()
    -- ActiveEncounters é o mínimo de encontros; o mapa pode ter mais sockets (Dev/NovasSalasChefe).
    assert(DungeonConfig.ActiveEncounters >= 5, "a mina precisa de pelo menos cinco encontros")
    assert(
        #EncounterRoomDefinitions.ObterTodos() == 4,
        "catalogo deve incluir as tres salas e a arena autoral"
    )
    assert(
        assert(EncounterRoomDefinitions.ObterPorId("ArenaGuardiao")).Weight == 0,
        "arena exclusiva nao deve participar do sorteio de salas genericas"
    )
    assert(
        assert(EnemyDefinitions.ObterPorId("CaveCrawler")).SpawnWeight == 50,
        "peso do CaveCrawler incorreto"
    )
    assert(
        assert(EnemyDefinitions.ObterPorId("StoneBrute")).SpawnWeight == 35,
        "peso do StoneBrute incorreto"
    )
    assert(
        assert(EnemyDefinitions.ObterPorId("CaveGuardian")).SpawnWeight == 15,
        "peso do CaveGuardian incorreto"
    )
    assert(
        assert(EnemyDefinitions.ObterPorId("CaveCrawler")).Animations.FolderName == "CaveCrawler",
        "animações do CaveCrawler incorretas"
    )
    assert(
        assert(EnemyDefinitions.ObterPorId("StoneBrute")).Animations.AttackHitTime > 0,
        "impacto do StoneBrute ausente"
    )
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

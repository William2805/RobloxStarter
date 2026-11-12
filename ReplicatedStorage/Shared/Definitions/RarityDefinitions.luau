--!strict

local Types = require(script.Parent.Parent.Types)
local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

local function criarRecompensaReciclagem(
    materialId: Types.MaterialId,
    minimum: number,
    maximum: number,
    chance: number?
): Types.SalvageRewardDefinition
    return {
        MaterialId = materialId,
        MinAmount = minimum,
        MaxAmount = maximum,
        Chance = chance or 1,
    }
end
local byId: { [string]: Types.RarityDefinition } = {
    Common = {
        Id = "Common",
        DisplayName = "Comum",
        Chance = 54.9,
        IncomeMin = 25,
        IncomeMax = 150,
        OpeningSeconds = 3,
        WeightClass = "Light",
        VisualConfig = {
            Color = Color3.fromRGB(190, 190, 198),
            Scale = 0.9,
            GlowBrightness = 0,
            GlowRange = 0,
            ParticleRate = 0,
        },
        SalvageRewards = { criarRecompensaReciclagem("DungeonIron", 2, 3) },
    },
    Uncommon = {
        Id = "Uncommon",
        DisplayName = "Incomum",
        Chance = 25,
        IncomeMin = 150,
        IncomeMax = 500,
        OpeningSeconds = 5,
        WeightClass = "Light",
        VisualConfig = {
            Color = Color3.fromRGB(85, 230, 120),
            Scale = 1,
            GlowBrightness = 0.7,
            GlowRange = 7,
            ParticleRate = 0,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 4, 6),
            criarRecompensaReciclagem("ArcaneCrystal", 1, 1, 0.2),
        },
    },
    Rare = {
        Id = "Rare",
        DisplayName = "Raro",
        Chance = 12,
        IncomeMin = 500,
        IncomeMax = 1500,
        OpeningSeconds = 8,
        WeightClass = "Medium",
        VisualConfig = {
            Color = Color3.fromRGB(75, 145, 255),
            Scale = 1.08,
            GlowBrightness = 1.4,
            GlowRange = 10,
            ParticleRate = 5,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 6, 9),
            criarRecompensaReciclagem("ArcaneCrystal", 1, 2),
        },
    },
    Epic = {
        Id = "Epic",
        DisplayName = "Épico",
        Chance = 5,
        IncomeMin = 1500,
        IncomeMax = 3500,
        OpeningSeconds = 12,
        WeightClass = "Medium",
        VisualConfig = {
            Color = Color3.fromRGB(178, 85, 255),
            Scale = 1.18,
            GlowBrightness = 2.2,
            GlowRange = 13,
            ParticleRate = 9,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 10, 14),
            criarRecompensaReciclagem("ArcaneCrystal", 2, 3),
            criarRecompensaReciclagem("ArcaneCore", 1, 1, 0.25),
        },
    },
    Mythic = {
        Id = "Mythic",
        DisplayName = "Mítico",
        Chance = 2.5,
        IncomeMin = 3500,
        IncomeMax = 6500,
        OpeningSeconds = 18,
        WeightClass = "Heavy",
        VisualConfig = {
            Color = Color3.fromRGB(255, 76, 172),
            Scale = 1.32,
            GlowBrightness = 3.2,
            GlowRange = 17,
            ParticleRate = 15,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 15, 20),
            criarRecompensaReciclagem("ArcaneCrystal", 4, 6),
            criarRecompensaReciclagem("MythicCore", 1, 1),
        },
    },
    Legendary = {
        Id = "Legendary",
        DisplayName = "Lendário",
        Chance = 0.5,
        IncomeMin = 7500,
        IncomeMax = 12500,
        OpeningSeconds = 30,
        WeightClass = "Heavy",
        VisualConfig = {
            Color = Color3.fromRGB(255, 174, 45),
            Scale = 1.48,
            GlowBrightness = 4.2,
            GlowRange = 21,
            ParticleRate = 22,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 25, 35),
            criarRecompensaReciclagem("ArcaneCrystal", 8, 12),
            criarRecompensaReciclagem("LegendaryMaterial", 1, 2),
        },
    },
    Secret = {
        Id = "Secret",
        DisplayName = "Secreto",
        Chance = 0.1,
        IncomeMin = 20000,
        IncomeMax = 40000,
        OpeningSeconds = 45,
        WeightClass = "Heavy",
        VisualConfig = {
            Color = Color3.fromRGB(255, 55, 72),
            Scale = 1.65,
            GlowBrightness = 5.5,
            GlowRange = 26,
            ParticleRate = 32,
        },
        SalvageRewards = {
            criarRecompensaReciclagem("DungeonIron", 50, 75),
            criarRecompensaReciclagem("ArcaneCrystal", 15, 25),
            criarRecompensaReciclagem("LegendaryMaterial", 2, 3),
        },
    },
}
local order: { Types.Rarity } =
    congelarProfundamente({ "Common", "Uncommon", "Rare", "Epic", "Mythic", "Legendary", "Secret" })
local all: { Types.RarityDefinition } = {}
for _, id in order do
    table.insert(all, byId[id])
end
congelarProfundamente(all)
congelarProfundamente(byId)

local RarityDefinitions = {}

function RarityDefinitions.ObterPorId(id: string): Types.RarityDefinition?
    return byId[id]
end

function RarityDefinitions.ObterTodos(): { Types.RarityDefinition }
    return all
end

function RarityDefinitions.ObterOrdem(): { Types.Rarity }
    return order
end

return table.freeze(RarityDefinitions)

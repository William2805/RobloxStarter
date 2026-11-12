--!strict

local Types = require(script.Parent.Parent.Types)
local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

local byId: { [string]: Types.MaterialDefinition } = {
    DungeonIron = { Id = "DungeonIron", DisplayName = "Ferro de Masmorra" },
    ArcaneCrystal = { Id = "ArcaneCrystal", DisplayName = "Cristal Arcano" },
    ArcaneCore = { Id = "ArcaneCore", DisplayName = "Núcleo Arcano" },
    MythicCore = { Id = "MythicCore", DisplayName = "Núcleo Mítico" },
    LegendaryMaterial = { Id = "LegendaryMaterial", DisplayName = "Material Lendário" },
}
local all: { Types.MaterialDefinition } = {}
for _, definition in byId do
    table.insert(all, definition)
end
table.sort(all, function(a, b)
    return a.Id < b.Id
end)
congelarProfundamente(all)
congelarProfundamente(byId)

local MaterialDefinitions = {}

function MaterialDefinitions.ObterPorId(id: string): Types.MaterialDefinition?
    return byId[id]
end

function MaterialDefinitions.ObterTodos(): { Types.MaterialDefinition }
    return all
end

return table.freeze(MaterialDefinitions)

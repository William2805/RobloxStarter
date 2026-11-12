--!strict

local Types = require(script.Parent.Parent.Types)
local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

local all: { Types.EncounterRoomDefinition } = {
    { Id = "SmallGrotto", TemplateName = "SmallGrotto", Weight = 1 },
    { Id = "StoneArena", TemplateName = "StoneArena", Weight = 1 },
    { Id = "CrystalDen", TemplateName = "CrystalDen", Weight = 1 },
    { Id = "ArenaGuardiao", TemplateName = "ArenaGuardiao", Weight = 0 },
}
local byId: { [string]: Types.EncounterRoomDefinition } = {}
for _, definition in all do
    byId[definition.Id] = definition
end
congelarProfundamente(all)
congelarProfundamente(byId)

local EncounterRoomDefinitions = {}

function EncounterRoomDefinitions.ObterPorId(id: string): Types.EncounterRoomDefinition?
    return byId[id]
end

function EncounterRoomDefinitions.ObterTodos(): { Types.EncounterRoomDefinition }
    return all
end

return table.freeze(EncounterRoomDefinitions)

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


local all: { Types.EncounterRoomDefinition } = {
		{ Id = "SmallGrotto", TemplateName = "SmallGrotto", Weight = 1 },
		{ Id = "StoneArena", TemplateName = "StoneArena", Weight = 1 },
		{ Id = "CrystalDen", TemplateName = "CrystalDen", Weight = 1 },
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

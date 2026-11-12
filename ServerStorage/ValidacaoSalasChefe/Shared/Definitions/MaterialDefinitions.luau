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

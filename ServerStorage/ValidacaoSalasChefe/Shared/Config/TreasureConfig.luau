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

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
	PickupRange: number,
	DropPickupLockSeconds: number,
	DropLifetimeSeconds: number,
	SpawnLifetimeSeconds: number,
	ContributorPrioritySeconds: number,
	DepositRange: number,
	InitialPedestalCapacity: number,
	ChestPropName: string,
	MaxSecuredCargo: number,
	IncomeVariation: number,
	OpeningValueModifier: number,
	CarryWeightMultipliers: { [string]: number },
}

local config: Configuracao = {
	PickupRange = 10,
	DropPickupLockSeconds = 0.75,
	DropLifetimeSeconds = 60,
	SpawnLifetimeSeconds = 90,
	ContributorPrioritySeconds = 5,
	DepositRange = 10,
	InitialPedestalCapacity = 6,
	ChestPropName = "SealedChest",
	MaxSecuredCargo = 100,
	IncomeVariation = 0.15,
	OpeningValueModifier = 0.5,
	CarryWeightMultipliers = { Light = 0.95, Medium = 0.88, Heavy = 0.78 },
}

return congelarProfundamente(config)

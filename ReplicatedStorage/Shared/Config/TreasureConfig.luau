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

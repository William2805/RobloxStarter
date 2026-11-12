--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    WorkshopId: string,
    WorkshopCost: number,
    WorkshopWeaponLevel: number,
}

local config: Configuracao = {
    WorkshopId = "Workshop",
    WorkshopCost = 1000,
    WorkshopWeaponLevel = 2,
}

return congelarProfundamente(config)

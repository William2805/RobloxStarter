--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    MaxHealth: number,
    BaseWalkSpeed: number,
    MultiplicadorCorrida: number,
    CarrySpeedMultiplier: number,
    RecoverySlowMultiplier: number,
}

local config: Configuracao = {
    MaxHealth = 100,
    BaseWalkSpeed = 16,
    MultiplicadorCorrida = 1.5,
    CarrySpeedMultiplier = 0.9,
    RecoverySlowMultiplier = 0.65,
}

return congelarProfundamente(config)

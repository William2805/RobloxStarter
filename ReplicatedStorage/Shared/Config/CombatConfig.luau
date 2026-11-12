--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    ArcaneDamage: number,
    ArcaneCooldown: number,
    ArcaneRange: number,
    ArcaneMinimumDot: number,
    Dodge: {
        Distance: number,
        Duration: number,
        Cooldown: number,
        IFrameDelay: number,
        IFrameDuration: number,
    },
}

local config: Configuracao = {
    ArcaneDamage = 35,
    ArcaneCooldown = 4,
    ArcaneRange = 12,
    ArcaneMinimumDot = 0.35,
    Dodge = {
        Distance = 20,
        Duration = 0.45,
        Cooldown = 0.85,
        IFrameDelay = 0.115,
        IFrameDuration = 0.22,
    },
}

return congelarProfundamente(config)

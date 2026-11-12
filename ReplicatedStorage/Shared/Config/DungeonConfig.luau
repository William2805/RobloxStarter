--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    ActiveEncounters: number,
}

local config: Configuracao = {
    ActiveEncounters = 5,
}

return congelarProfundamente(config)

--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    ActiveEncounters: number,
}

local config: Configuracao = {
    -- Mínimo de entradas de chefe no mapa; o DungeonService usa todas as que existirem.
    ActiveEncounters = 5,
}

return congelarProfundamente(config)

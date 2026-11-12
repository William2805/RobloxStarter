--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = { Environment: string }
local config: Configuracao = { Environment = "dev" }

return congelarProfundamente(config)

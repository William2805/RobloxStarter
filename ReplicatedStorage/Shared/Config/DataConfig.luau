--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
    SchemaVersion: number,
    StorePrefix: string,
    AutosaveSeconds: number,
    SessionLeaseSeconds: number,
    LoadAttempts: number,
    LoadRetrySeconds: number,
    MaxOfflineSeconds: number,
}

local config: Configuracao = {
    SchemaVersion = 5,
    StorePrefix = "RUM_PlayerData_v1_",
    AutosaveSeconds = 60,
    SessionLeaseSeconds = 120,
    LoadAttempts = 3,
    LoadRetrySeconds = 2,
    MaxOfflineSeconds = 30 * 24 * 60 * 60,
}

return congelarProfundamente(config)

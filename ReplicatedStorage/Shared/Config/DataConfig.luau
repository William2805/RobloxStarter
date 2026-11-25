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
    SaveAttempts: number,
    SaveRetryBaseSeconds: number,
    AutosaveSpreadSeconds: number,
}

local config: Configuracao = {
    SchemaVersion = 5,
    StorePrefix = "RUM_PlayerData_v1_",
    AutosaveSeconds = 60,
    SessionLeaseSeconds = 120,
    LoadAttempts = 3,
    LoadRetrySeconds = 2,
    MaxOfflineSeconds = 30 * 24 * 60 * 60,
    -- Tentativas de UpdateAsync no save; espera = base * 2^(tentativa-1).
    SaveAttempts = 4,
    SaveRetryBaseSeconds = 1,
    -- Janela em que os saves do autosave são espalhados.
    AutosaveSpreadSeconds = 10,
}

return congelarProfundamente(config)

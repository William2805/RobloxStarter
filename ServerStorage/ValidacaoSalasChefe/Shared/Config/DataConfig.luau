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
	SchemaVersion: number,
	StorePrefix: string,
	AutosaveSeconds: number,
	SessionLeaseSeconds: number,
	LoadAttempts: number,
	LoadRetrySeconds: number,
	MaxOfflineSeconds: number,
}

local config: Configuracao = {
	SchemaVersion = 4,
	StorePrefix = "RUM_PlayerData_v1_",
	AutosaveSeconds = 60,
	SessionLeaseSeconds = 120,
	LoadAttempts = 3,
	LoadRetrySeconds = 2,
	MaxOfflineSeconds = 30 * 24 * 60 * 60,
}

return congelarProfundamente(config)

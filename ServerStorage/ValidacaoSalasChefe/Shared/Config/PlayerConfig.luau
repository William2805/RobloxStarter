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
	MaxHealth: number,
	MaxMana: number,
	ManaRegenerationPerSecond: number,
	ManaRegenerationDelay: number,
	BaseWalkSpeed: number,
	MultiplicadorCorrida: number,
	CarrySpeedMultiplier: number,
	RecoverySlowMultiplier: number,
}

local config: Configuracao = {
	MaxHealth = 100,
	MaxMana = 100,
	ManaRegenerationPerSecond = 10,
	ManaRegenerationDelay = 2,
	BaseWalkSpeed = 16,
	MultiplicadorCorrida = 1.5,
	CarrySpeedMultiplier = 0.9,
	RecoverySlowMultiplier = 0.65,
}

return congelarProfundamente(config)
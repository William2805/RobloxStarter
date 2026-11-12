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

local OfflineIncome = {}

local DAY = 24 * 60 * 60

-- Consome até o limite de segundos de uma faixa e retorna a renda ponderada junto do tempo ainda não processado.
local function acumularFaixa(
	remaining: number,
	bandSeconds: number,
	multiplier: number,
	rate: number
): (number, number)
	local seconds = math.min(remaining, bandSeconds)
	return seconds * multiplier * rate, remaining - seconds
end

-- Calcula renda offline progressivamente reduzida por dia, limitada ao período máximo e arredondada para baixo.
function OfflineIncome.calcular(
	elapsedSeconds: number,
	incomePerSecond: number,
	maximumSeconds: number
): number
	local remaining = math.clamp(math.floor(elapsedSeconds), 0, maximumSeconds)
	local rate = math.max(incomePerSecond, 0)
	local total = 0

	local earned
	earned, remaining = acumularFaixa(remaining, DAY, 1, rate)
	total += earned
	earned, remaining = acumularFaixa(remaining, DAY, 0.5, rate)
	total += earned
	earned, remaining = acumularFaixa(remaining, DAY, 0.25, rate)
	total += earned

	if remaining > 0 then
		total += remaining * 0.01 * rate
	end

	return math.floor(total)
end

return table.freeze(OfflineIncome)

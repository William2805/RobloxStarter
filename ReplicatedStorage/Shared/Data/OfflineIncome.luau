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

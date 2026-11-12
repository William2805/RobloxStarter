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

local NumberFormat = {}

local COMPACT_UNITS = table.freeze({
	{ Threshold = 1, Suffix = "" },
	{ Threshold = 1e3, Suffix = "K" },
	{ Threshold = 1e6, Suffix = "MI" },
	{ Threshold = 1e9, Suffix = "BI" },
	{ Threshold = 1e12, Suffix = "T" },
	{ Threshold = 1e15, Suffix = "QD" },
	{ Threshold = 1e18, Suffix = "QN" },
	{ Threshold = 1e21, Suffix = "SX" },
	{ Threshold = 1e24, Suffix = "SP" },
	{ Threshold = 1e27, Suffix = "OC" },
	{ Threshold = 1e30, Suffix = "NO" },
	{ Threshold = 1e33, Suffix = "DC" },
})

-- Converte um número não negativo em inteiro com pontos como separadores de milhares.
function NumberFormat.formatarInteiro(value: number): string
	local result = tostring(math.floor(math.max(0, value)))
	repeat
		local replaced
		result, replaced = string.gsub(result, "^(%-?%d+)(%d%d%d)", "%1.%2")
	until replaced == 0
	return result
end

-- Abrevia valores positivos com a maior unidade disponível, mantendo no máximo uma casa decimal.
-- Trata NaN, valores não positivos e infinito explicitamente para não exibir resultados ambíguos na interface.
function NumberFormat.compactar(value: number): string
	if value ~= value or value <= 0 then
		return "0"
	end
	if value == math.huge then
		return "∞"
	end

	local unitIndex = 1
	for index = #COMPACT_UNITS, 1, -1 do
		if value >= COMPACT_UNITS[index].Threshold then
			unitIndex = index
			break
		end
	end

	local unit = COMPACT_UNITS[unitIndex]
	local scaled = value / unit.Threshold
	local rounded = math.floor(scaled * 10 + 0.5) / 10
	if rounded >= 1000 and unitIndex < #COMPACT_UNITS then
		unitIndex += 1
		unit = COMPACT_UNITS[unitIndex]
		scaled = value / unit.Threshold
		rounded = math.floor(scaled * 10 + 0.5) / 10
	end

	local formatted = if rounded == math.floor(rounded)
		then tostring(math.floor(rounded))
		else string.format("%.1f", rounded)
	return formatted .. unit.Suffix
end

return table.freeze(NumberFormat)

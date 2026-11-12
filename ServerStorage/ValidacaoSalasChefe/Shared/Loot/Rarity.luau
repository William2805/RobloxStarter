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

local RarityDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.RarityDefinitions)

local Rarity = {}
local EXPONENTS =
	{ Common = 0, Uncommon = 1, Rare = 2, Epic = 3, Mythic = 4, Legendary = 5, Secret = 6 }

-- Amplifica o peso base conforme a sorte e o grau da raridade, limitando sorte e pesos a faixas seguras.
function Rarity.calcularPesoAjustado(baseWeight: number, rarity: string, luck: number): number
	local exponent = EXPONENTS[rarity] or 0
	local clampedLuck = math.clamp(luck, 0, 500)
	return math.max(0, baseWeight) * (1 + clampedLuck / 100) ^ exponent
end

-- Constrói a distribuição de raridades na ordem configurada, aplica sorte e seleciona uma faixa pelo peso acumulado.
function Rarity.sortear(weights: { [string]: number }?, luck: number?, random: Random?): string
	local rng = random or Random.new()
	local source = weights or {}
	local weighted, total = {}, 0
	for _, rarity in RarityDefinitions.ObterOrdem() do
		local baseWeight = source[rarity] or assert(RarityDefinitions.ObterPorId(rarity)).Chance
		local weight = Rarity.calcularPesoAjustado(baseWeight, rarity, luck or 0)
		total += weight
		table.insert(weighted, { Rarity = rarity, Weight = weight })
	end
	assert(total > 0, "RUM: distribuição de raridade sem peso")
	local value, cursor = rng:NextNumber(0, total), 0
	for _, entry in weighted do
		cursor += entry.Weight
		if value <= cursor then
			return entry.Rarity
		end
	end
	return weighted[#weighted].Rarity
end

return table.freeze(Rarity)

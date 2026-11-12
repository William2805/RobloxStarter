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

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)
local TreasureDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local RarityDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.RarityDefinitions)

local TreasureEconomy = {}

-- Sorteia uma variação em torno da renda base e limita o resultado à faixa econômica definida pela raridade.
function TreasureEconomy.sortearRenda(rewardId: string, random: Random?): number
	local definition = TreasureDefinitions.ObterPorId(rewardId)
	assert(definition, `RUM: tesouro desconhecido {rewardId}`)
	local rarity = assert(RarityDefinitions.ObterPorId(definition.Rarity), "RUM: raridade desconhecida")
	local rng = random or Random.new()
	local variation =
		rng:NextNumber(-TreasureConfig.IncomeVariation, TreasureConfig.IncomeVariation)
	return math.clamp(
		math.floor(definition.BaseIncomePerSecond * (1 + variation) + 0.5),
		rarity.IncomeMin,
		rarity.IncomeMax
	)
end

-- Converte um valor persistido em inteiro e o restringe aos limites válidos da recompensa e de sua raridade.
function TreasureEconomy.sanitizarRenda(rewardId: string, value: any): number
	local definition = TreasureDefinitions.ObterPorId(rewardId)
	assert(definition, `RUM: tesouro desconhecido {rewardId}`)
	local rarity = assert(RarityDefinitions.ObterPorId(definition.Rarity), "RUM: raridade desconhecida")
	return math.clamp(
		math.floor(tonumber(value) or definition.BaseIncomePerSecond),
		rarity.IncomeMin,
		rarity.IncomeMax
	)
end

-- Calcula a duração de abertura elevando o tempo base conforme a renda ocupa uma posição maior na faixa da raridade.
function TreasureEconomy.calcularSegundosAbertura(rewardId: string, incomePerSecond: number): number
	local definition = TreasureDefinitions.ObterPorId(rewardId)
	assert(definition, `RUM: tesouro desconhecido {rewardId}`)
	local rarity = assert(RarityDefinitions.ObterPorId(definition.Rarity), "RUM: raridade desconhecida")
	local range = rarity.IncomeMax - rarity.IncomeMin
	local position = if range > 0
		then math.clamp((incomePerSecond - rarity.IncomeMin) / range, 0, 1)
		else 0
	return math.ceil(rarity.OpeningSeconds * (1 + TreasureConfig.OpeningValueModifier * position))
end

-- Avalia independentemente cada recompensa de reciclagem e soma as quantidades sorteadas por material.
function TreasureEconomy.sortearReciclagem(rewardId: string, random: Random?): { [string]: number }
	local definition = TreasureDefinitions.ObterPorId(rewardId)
	assert(definition, `RUM: tesouro desconhecido {rewardId}`)
	local rng = random or Random.new()
	local result: { [string]: number } = {}
	for _, reward in definition.SalvageRewards do
		if rng:NextNumber() <= reward.Chance then
			result[reward.MaterialId] = (result[reward.MaterialId] or 0)
				+ rng:NextInteger(reward.MinAmount, reward.MaxAmount)
		end
	end
	return result
end

return table.freeze(TreasureEconomy)

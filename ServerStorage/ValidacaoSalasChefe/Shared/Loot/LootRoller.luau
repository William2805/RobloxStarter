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

local TreasureDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local LootTableDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.LootTableDefinitions)

local Rarity = require(script.Parent.Rarity)
local LootRoller = {}

-- Delega à regra de raridade o ajuste de um peso base conforme a raridade e a sorte do jogador.
function LootRoller.calcularPesoAjustado(baseWeight: number, rarity: string, luck: number): number
	return Rarity.calcularPesoAjustado(baseWeight, rarity, luck)
end

-- Sorteia primeiro a raridade ponderada e depois uma recompensa disponível nessa faixa da tabela solicitada.
-- Asserções denunciam configurações desconhecidas ou faixas sem itens em vez de produzir um prêmio inválido.
function LootRoller.sortear(tableId: string, luck: number, random: Random?): string
	local definition = LootTableDefinitions.ObterPorId(tableId)
	assert(definition, `RUM: tabela de loot desconhecida {tableId}`)
	local rng = random or Random.new()
	local rarity = Rarity.sortear(definition.RarityWeights, luck, rng)
	local rewards = definition.RewardsByRarity[rarity]
	assert(rewards and #rewards > 0, `RUM: tabela {tableId} sem recompensa {rarity}`)
	local rewardId = rewards[rng:NextInteger(1, #rewards)]
	assert(TreasureDefinitions.ObterPorId(rewardId), `RUM: recompensa desconhecida {rewardId}`)
	return rewardId
end

return table.freeze(LootRoller)

--!strict

local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local LootTableDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.LootTableDefinitions)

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

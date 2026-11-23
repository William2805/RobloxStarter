--!strict

local LimitesRemotes = require(game:GetService("ReplicatedStorage").Shared.Config.LimitesRemotes)

-- Confirma que cada intervalo de Remote é número positivo e finito, que as ações usadas pelos handlers existem e que a tabela está congelada.

local ACOES_USADAS = {
    "RequestUpgrade",
    "RequestTreasureInteraction",
    "SolicitarSalas",
    "EstadoInventario",
    "AjustarDash",
    "Dodge",
    "RequestAttack",
    "DefinirCorrida",
    "DefinirAtaqueMantido",
    "DefinirEspaco",
    "DefinirBloqueio",
    "AjustarMiraAtaque",
    "SalaPronta",
    "Pronto",
    "FalhaCarregamento",
}

return function()
    local limites: { [string]: any } = LimitesRemotes :: any

    for chave, intervalo in limites do
        assert(typeof(intervalo) == "number", `{chave}: intervalo deve ser número`)
        assert(intervalo > 0, `{chave}: intervalo deve ser maior que zero`)
        assert(intervalo < math.huge, `{chave}: intervalo deve ser finito`)
    end

    for _, chave in ACOES_USADAS do
        assert(typeof(limites[chave]) == "number", `{chave}: limite ausente em LimitesRemotes`)
    end

    assert(table.isfrozen(LimitesRemotes), "LimitesRemotes deve estar congelada")
end

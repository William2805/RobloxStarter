--!strict

local Configuracao = require(script.Parent.Parent.Config.PlayerConfig)

local RegrasCorrida = {}

function RegrasCorrida.PodeCorrer(
    solicitada: boolean,
    acao: string,
    ataqueMantido: boolean,
    derrubado: boolean,
    vivo: boolean,
    sentado: boolean
): boolean
    return solicitada
        and acao == "Idle"
        and not ataqueMantido
        and not derrubado
        and vivo
        and not sentado
end

function RegrasCorrida.CalcularVelocidade(
    correndo: boolean,
    multiplicadorPeso: number,
    recuperando: boolean,
    derrubado: boolean
): number
    if derrubado then
        return 0
    end
    return Configuracao.BaseWalkSpeed
        * (if correndo then Configuracao.MultiplicadorCorrida else 1)
        * multiplicadorPeso
        * (if recuperando then Configuracao.RecoverySlowMultiplier else 1)
end

function RegrasCorrida.ObterAnimacao(
    equipada: boolean,
    carregandoBau: boolean,
    correndo: boolean
): string
    if carregandoBau then
        return if correndo then "corrida_bau" else "caminhada_bau"
    end
    if equipada then
        return if correndo then "corrida_espada" else "walk_espada"
    end
    return if correndo then "corrida_livre" else "walk"
end

return table.freeze(RegrasCorrida)

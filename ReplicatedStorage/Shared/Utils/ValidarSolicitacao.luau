--!strict

local ValidarSolicitacao = {}

local LIMITE_SUPERIOR = 1e9

-- Informa se o valor recebido do cliente é um número de sequência válido: inteiro finito em [1, 1e9).
function ValidarSolicitacao.ehValida(valor: any): boolean
    return typeof(valor) == "number"
        and valor == valor
        and valor % 1 == 0
        and valor >= 1
        and valor < LIMITE_SUPERIOR
end

-- Valida o número de sequência e exige que seja estritamente maior que o último aceito (anti-replay).
function ValidarSolicitacao.ehNova(valor: any, ultimaAceita: number?): boolean
    return ValidarSolicitacao.ehValida(valor) and valor > (ultimaAceita or 0)
end

return table.freeze(ValidarSolicitacao)

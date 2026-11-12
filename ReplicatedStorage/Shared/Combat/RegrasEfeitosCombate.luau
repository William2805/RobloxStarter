--!strict

local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoEfeitosCombate)

local Regras = {}

function Regras.EventoAtual(inicio: any, agora: number): boolean
    return typeof(inicio) == "number"
        and inicio == inicio
        and math.abs(agora - inicio) <= Configuracao.ValidadeEvento
end

function Regras.ObterSomAcerto(forte: boolean): string
    return if forte then Configuracao.Sons.AcertoForte else Configuracao.Sons.Acerto
end

function Regras.PodeEmitirCorrida(
    correndo: boolean,
    acao: any,
    noChao: boolean,
    velocidade: number,
    impedido: boolean
): boolean
    return correndo and acao == "Idle" and noChao and velocidade > 1 and not impedido
end

function Regras.ObterQuantidade(valor: any): number
    return if typeof(valor) == "number" and valor == valor
        then math.clamp(math.floor(valor), 0, 100)
        else 1
end

return Regras

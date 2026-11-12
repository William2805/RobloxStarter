--!strict

local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoElemental)

local Regras = {}

function Regras.AtualizarAgressividade(valor: number, recompensa: number, intervalo: number): number
    local variacao = recompensa - valor * Configuracao.RetornoAgressividade * intervalo
    return math.clamp(
        valor + math.clamp(variacao, -Configuracao.LimiteVariacao, Configuracao.LimiteVariacao),
        -1,
        1
    )
end

function Regras.ObterPerfil(valor: number): string
    return if valor > 0.25 then "Agressiva" elseif valor < -0.25 then "Defensiva" else "Neutra"
end

function Regras.ParryValido(
    inicio: number?,
    agora: number,
    bloqueando: boolean,
    frontal: boolean
): boolean
    return inicio ~= nil
        and inicio > 0
        and agora >= inicio
        and agora - inicio < Configuracao.JanelaParry
        and bloqueando
        and frontal
end

function Regras.ObterBonus(quantidade: number): number
    return math.min(Configuracao.LimiteBonus, math.max(0, quantidade) * Configuracao.BonusPorParry)
end

function Regras.BonusVigente(agora: number, expira: number): boolean
    return agora < expira
end

function Regras.EscolherAcao(
    pesos: { [string]: number },
    disponiveis: { [string]: boolean },
    sorteio: number
): string
    local total = 0
    for nome, peso in pesos do
        if disponiveis[nome] then
            total += peso
        end
    end
    if total <= 0 then
        return "Reposicionar"
    end
    local nomes = {}
    for nome in pesos do
        table.insert(nomes, nome)
    end
    table.sort(nomes)
    local restante = math.clamp(sorteio, 0, 0.999999) * total
    for _, nome in nomes do
        if disponiveis[nome] then
            restante -= pesos[nome]
            if restante < 0 then
                return nome
            end
        end
    end
    return "Reposicionar"
end

return table.freeze(Regras)

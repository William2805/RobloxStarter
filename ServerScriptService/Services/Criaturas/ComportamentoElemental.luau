--!strict

local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Regras = require(Armazenamento.Shared.Combat.RegrasElemental)

local Comportamento = {}

function Comportamento.Decidir(
    valor: number,
    distancia: number,
    podeCombo: boolean,
    podeDash: boolean,
    sorteio: number
): string
    local perfil = Regras.ObterPerfil(valor)
    local ideal = if perfil == "Agressiva"
        then Configuracao.Distancias.Agressiva
        elseif perfil == "Defensiva" then Configuracao.Distancias.Defensiva
        else Configuracao.Distancias.Neutra
    if distancia > ideal + 3 then
        return "Aproximar"
    end
    return Regras.EscolherAcao(Configuracao.Pesos[perfil], {
        Aproximar = distancia > Configuracao.Distancias.Ataque - 0.5,
        Combo = podeCombo and distancia <= Configuracao.Distancias.Ataque,
        Dash = podeDash,
        Bloqueio = true,
        Reposicionar = true,
    }, sorteio)
end

return table.freeze(Comportamento)

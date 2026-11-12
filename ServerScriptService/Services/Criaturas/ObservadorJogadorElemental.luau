--!strict

export type Amostra = {
    Tempo: number,
    Distancia: number,
    Bloqueando: boolean,
    Atacando: boolean,
    Alvo: Model?,
    Jogador: Player?,
}

local Observador = {}
Observador.__index = Observador

function Observador.Novo(configuracao: any): any
    return setmetatable({
        Configuracao = configuracao,
        Amostras = {} :: { Amostra },
        Parries = {} :: { number },
        Ultima = nil :: Amostra?,
        DefesaDesde = nil :: number?,
    }, Observador)
end

function Observador.Registrar(self: any, amostra: Amostra)
    table.insert(self.Amostras, table.clone(amostra))
end

function Observador.RegistrarParry(self: any, instante: number)
    table.insert(self.Parries, instante)
end

function Observador.Obter(self: any, agora: number): (Amostra?, string, number)
    local configuracao = self.Configuracao
    local limite = agora - configuracao.TempoReacao
    local corte = limite - configuracao.JanelaObservacao
    local bloqueios = 0
    local ataques = 0
    local quantidade = 0
    local primeira = nil
    local ultima = self.Ultima
    for _, amostra in self.Amostras do
        if amostra.Tempo <= limite then
            if not ultima or amostra.Tempo > ultima.Tempo then
                if amostra.Bloqueando then
                    self.DefesaDesde = self.DefesaDesde or amostra.Tempo
                else
                    self.DefesaDesde = nil
                end
                ultima = amostra
            end
            if amostra.Tempo >= corte then
                primeira = primeira or amostra.Tempo
                quantidade += 1
                bloqueios += if amostra.Bloqueando then 1 else 0
                ataques += if amostra.Atacando then 1 else 0
            end
        end
    end
    self.Ultima = ultima
    local parries = 0
    for _, instante in self.Parries do
        if instante >= corte and instante <= limite then
            parries += 1
        end
    end
    while self.Amostras[1] and self.Amostras[1].Tempo < corte do
        table.remove(self.Amostras, 1)
    end
    while self.Parries[1] and self.Parries[1] < corte do
        table.remove(self.Parries, 1)
    end
    local padrao = "Misto"
    if primeira and ultima and ultima.Tempo - primeira >= configuracao.HistoricoMinimo then
        if
            bloqueios / quantidade >= configuracao.FracaoDefensiva
            or parries >= configuracao.ParriesDefensivos
        then
            padrao = "Defensivo"
        elseif ataques / quantidade >= configuracao.FracaoOfensiva then
            padrao = "Ofensivo"
        end
    end
    local defesa = if self.DefesaDesde and ultima then ultima.Tempo - self.DefesaDesde else 0
    return ultima, padrao, defesa
end

function Observador.ObterEstado(
    self: any,
    distancia: number,
    padrao: string,
    fracaoVida: number
): string
    local faixa = if distancia <= self.Configuracao.DistanciaPerto
        then "Perto"
        elseif distancia <= self.Configuracao.DistanciaMedia then "Media"
        else "Longe"
    local vida = if fracaoVida <= self.Configuracao.VidaBaixa then "Baixa" else "Alta"
    return faixa .. ":" .. padrao .. ":" .. vida
end

function Observador.Limpar(self: any)
    table.clear(self.Amostras)
    table.clear(self.Parries)
    self.Ultima = nil
    self.DefesaDesde = nil
end

return Observador

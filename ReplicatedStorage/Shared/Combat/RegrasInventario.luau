--!strict

local Regras = {}

function Regras.TempoRestante(agora: number, disponivelEm: number): number
    return math.max(0, math.ceil(disponivelEm - agora))
end

function Regras.PodeAbrir(estado: any): boolean
    return estado.Vivo
        and estado.NoChao
        and estado.Acao == "Idle"
        and not estado.Impedido
        and not estado.Carregando
        and Regras.TempoRestante(estado.Agora, estado.DisponivelEm) == 0
end

return table.freeze(Regras)

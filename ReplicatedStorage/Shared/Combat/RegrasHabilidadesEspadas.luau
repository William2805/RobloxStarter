--!strict

local Regras = {}

function Regras.QuadrosAvanco(anterior: Vector3, atual: Vector3, frente: Vector3): { CFrame }
    -- Inclui a origem e o fim mesmo se um quadro durar mais que o dash inteiro.
    local distancia = (atual - anterior).Magnitude
    local passos = math.max(1, math.ceil(math.min(distancia, 32) / 0.5))
    local quadros = {}
    for indice = 0, passos do
        local ponto = anterior:Lerp(atual, indice / passos)
        table.insert(quadros, CFrame.lookAt(ponto, ponto + frente))
    end
    return quadros
end

-- Destino do alvo capturado: a `distancia` studs a frente do atacante, na altura do alvo e virado para o atacante.
function Regras.DestinoCaptura(
    quadroAtacante: CFrame,
    posicaoAlvo: Vector3,
    distancia: number
): CFrame
    local frente = quadroAtacante.LookVector * Vector3.new(1, 0, 1)
    frente = if frente.Magnitude > 0.001 then frente.Unit else Vector3.new(0, 0, -1)
    local base = quadroAtacante.Position
    local ponto = Vector3.new(base.X, posicaoAlvo.Y, base.Z) + frente * distancia
    return CFrame.lookAt(ponto, ponto - frente)
end

function Regras.ProgressoCarga(agora: number, inicio: number, duracao: number): number
    return math.clamp((agora - inicio) / duracao, 0, 1)
end

function Regras.DanoCarregado(progresso: number, minimo: number, maximo: number): number
    return minimo + (maximo - minimo) * math.clamp(progresso, 0, 1)
end

function Regras.GuardarCombo(etapa: number, prazo: number, agora: number): any
    local restante = math.max(0, prazo - agora)
    return { Etapa = if restante > 0 then etapa else 0, Restante = restante }
end

function Regras.RestaurarCombo(combo: any, agora: number): (number, number)
    return combo.Etapa, if combo.Etapa > 0 then agora + combo.Restante else 0
end

function Regras.InterrompeSequencia(impacto: any): boolean
    return impacto.Finalizador == true or impacto.InterrupcaoForte == true
end

function Regras.PodeAtingir(ragdoll: boolean, habilidade: string): boolean
    return not ragdoll or habilidade == "CorteVendaval"
end

return table.freeze(Regras)

--!strict

-- Regras puras (sem Instance) do plano de movimento do elemental: amostragem, interpolação e
-- validação. O servidor gera o plano; o dono da posse de rede o executa; o servidor confere.
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Tipos = require(Armazenamento.Shared.Types)

export type Plano = Tipos.PlanoMovimentoElemental

local PlanoMovimento = {}

local function horizontal(vetor: Vector3): Vector3
    return Vector3.new(vetor.X, 0, vetor.Z)
end

-- Amostra posicaoEm(tempo) a TaxaAmostras Hz. Para na primeira amostra recusada por `aceitar`.
function PlanoMovimento.Amostrar(
    origem: Vector3,
    duracao: number,
    posicaoEm: (tempo: number) -> Vector3,
    aceitar: ((de: Vector3, para: Vector3) -> boolean)?
): { Vector3 }
    local taxa = Configuracao.MovimentoCliente.TaxaAmostras
    local pontos = { origem }
    for indice = 1, math.max(1, math.ceil(duracao * taxa)) do
        local ponto = posicaoEm(indice / taxa)
        if aceitar and not aceitar(pontos[#pontos], ponto) then
            break
        end
        table.insert(pontos, ponto)
    end
    return pontos
end

function PlanoMovimento.PosicaoEsperada(plano: Plano, instante: number): Vector3
    local pontos = plano.Pontos
    local quantidade = #pontos
    if quantidade == 0 then
        return Vector3.zero
    end
    local posicao = (instante - plano.Instante) * Configuracao.MovimentoCliente.TaxaAmostras + 1
    if posicao <= 1 or quantidade == 1 then
        return pontos[1]
    end
    if posicao >= quantidade then
        return pontos[quantidade]
    end
    local indice = math.floor(posicao)
    return pontos[indice]:Lerp(pontos[indice + 1], posicao - indice)
end

-- Velocidade horizontal máxima do plano na janela [instante - janela, instante + janela].
function PlanoMovimento.VelocidadeEsperada(plano: Plano, instante: number, janela: number?): number
    local taxa = Configuracao.MovimentoCliente.TaxaAmostras
    local margem = janela or 0.1
    local pontos = plano.Pontos
    local primeiro =
        math.max(1, math.floor((instante - margem - plano.Instante) * taxa) + 1)
    local ultimo =
        math.min(#pontos - 1, math.ceil((instante + margem - plano.Instante) * taxa) + 1)
    local maximo = 0
    for indice = primeiro, ultimo do
        maximo = math.max(maximo, horizontal(pontos[indice + 1] - pontos[indice]).Magnitude * taxa)
    end
    return maximo
end

-- Menor desvio horizontal entre a posição real e a esperada em [instante - atraso, instante].
-- `atraso` compensa a latência de replicação do dono da posse (a posição vista pelo servidor
-- reflete o cliente de alguns instantes atrás).
function PlanoMovimento.Desvio(
    plano: Plano,
    instante: number,
    posicao: Vector3,
    atraso: number?
): number
    local janela = math.max(0, atraso or 0)
    local passos = if janela > 0 then 6 else 0
    local menor = math.huge
    for indice = 0, passos do
        local tempo = instante - (if passos > 0 then janela * indice / passos else 0)
        menor = math.min(menor, horizontal(posicao - PlanoMovimento.PosicaoEsperada(plano, tempo)).Magnitude)
    end
    return menor
end

function PlanoMovimento.Terminou(plano: Plano, instante: number, folga: number): boolean
    return instante >= plano.Instante + plano.Duracao + folga
end

-- Violação de posição ou de velocidade horizontal (a velocidade tem uma folga fixa pequena,
-- porque planos lentos como o recuo leve ficariam abaixo do ruído da física).
function PlanoMovimento.Violou(
    plano: Plano,
    instante: number,
    posicao: Vector3,
    velocidade: Vector3,
    atraso: number?
): (boolean, string?)
    local parametros = Configuracao.MovimentoCliente
    if PlanoMovimento.Desvio(plano, instante, posicao, atraso) > parametros.ToleranciaPosicao then
        return true, "Posicao"
    end
    if
        math.abs(posicao.Y - PlanoMovimento.PosicaoEsperada(plano, instante).Y)
        > parametros.ToleranciaPosicao * 3
    then
        return true, "Altura"
    end
    local limite = PlanoMovimento.VelocidadeEsperada(plano, instante) * parametros.ToleranciaVelocidade
        + 2
    if horizontal(velocidade).Magnitude > limite then
        return true, "Velocidade"
    end
    return false, nil
end

-- Curva exponencial do avanço do combo: fração percorrida em [0, 1].
function PlanoMovimento.FracaoExponencial(progresso: number): number
    local p = math.clamp(progresso, 0, 1)
    return (math.exp(4.5 * p) - 1) / (math.exp(4.5) - 1)
end

-- Recuo suave sem curva autoral (desacelera até parar).
function PlanoMovimento.FracaoDesaceleracao(progresso: number): number
    local restante = 1 - math.clamp(progresso, 0, 1)
    return 1 - restante * restante
end

-- Distância acumulada de uma curva do catálogo (Posicao[3] a 30 Hz), com multiplicador.
function PlanoMovimento.DistanciaCurva(curva: any, tempo: number, multiplicador: number): number
    local total = #curva
    if total == 0 then
        return 0
    end
    local indice = math.min(math.floor(tempo * 30) + 1, total)
    local proximo = math.min(indice + 1, total)
    local fator = math.clamp(tempo * 30 - (indice - 1), 0, 1)
    local atual, seguinte = curva[indice].Posicao[3], curva[proximo].Posicao[3]
    return math.max(0, atual + (seguinte - atual) * fator) * multiplicador
end

-- Ponto a `distancia` de arco ao longo de uma polilinha (limitado ao último ponto).
function PlanoMovimento.PontoNoCaminho(caminho: { Vector3 }, distancia: number): Vector3
    local restante = math.max(0, distancia)
    for indice = 2, #caminho do
        local segmento = caminho[indice] - caminho[indice - 1]
        local comprimento = segmento.Magnitude
        if restante <= comprimento and comprimento > 0 then
            return caminho[indice - 1] + segmento * (restante / comprimento)
        end
        restante -= comprimento
    end
    return caminho[#caminho]
end

-- Distância acumulada de um perfil de velocidade (integração numérica a 120 Hz).
function PlanoMovimento.IntegrarVelocidade(velocidadeEm: (tempo: number) -> number, tempo: number): number
    local passo = 1 / 120
    local total = 0
    local t = 0
    while t < tempo do
        local dt = math.min(passo, tempo - t)
        total += velocidadeEm(t + dt * 0.5) * dt
        t += dt
    end
    return total
end

return PlanoMovimento

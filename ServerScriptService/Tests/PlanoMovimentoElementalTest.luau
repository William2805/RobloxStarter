--!strict

-- Regras puras do plano de movimento do elemental: amostragem a 30 Hz, posição esperada
-- interpolada, desvio com janela de latência e violação por posição, altura e velocidade.
local Armazenamento = game:GetService("ReplicatedStorage")

local PlanoMovimento = require(Armazenamento.Shared.Combat.PlanoMovimentoElemental)
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)

type Plano = any

local TAXA = Configuracao.MovimentoCliente.TaxaAmostras
local TOLERANCIA = Configuracao.MovimentoCliente.ToleranciaPosicao
local TOLERANCIA_VELOCIDADE = Configuracao.MovimentoCliente.ToleranciaVelocidade

-- Plano linear em X com `velocidade` studs/s, uma amostra por 1/TAXA segundos.
local function planoLinear(instante: number, duracao: number, velocidade: number): Plano
    local pontos = {}
    for indice = 0, math.ceil(duracao * TAXA) do
        table.insert(pontos, Vector3.new(velocidade * indice / TAXA, 0, 0))
    end
    return { Identificador = 1, Tipo = "Avanco", Instante = instante, Duracao = duracao, Pontos = pontos }
end

local function perto(a: number, b: number, margem: number?): boolean
    return math.abs(a - b) <= (margem or 1e-6)
end

return function()
    -- Amostragem: 30 Hz a partir da origem, com teto de duração mínima de uma amostra.
    do
        local pontos = PlanoMovimento.Amostrar(Vector3.zero, 0.5, function(tempo: number)
            return Vector3.new(tempo * 10, 0, 0)
        end)
        assert(#pontos == 16, "0,5 s a 30 Hz deve gerar origem + 15 amostras")
        assert(perto(pontos[#pontos].X, 5), "Última amostra deve estar em 0,5 s")
        assert(perto(pontos[2].X, 10 / TAXA), "Primeira amostra deve estar em 1/30 s")

        local minimo = PlanoMovimento.Amostrar(Vector3.zero, 0.001, function()
            return Vector3.one
        end)
        assert(#minimo == 2, "Duração quase nula ainda deve gerar uma amostra")

        local recusadas = PlanoMovimento.Amostrar(Vector3.zero, 0.5, function(tempo: number)
            return Vector3.new(tempo * 10, 0, 0)
        end, function(_de: Vector3, para: Vector3)
            return para.X < 0.9
        end)
        assert(#recusadas == 3, "Amostra recusada interrompe o plano antes de entrar")
        assert(recusadas[#recusadas].X < 0.9)
    end

    -- Posição esperada: interpolação, clamp no início e no fim, plano vazio.
    do
        local plano: Plano = {
            Identificador = 2,
            Tipo = "Recuo",
            Instante = 10,
            Duracao = 1,
            Pontos = { Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(2, 0, 0) },
        }
        local meio = PlanoMovimento.PosicaoEsperada(plano, 10 + 0.5 / TAXA)
        assert(perto(meio.X, 0.5, 1e-4), "Entre duas amostras deve interpolar")
        assert(PlanoMovimento.PosicaoEsperada(plano, 9).X == 0, "Antes do início fica na origem")
        assert(PlanoMovimento.PosicaoEsperada(plano, 50).X == 2, "Após o fim fica na última amostra")
        local vazio: Plano = { Identificador = 3, Tipo = "Parar", Instante = 0, Duracao = 0, Pontos = {} }
        assert(PlanoMovimento.PosicaoEsperada(vazio, 1) == Vector3.zero, "Plano vazio é zero")
    end

    -- Velocidade horizontal: 30 studs/s em X; altura não entra no cálculo.
    do
        local plano = planoLinear(0, 1, 30)
        assert(perto(PlanoMovimento.VelocidadeEsperada(plano, 0.5), 30, 1e-3), "Velocidade linear")
        local subindo: Plano = {
            Identificador = 4,
            Tipo = "Avanco",
            Instante = 0,
            Duracao = 1,
            Pontos = { Vector3.zero, Vector3.new(0, 10, 0), Vector3.new(0, 20, 0) },
        }
        assert(PlanoMovimento.VelocidadeEsperada(subindo, 0.5) == 0, "Subida pura não é velocidade horizontal")
        local unico: Plano = { Identificador = 5, Tipo = "Parar", Instante = 0, Duracao = 0, Pontos = { Vector3.zero } }
        assert(PlanoMovimento.VelocidadeEsperada(unico, 0) == 0, "Plano de um ponto não tem velocidade")
    end

    -- Desvio: sem latência mede a distância exata; com latência aceita a posição de instantes atrás.
    do
        local plano = planoLinear(0, 1, 30)
        local atrasada = PlanoMovimento.PosicaoEsperada(plano, 0.5 - 0.2)
        assert(PlanoMovimento.Desvio(plano, 0.5, atrasada) > 5, "Sem janela, 0,2 s de atraso é desvio")
        assert(PlanoMovimento.Desvio(plano, 0.5, atrasada, 0.2) < 1e-3, "Janela de 0,2 s absorve o atraso")
        assert(PlanoMovimento.Desvio(plano, 0.5, atrasada, 0.1) > 1, "Janela menor que o atraso não basta")
    end

    -- Violação por posição (desvio horizontal estritamente acima da tolerância).
    do
        local plano = planoLinear(0, 1, 30)
        local origem = PlanoMovimento.PosicaoEsperada(plano, 0)
        local dentro, motivo = PlanoMovimento.Violou(plano, 0, origem + Vector3.new(TOLERANCIA, 0, 0), Vector3.zero)
        assert(not dentro and motivo == nil, "Desvio igual à tolerância não é violação")
        dentro, motivo = PlanoMovimento.Violou(plano, 0, origem + Vector3.new(TOLERANCIA + 0.01, 0, 0), Vector3.zero)
        assert(dentro and motivo == "Posicao", "Desvio acima da tolerância é violação de posição")
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, PlanoMovimento.PosicaoEsperada(plano, 0.5), Vector3.zero)
        assert(not dentro, "Posição exatamente no plano não é violação")

        local lagado = PlanoMovimento.PosicaoEsperada(plano, 0.3)
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, lagado, Vector3.zero)
        assert(dentro and motivo == "Posicao", "Sem janela, posição de 0,2 s atrás é violação")
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, lagado, Vector3.zero, 0.25)
        assert(not dentro, "Janela de latência de 0,25 s aceita a posição de 0,2 s atrás")
    end

    -- Violação por altura (tolerância vertical é 3 x tolerância horizontal).
    do
        local plano = planoLinear(0, 1, 30)
        local esperada = PlanoMovimento.PosicaoEsperada(plano, 0.5)
        local dentro, motivo = PlanoMovimento.Violou(plano, 0.5, esperada + Vector3.new(0, TOLERANCIA * 3 - 0.1, 0), Vector3.zero)
        assert(not dentro, "Altura dentro de 3x a tolerância não é violação")
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, esperada + Vector3.new(0, TOLERANCIA * 3 + 0.1, 0), Vector3.zero)
        assert(dentro and motivo == "Altura", "Altura fora da faixa é violação de altura")
    end

    -- Violação por velocidade: limite = velocidade esperada * tolerância + 2 studs/s.
    do
        local plano = planoLinear(0, 1, 30)
        local esperada = PlanoMovimento.PosicaoEsperada(plano, 0.5)
        local limite = 30 * TOLERANCIA_VELOCIDADE + 2
        local dentro, motivo = PlanoMovimento.Violou(plano, 0.5, esperada, Vector3.new(limite - 0.1, 0, 0))
        assert(not dentro, "Velocidade abaixo do limite não é violação")
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, esperada, Vector3.new(limite + 0.1, 0, 0))
        assert(dentro and motivo == "Velocidade", "Velocidade acima do limite é violação")
        dentro, motivo = PlanoMovimento.Violou(plano, 0.5, esperada, Vector3.new(0, 500, 0))
        assert(not dentro, "Velocidade vertical não conta para o limite horizontal")
    end

    -- Término do plano com folga.
    do
        local plano = planoLinear(10, 1, 30)
        assert(not PlanoMovimento.Terminou(plano, 11.1, 0.15), "Dentro da folga ainda não terminou")
        assert(PlanoMovimento.Terminou(plano, 11.2, 0.15), "Após a folga o plano terminou")
    end

    -- Curvas: exponencial do avanço e desaceleração do recuo, sempre limitadas a [0, 1].
    do
        assert(PlanoMovimento.FracaoExponencial(0) == 0)
        assert(perto(PlanoMovimento.FracaoExponencial(1), 1))
        assert(PlanoMovimento.FracaoExponencial(-1) == 0, "Progresso negativo é limitado")
        assert(PlanoMovimento.FracaoExponencial(2) == 1, "Progresso acima de 1 é limitado")
        assert(PlanoMovimento.FracaoExponencial(0.5) < 0.5, "Avanço começa devagar")
        assert(PlanoMovimento.FracaoDesaceleracao(0) == 0)
        assert(perto(PlanoMovimento.FracaoDesaceleracao(0.5), 0.75), "Recuo desacelera até parar")
        assert(PlanoMovimento.FracaoDesaceleracao(-2) == 0 and PlanoMovimento.FracaoDesaceleracao(3) == 1)
    end

    -- Caminho e distância de curva: limites, multiplicador e dados inválidos.
    do
        local caminho = { Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(10, 0, 10) }
        assert(PlanoMovimento.PontoNoCaminho(caminho, 5) == Vector3.new(5, 0, 0))
        assert(PlanoMovimento.PontoNoCaminho(caminho, 15) == Vector3.new(10, 0, 5))
        assert(PlanoMovimento.PontoNoCaminho(caminho, 100) == Vector3.new(10, 0, 10), "Além do fim usa o último ponto")
        assert(PlanoMovimento.PontoNoCaminho(caminho, -3) == Vector3.zero, "Distância negativa fica na origem")

        local curva = { { Posicao = { 0, 0, 0 } }, { Posicao = { 0, 0, 1 } }, { Posicao = { 0, 0, 2 } } }
        assert(PlanoMovimento.DistanciaCurva(curva, 0, 2) == 0)
        assert(perto(PlanoMovimento.DistanciaCurva(curva, 1 / 30, 2), 2), "Multiplicador aplicado")
        assert(PlanoMovimento.DistanciaCurva({}, 1, 1) == 0, "Curva vazia não produz distância")
        local negativa = { { Posicao = { 0, 0, -4 } }, { Posicao = { 0, 0, -4 } } }
        assert(PlanoMovimento.DistanciaCurva(negativa, 0, 1) == 0, "Distância nunca é negativa")
    end

    -- Integração do perfil de velocidade (120 Hz): velocidade constante de 2 studs/s em 1 s.
    do
        assert(perto(PlanoMovimento.IntegrarVelocidade(function() return 2 end, 1), 2, 1e-6))
        assert(PlanoMovimento.IntegrarVelocidade(function() return 2 end, 0) == 0)
    end
end

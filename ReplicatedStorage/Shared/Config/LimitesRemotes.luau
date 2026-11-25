--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

-- Intervalo mínimo (segundos) entre pedidos aceitos de um mesmo jogador, por Remote/ação.
-- Pedidos dentro do intervalo são descartados em silêncio pelo servidor.
export type Configuracao = {
    RequestUpgrade: number,
    RequestTreasureInteraction: number,
    SolicitarSalas: number,
    EstadoInventario: number,
    AjustarDash: number,
    Dodge: number,
    RequestAttack: number,
    DefinirCorrida: number,
    DefinirAtaqueMantido: number,
    DefinirEspaco: number,
    DefinirBloqueio: number,
    AjustarMiraAtaque: number,
    SalaPronta: number,
    Pronto: number,
    FalhaCarregamento: number,
}

local config: Configuracao = {
    RequestUpgrade = 0.5,
    RequestTreasureInteraction = 0.15,
    SolicitarSalas = 1,
    EstadoInventario = 0.2,
    AjustarDash = 0.1,
    Dodge = 0.1,
    -- Teto anti-spam; o ritmo real do combo continua validado pelas regras de combate.
    RequestAttack = 0.08,
    -- Estados liga/desliga: o pedido de desligar (false) nunca é descartado.
    DefinirCorrida = 0.05,
    DefinirAtaqueMantido = 0.05,
    DefinirEspaco = 0.05,
    DefinirBloqueio = 0.05,
    -- Cliente envia a cada ConfiguracaoDash.IntervaloDirecao (0.05).
    AjustarMiraAtaque = 0.03,
    SalaPronta = 0.5,
    Pronto = 0.5,
    FalhaCarregamento = 0.5,
}

return congelarProfundamente(config)

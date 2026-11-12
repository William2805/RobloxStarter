--!strict

local congelar = require(game:GetService("ReplicatedStorage").Shared.Utils.DeepFreeze)

return congelar({
    TaxaAprendizado = 0.3,
    Desconto = 0.95,
    IntervaloBase = 0.6,
    ExploracaoInicial = 0.35,
    ExploracaoMinima = 0.10,
    ReducaoExploracao = 0.01,
    JanelaObservacao = 4,
    TempoReacao = 0.2,
    HistoricoMinimo = 1,
    FracaoDefensiva = 0.4,
    FracaoOfensiva = 0.35,
    ParriesDefensivos = 2,
    DistanciaPerto = 8,
    DistanciaMedia = 16,
    VidaBaixa = 0.4,
    DuracaoEtapa = 0.6,
    DuracaoMaxima = 8,
    IntervaloDiagnostico = 0.5,
    LimiteHistorico = 20,
    Recompensas = {
        DanoCausado = 2,
        DanoRecebido = -2,
        Bloqueio = -0.04,
        Parry = -0.08,
        Erro = -0.02,
        Tempo = -0.01,
        Vitoria = 1,
        Derrota = -1,
    },
    Estrategias = {
        Aproximar = { "Aproximar" },
        Atacar = { "Combo" },
        Guardar = { "Bloqueio" },
        Reposicionar = { "Reposicionar" },
        Pressionar = { "Aproximar", "Combo" },
        ContraAtacar = { "Bloqueio", "Aproximar", "Combo" },
        -- Uma execução do executor já inclui dash e combo. Não repetir o segundo passo.
        Flanquear = { "DashCombo" },
        PosImagens = { "PosImagens" },
        SaltoImpacto = { "SaltoImpacto" },
        Agarrar = { "Agarrar" },
        AtacarReposicionar = { "Combo", "Reposicionar" },
    },
})

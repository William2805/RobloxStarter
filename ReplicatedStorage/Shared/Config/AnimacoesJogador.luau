--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)
local ConfiguracaoAtaques = require(script.Parent.ConfiguracaoAtaques)

return congelarProfundamente({
    TipoRig = Enum.HumanoidRigType.R6,
    MarcadorAcerto = "hit",
    TempoReinicioCombo = ConfiguracaoAtaques.TempoReinicioCombo,
    JanelaAntecipacao = 0.15,
    VelocidadeReferencia = 16,
    Ataques = {
        {
            Nome = "atq_1",
            Id = "rbxassetid://129609769452209",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.Recuperacao,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.20,
            TempoContinuacaoAnimacao = 0.45,
        },
        {
            Nome = "atq_2",
            Id = "rbxassetid://114219024807266",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.Recuperacao,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.20,
            TempoContinuacaoAnimacao = 0.45,
        },
        {
            Nome = "atq_3",
            Id = "rbxassetid://89583497133587",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.Recuperacao,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.20,
            TempoContinuacaoAnimacao = 0.45,
        },
        {
            Nome = "atq_4",
            Id = "rbxassetid://119128772795582",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.RecuperacaoFinal,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.25,
            TempoContinuacaoAnimacao = 0.65,
        },
    },
    Finalizadores = {
        Uppercut = {
            Id = "rbxassetid://117327894710269",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.RecuperacaoFinal,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.25,
            TempoContinuacaoAnimacao = 0.65,
        },
        Downslam = {
            Id = "rbxassetid://89306957607378",
            Duracao = 5 / 6,
            Recuperacao = ConfiguracaoAtaques.RecuperacaoFinal,
            TempoAcerto = ConfiguracaoAtaques.TempoPreparacao,
            TempoMarcador = 0.25,
            TempoContinuacaoAnimacao = 0.65,
        },
    },
    EstadosCombate = {
        Bloqueio = { Id = "rbxassetid://113992315859059", Duracao = 1 },
        ReacaoBloqueio = { Id = "rbxassetid://99348450428514", Duracao = 0.25 },
        Atordoado = { Id = "rbxassetid://116039168819732", Duracao = 0.5 },
    },
    Movimento = {
        corrida_livre = { Id = "rbxassetid://89162045291071", Duracao = 8 / 15 },
        corrida_espada = { Id = "rbxassetid://98383294546678", Duracao = 8 / 15 },
        corrida_bau = { Id = "rbxassetid://110834585409156", Duracao = 0.75 },
        repouso_bau = { Id = "rbxassetid://88593047994913", Duracao = 3 },
        caminhada_bau = { Id = "rbxassetid://131495365203306", Duracao = 32 / 24 },
        idle = { Id = "rbxassetid://99777902379145", Duracao = 3 },
        idle_espada = { Id = "rbxassetid://132902651115123", Duracao = 3 },
        walk_espada = { Id = "rbxassetid://89677471898507", Duracao = 1 },
        guarda_espada = { Id = "rbxassetid://75318389938809", Duracao = 3 },
        walk = { Id = "rbxassetid://135607939945491", Duracao = 1 },
    },
})

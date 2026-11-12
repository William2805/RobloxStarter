--!strict

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)
local RegrasDash = require(script.Parent.Parent.Combat.RegrasDash)

return congelar({
    StarterSword = {
        OndaCortes = {
            Nome = "Onda de Cortes",
            Tecla = "Z",
            Recarga = 12,
            Distancia = RegrasDash.ObterDistancia("Frente"),
            DuracaoAvanco = RegrasDash.ObterDuracaoImpulso("Frente"),
            PerfilDash = "Frente",
            Cortes = 5,
            Dano = 4,
            IntervaloCortes = 0.2,
            DuracaoStun = 1,
            RecuperacaoBloqueio = 1,
            RecuperacaoErro = 0.2,
        },
        CorteRapido = {
            Nome = "Corte Rápido",
            Tecla = "X",
            Recarga = 10,
            Distancia = RegrasDash.ObterDistancia("Frente"),
            DuracaoAvanco = 0.2,
            TempoCarga = 2,
            DanoMinimo = 5,
            DanoMaximo = 12,
            DuracaoStun = 1,
            Recuperacao = 0.15,
        },
        CorteVendaval = {
            Nome = "Corte de Vendaval",
            Tecla = "C",
            Recarga = 8,
            Dano = 7,
            Alcance = 60,
            Velocidade = 90,
            Tamanho = Vector3.new(8, 6, 2),
            Preparacao = 0.25,
            Recuperacao = 0.25,
            Impulso = 65,
            DuracaoRagdoll = 3,
        },
    },
    Animacoes = {
        AvancoOnda = "rbxassetid://85022455721004",
        SequenciaOnda = "rbxassetid://117947341775440",
        RecuperacaoOnda = "rbxassetid://82574556443343",
        PreparacaoRapida = "rbxassetid://95147438861407",
        DisparoRapido = "rbxassetid://104177671702005",
        CorteVendaval = "rbxassetid://130978695513857",
    },
})

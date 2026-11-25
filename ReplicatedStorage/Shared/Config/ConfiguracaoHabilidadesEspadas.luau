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
            -- Ritmo da animação SequenciaOnda (131 quadros, marcadores a cada 0,26 s).
            IntervaloCortes = 0.26,
            DuracaoStun = 1,
            RecuperacaoBloqueio = 1,
            RecuperacaoErro = 0.2,
            -- Ao capturar, o alvo é deslocado para esta distância à frente do atacante.
            DistanciaCaptura = 3.5,
            DuracaoPuxao = 0.08,
        },
        CorteRapido = {
            Nome = "Corte Rápido",
            Tecla = "X",
            Recarga = 10,
            Distancia = RegrasDash.ObterDistancia("Frente"),
            -- Avanço quase instantâneo: 0,1 s de deslocamento + 0,1 s de recuperação.
            DuracaoAvanco = 0.1,
            TempoCarga = 2,
            DanoMinimo = 5,
            DanoMaximo = 12,
            DuracaoStun = 1,
            Recuperacao = 0.1,
            TamanhoHitbox = Vector3.new(7, 6, 6),
            DeslocamentoHitbox = -2.5,
            -- Durante o avanço o atacante atravessa players, monstros e bonecos.
            GrupoColisaoAvanco = "AvancoAtravessaPersonagens",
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
            -- Knockback igual ao 4º M1 (Finalizador, Variante "Normal").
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

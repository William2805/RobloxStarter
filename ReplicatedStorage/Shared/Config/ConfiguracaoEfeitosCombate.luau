--!strict

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)

return congelar({
    Pasta = "EfeitosCombateKit",
    DistanciaMaxima = 150,
    ValidadeEvento = 1,
    IntervaloCorrida = 0.1,
    ExibirEfeitosCorrida = false,
    DuracaoMaximaSom = 8,
    DuracaoMaximaParticulas = 10,
    Volume = 0.55,
    DeslocamentoCorrida = Vector3.new(0, -2.4, 0),
    AfastamentoCorrida = 0.65,
    Corte = "Corte",
    Bloqueio = "Bloqueio",
    Dash = "Dash",
    Corrida = "Corrida",
    Sons = {
        Golpe = "Golpe",
        Acerto = "Acerto",
        AcertoForte = "AcertoForte",
        Bloqueio = "Bloqueio",
        Dash = "Dash",
    },
})

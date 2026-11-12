--!strict

local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)

return function()
    assert(Configuracao.TempoAcerto == 0.4 and Configuracao.JanelaAcertoFrontal == 0.12)
    assert(Configuracao.RecuperacaoErroFrontal == 0.5)
    assert(Regras.ObterVelocidade("Frente", 0.51) == 0, "A janela do golpe nao prolonga o impulso")
    assert(
        Regras.ValidarDeslocamento("Frente", 0.4, 0.1, 0, 0),
        "Parede nao deve exigir completar o percurso"
    )
    assert(
        Regras.ValidarDeslocamento("Frente", 0.4, 0.1, 20, 0),
        "Parar apos mover tambem e valido"
    )
    assert(
        not Regras.ValidarDeslocamento("Frente", 0.1, 0.01, 0, 100),
        "Velocidade impossivel deve ser rejeitada"
    )
end

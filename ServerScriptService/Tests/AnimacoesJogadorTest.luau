--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Configuracao = require(ReplicatedStorage.Shared.Config.AnimacoesJogador)
local Armas = require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions)
local Regras = require(ReplicatedStorage.Shared.Combat.CombatRules)

return function()
    assert(Configuracao.TipoRig == Enum.HumanoidRigType.R6)
    assert(#Configuracao.Ataques == 4 and Configuracao.MarcadorAcerto == "hit")
    for _, arma in Armas.ObterTodos() do
        local combo = assert(arma.Combo)
        for indice, animacao in Configuracao.Ataques do
            local golpe = assert(combo.Hits[indice])
            assert(
                golpe.Duration == animacao.Recuperacao,
                "Servidor e cliente devem liberar a continuacao juntos"
            )
            assert(
                golpe.HitTime == animacao.TempoAcerto,
                "A janela de dano deve iniciar junto ao preparo do servidor"
            )
            assert(golpe.HitTime > 0 and golpe.HitTime < golpe.Duration)
            assert(animacao.Id:match("^rbxassetid://%d+$"))
            assert((golpe.Knockback > 0) == (indice == 4), "Somente o quarto golpe empurra")
        end
        assert(combo.Hits[4].Damage >= combo.Hits[3].Damage, "O finalizador não pode ser mais fraco que o terceiro golpe")
        assert(combo.Hits[4].Duration > combo.Hits[3].Duration)
    end
    assert(
        Regras.obterProximaEtapaCombo(3, 2, 1, 4) == 4,
        "O combo precisa alcançar o finalizador"
    )
    assert(Regras.obterProximaEtapaCombo(4, 2, 1, 4) == 1, "O quarto golpe deve fechar o ciclo")
    assert(Regras.obterProximaEtapaCombo(3, 1, 2, 4) == 1, "Combo expirado deve recomeçar")
end

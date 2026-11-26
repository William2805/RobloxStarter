--!strict

return table.freeze({
    DuracaoStun = 1,
    DuracaoRagdoll = 3,
    DuracaoRagdollJogador = 2.5,
    -- Ao voltar do ragdoll (jogador) ou do stun de golpe forte (monstro), M1 comuns (não
    -- finalizadores) não reaplicam stun por este tempo.
    ImunidadeStunBasico = 0.5,
    -- O finalizador normal usa o mesmo perfil horizontal do dash lateral.
    ElevacaoNormal = 0,
    AlturaUppercut = 12,
    DuracaoImpulso = 0.1,
    ImpulsoDownslam = -110,
    LimiteHorizontalVertical = 8,
    AberturaBloqueio = 175,
    MultiplicadorBloqueio = 0.5,
})

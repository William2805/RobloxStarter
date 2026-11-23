--!strict

return table.freeze({
    IdEntradaElementalFixa = "Encounter_01",
    DuracaoInteracao = 2,
    -- Eventos do prompt podem chegar comprimidos pela rede (jitter alto com ping alto).
    -- Só tolera a ordem/atraso dos eventos: a entrada continua exigindo os 2 s no relógio do servidor.
    AntecipacaoConclusaoInteracao = 0.75,
    -- Deve ser > AntecipacaoConclusaoInteracao para a conclusão pendente não expirar antes dos 2 s.
    JanelaConclusaoInteracao = 1.25,
    AlcanceInteracao = 10,
    PrazoRecompensa = 30,
    DistanciaCaverna = 1024,
    MargemArenas = 128,
    DuracaoTransicao = 0.25,
    LimiteCarregamento = 20,
    VelocidadeExpulsao = 80,
    ElevacaoExpulsao = 25,
    DuracaoRagdollExpulsao = 3,
    MalhaNevoa = "rbxassetid://6566064408", -- MeshPart do asset 6566066361 inspecionado.
    TamanhoPorta = Vector3.new(14, 14, 2),
    PeriodoNevoa = 8,
})

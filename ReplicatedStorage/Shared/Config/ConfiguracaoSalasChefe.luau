--!strict

return table.freeze({
    IdEntradaElementalFixa = "Encounter_01",
    DuracaoInteracao = 2,
    -- Eventos do prompt podem chegar comprimidos pela rede. Nunca reduz os 2 s no servidor.
    AntecipacaoConclusaoInteracao = 0.25,
    JanelaConclusaoInteracao = 0.5,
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

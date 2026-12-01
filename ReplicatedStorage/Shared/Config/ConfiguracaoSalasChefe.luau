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
    -- Fallback quando a abertura não pode ser medida (Z = espessura da barreira).
    TamanhoPorta = Vector3.new(14, 14, 2),
    -- A névoa e a barreira acompanham a abertura medida da porta (largura x altura), com folga,
    -- limitada a estes extremos; a base fica sempre no piso.
    AberturaPorta = {
        Minimo = Vector2.new(14, 14),
        Maximo = Vector2.new(32, 28),
        Folga = 1.5,
        AlcanceMedicao = 24,
    },
    PeriodoNevoa = 8,
    -- Fumaça da porta: flipbook 8x8 renderizado no Blender (assets/blender/fumaca_porta).
    -- `Imagem` é o ID da imagem por trás do Decal publicado (Decal 71173936886571).
    Fumaca = {
        Decal = 71173936886571,
        Imagem = "rbxassetid://89971029017509",
        Cor = Color3.fromRGB(205, 210, 218),
        Taxa = 18, -- partículas/s por camada
        Vida = NumberRange.new(2.6, 3.4),
        Tamanho = NumberRange.new(5, 9),
        Transparencia = 0.3, -- base; o emissor esmaece na entrada e na saída
        Velocidade = NumberRange.new(0.4, 1.1), -- legado; a queda usa a altura da abertura / Vida
        Rotacao = NumberRange.new(-25, 25),
        Camadas = 3, -- camadas POR FACE da tela (frente e verso)
        -- Cachoeira: as partículas nascem numa faixa no topo e escorrem para baixo.
        Queda = {
            FaixaTopo = 2, -- altura (studs) da faixa de nascimento no topo da abertura
            Gravidade = 2.0, -- aceleração extra para baixo (studs/s²)
            AfastamentoFace = 0.4, -- distância da primeira camada até a face da tela
            PassoCamada = 0.5, -- distância entre camadas na mesma face
        },
    },
    -- Tela da porta: fundo sólido branco atrás da fumaça.
    CorTela = Color3.fromRGB(245, 246, 248),
})

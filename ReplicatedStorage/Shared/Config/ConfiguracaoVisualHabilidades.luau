--!strict

return table.freeze({
    Card = "rbxassetid://85241178073046",
    -- Coordenadas da textura processada pelo Roblox (1023 x 350), nao do PNG original.
    RecorteOrigem = Vector2.new(12, 80),
    RecorteTamanho = Vector2.new(999, 187),
    -- Borrão de movimento (somente cliente) nos golpes rápidos das habilidades da Espada Inicial.
    BorraoMovimento = table.freeze({
        Duracao = 0.16, -- tempo de vida de cada rastro
        Intervalo = 0.025, -- frequência de criação de rastros enquanto o golpe está rápido
        Fantasmas = 4, -- máximo simultâneo por personagem
        Cor = Color3.fromRGB(235, 242, 255),
        TransparenciaInicial = 0.45,
        Irregularidade = 0.18, -- deslocamento aleatório (studs) do contorno, para o aspecto "rabiscado"
        -- Janelas (s desde o início da animação) em que o borrão aparece.
        Janelas = table.freeze({
            SequenciaOnda = table.freeze({ { 0.14, 0.26 }, { 0.40, 0.52 }, { 0.66, 0.78 }, { 0.92, 1.04 }, { 1.18, 1.30 } }),
            DisparoRapido = table.freeze({ { 0.03, 0.12 } }),
            CorteVendaval = table.freeze({ { 0.18, 0.27 } }),
        }),
    }),
})

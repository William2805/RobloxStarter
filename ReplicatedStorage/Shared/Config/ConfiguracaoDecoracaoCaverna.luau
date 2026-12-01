--!strict

-- Decoração da caverna: kit autoral do Blender (assets/blender/decoracao_caverna),
-- publicado como Model. Fonte única para o construtor de decoração e para o ambiente.
local congelar = require(script.Parent.Parent.Utils.DeepFreeze)

return congelar({
    Versao = 1,
    KitModelo = 82825213036273,
    -- Nomes das MeshParts dentro do Model publicado.
    Pecas = {
        CristalGrande = { "CristalGrande_Turquesa", "CristalGrande_Ambar", "CristalGrande_Violeta" },
        CristalPequeno = {
            "CristalPequeno_Turquesa",
            "CristalPequeno_Ambar",
            "CristalPequeno_Violeta",
        },
        CristalTeto = { "CristalTeto_Turquesa", "CristalTeto_Ambar", "CristalTeto_Violeta" },
        Rocha = { "Rocha_A", "Rocha_B", "Rocha_C" },
        RochaParede = { "Rocha_Parede" },
        Estalactite = { "Estalactite_A", "Estalactite_B" },
        Estalagmite = { "Estalagmite_A", "Estalagmite_B" },
        Musgo = { "Musgo_Tapete_A", "Musgo_Tapete_B" },
        MusgoPendente = { "Musgo_Pendente" },
    },
    -- Cristais: superfície Glass levemente translúcida + PointLight da mesma cor.
    -- Pequenos não têm luz própria (custo); a luz dos grandes cobre o entorno.
    Cristais = {
        Material = Enum.Material.Glass,
        Transparencia = 0.12,
        Cores = {
            Turquesa = Color3.fromRGB(40, 220, 205),
            Ambar = Color3.fromRGB(255, 150, 45),
            Violeta = Color3.fromRGB(165, 85, 255),
        },
        Luz = { Grande = { Brilho = 1.6, Alcance = 18 }, Teto = { Brilho = 1.1, Alcance = 14 } },
        MaximoLuzes = 60, -- teto global de PointLights de cristal na caverna
        EscalaMaximaGrande = 1.6, -- CristalGrande nunca passa de ~14 studs de altura
    },
    Rochas = { Material = Enum.Material.Slate, Cor = Color3.fromRGB(58, 62, 66) },
    Musgo = { Material = Enum.Material.LeafyGrass, Cor = Color3.fromRGB(58, 92, 40) },
    -- Poeira: partículas muito leves em suspensão, só dentro da caverna.
    Poeira = {
        Taxa = 4,
        Vida = NumberRange.new(6, 10),
        Tamanho = 0.2,
        Transparencia = 0.7,
        Velocidade = NumberRange.new(0.15, 0.4),
        Cor = Color3.fromRGB(215, 205, 185),
        LightEmission = 0.3,
        DistanciaEntreEmissores = 40,
    },
})

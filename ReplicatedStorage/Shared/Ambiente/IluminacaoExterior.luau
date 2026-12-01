--!strict

local iluminacao = game:GetService("Lighting")

local configuracao = require(script.Parent.Parent.Config.ConfiguracaoAmbiente)

local IluminacaoExterior = {}
local referencias: any = nil
local noiteAnterior: boolean? = nil

local function garantirEfeito(classe: string, nome: string): any
    local existente = iluminacao:FindFirstChildOfClass(classe)
    if existente then
        return existente
    end
    local efeito = Instance.new(classe)
    efeito.Name, efeito.Parent = nome, iluminacao
    return efeito
end

local function preparar(): any
    if referencias then
        return referencias
    end
    referencias = {
        ceu = garantirEfeito("Sky", "CeuExterior"),
        atmosfera = garantirEfeito("Atmosphere", "AtmosferaExterior"),
        raios = garantirEfeito("SunRaysEffect", "RaiosExterior"),
        brilho = garantirEfeito("BloomEffect", "BrilhoExterior"),
        cores = garantirEfeito("ColorCorrectionEffect", "CoresExterior"),
    }
    iluminacao.GlobalShadows = true
    iluminacao.ShadowSoftness = 0.35
    iluminacao.GeographicLatitude = 25
    referencias.brilho.Intensity = 0.16
    referencias.brilho.Size = 24
    referencias.brilho.Threshold = 1.5
    referencias.ceu.SunAngularSize = 11
    referencias.ceu.MoonAngularSize = 9
    referencias.ceu.CelestialBodiesShown = true
    return referencias
end

-- Valores interpolados: hora, brilho, exposicao, ambiente, exterior, atmosfera, neblina, cor, tonalidade, raios.
local perfis: { { any } } = {
    {
        0,
        2,
        0.3,
        Color3.fromRGB(90, 103, 135),
        Color3.fromRGB(125, 143, 175),
        0.12,
        0.1,
        Color3.fromRGB(150, 172, 213),
        Color3.fromRGB(242, 246, 255),
        0,
    },
    {
        5,
        2,
        0.3,
        Color3.fromRGB(90, 103, 135),
        Color3.fromRGB(125, 143, 175),
        0.12,
        0.1,
        Color3.fromRGB(150, 172, 213),
        Color3.fromRGB(242, 246, 255),
        0,
    },
    {
        6,
        1.3,
        -0.15,
        Color3.fromRGB(52, 41, 58),
        Color3.fromRGB(120, 102, 112),
        0.29,
        1.6,
        Color3.fromRGB(239, 173, 142),
        Color3.fromRGB(255, 214, 191),
        0.015,
    },
    {
        8,
        2.5,
        0.05,
        Color3.fromRGB(48, 54, 66),
        Color3.fromRGB(116, 131, 145),
        0.21,
        0.65,
        Color3.fromRGB(208, 228, 247),
        Color3.fromRGB(255, 250, 239),
        0.035,
    },
    {
        16,
        2.5,
        0.05,
        Color3.fromRGB(48, 54, 66),
        Color3.fromRGB(116, 131, 145),
        0.21,
        0.65,
        Color3.fromRGB(208, 228, 247),
        Color3.fromRGB(255, 250, 239),
        0.035,
    },
    {
        17.6,
        1.9,
        0.05,
        Color3.fromRGB(80, 61, 69),
        Color3.fromRGB(157, 121, 107),
        0.29,
        1.7,
        Color3.fromRGB(255, 168, 113),
        Color3.fromRGB(255, 203, 163),
        0.035,
    },
    {
        18.6,
        1.6,
        0.1,
        Color3.fromRGB(70, 75, 110),
        Color3.fromRGB(110, 100, 140),
        0.2,
        0.6,
        Color3.fromRGB(159, 123, 182),
        Color3.fromRGB(217, 190, 240),
        0,
    },
    {
        20,
        2,
        0.3,
        Color3.fromRGB(90, 103, 135),
        Color3.fromRGB(125, 143, 175),
        0.12,
        0.1,
        Color3.fromRGB(150, 172, 213),
        Color3.fromRGB(242, 246, 255),
        0,
    },
    {
        24,
        2,
        0.3,
        Color3.fromRGB(90, 103, 135),
        Color3.fromRGB(125, 143, 175),
        0.12,
        0.1,
        Color3.fromRGB(150, 172, 213),
        Color3.fromRGB(242, 246, 255),
        0,
    },
}

function IluminacaoExterior.CalcularHora(instante: number, inicio: number, duracao: number): number
    return (configuracao.HoraInicial + (instante - inicio) * 24 / math.max(duracao, 1)) % 24
end

function IluminacaoExterior.ObterIntensidadeNoturna(hora: number): number
    hora %= 24
    local intensidade = if hora >= 18
        then math.clamp((hora - 18) / 2, 0, 1)
        elseif hora < 7 then math.clamp((7 - hora) / 2, 0, 1)
        else 0
    return intensidade * intensidade * (3 - 2 * intensidade)
end

-- Efeitos de pos-processamento usados pelo exterior (tambem alterados pelas zonas internas).
function IluminacaoExterior.ObterEfeitos(): any
    return preparar()
end

-- Tambem permite visualizar horarios no modo Edit sem iniciar uma sessao de jogo.
function IluminacaoExterior.AplicarHora(hora: number)
    local efeitos = preparar()
    -- Bloom exterior reaplicado: as zonas internas o alteram e o ciclo e quem o restaura.
    efeitos.brilho.Intensity, efeitos.brilho.Size, efeitos.brilho.Threshold = 0.16, 24, 1.5
    hora %= 24
    local anterior, seguinte = perfis[1], perfis[2]
    for indice = 2, #perfis do
        if hora <= perfis[indice][1] then
            anterior, seguinte = perfis[indice - 1], perfis[indice]
            break
        end
    end
    local proporcao = (hora - anterior[1]) / (seguinte[1] - anterior[1])
    proporcao = proporcao * proporcao * (3 - 2 * proporcao)
    local valores: any = {}
    for indice = 2, 10 do
        local primeiro: any, segundo: any = anterior[indice], seguinte[indice]
        valores[indice] = if typeof(primeiro) == "Color3"
            then primeiro:Lerp(segundo, proporcao)
            else primeiro + (segundo - primeiro) * proporcao
    end
    iluminacao.ClockTime = hora
    iluminacao.Brightness = valores[2]
    iluminacao.ExposureCompensation = valores[3] + configuracao.ExposicaoAdicional
    local minimo = configuracao.AmbienteMinimo
    iluminacao.Ambient = Color3.new(
        math.max(valores[4].R, minimo.R),
        math.max(valores[4].G, minimo.G),
        math.max(valores[4].B, minimo.B)
    )
    iluminacao.OutdoorAmbient = valores[5]
    iluminacao.EnvironmentDiffuseScale = configuracao.DifusaoAmbiente
    iluminacao.EnvironmentSpecularScale = 0.5
    efeitos.atmosfera.Density, efeitos.atmosfera.Haze = valores[6], valores[7]
    efeitos.atmosfera.Color = valores[8]
    efeitos.atmosfera.Decay = valores[8]:Lerp(Color3.fromRGB(65, 78, 115), 0.35)
    efeitos.atmosfera.Offset, efeitos.atmosfera.Glare = 0.12, valores[10] * 3
    efeitos.cores.TintColor = valores[9]
    local intensidadeNoite = IluminacaoExterior.ObterIntensidadeNoturna(hora)
    efeitos.cores.Enabled = true
    efeitos.cores.Contrast = 0.04 - 0.105 * intensidadeNoite
    efeitos.cores.Brightness = 0.025 * intensidadeNoite
    efeitos.cores.Saturation = 0.08 - 0.04 * intensidadeNoite
    efeitos.raios.Intensity = valores[10]
    efeitos.raios.Enabled = valores[10] > 0.001
    local noite = hora >= 18.6 or hora < 5.8
    if noite ~= noiteAnterior then
        for propriedade, imagem in
            (if noite then configuracao.CeuNoturno else configuracao.CeuDiurno)
        do
            efeitos.ceu[propriedade] = imagem
        end
        if noite then
            for propriedade, valor in configuracao.PropriedadesCeuNoturno do
                efeitos.ceu[propriedade] = valor
            end
        else
            efeitos.ceu.CelestialBodiesShown = true
        end
        noiteAnterior = noite
    end
    efeitos.ceu.StarCount = if noite then 5000 else 0
end

return IluminacaoExterior

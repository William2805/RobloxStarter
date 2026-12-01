--!strict

-- Perfis de iluminacao para ambientes fechados (Caverna e Sala de Chefe).
-- Dentro deles o sol/lua e o ceu NAO iluminam: Brightness do sol = 0, Ambient quase preto e
-- reflexos do ceu desligados. So fontes locais (cristais, lanternas, runas) acendem o ambiente.
-- Fonte unica dos valores; ControladorZonaIluminacao decide qual peso cada perfil recebe.

local iluminacao = game:GetService("Lighting")

local PerfisIluminacaoInterna = {}

export type Perfil = {
    Brightness: number,
    ExposureCompensation: number,
    Ambient: Color3,
    OutdoorAmbient: Color3,
    EnvironmentDiffuseScale: number,
    EnvironmentSpecularScale: number,
    AtmosferaDensidade: number,
    AtmosferaHaze: number,
    AtmosferaCor: Color3,
    AtmosferaDecay: Color3,
    AtmosferaGlare: number,
    AtmosferaOffset: number,
    CoresTint: Color3,
    CoresContraste: number,
    CoresBrilho: number,
    CoresSaturacao: number,
    BloomIntensidade: number,
    BloomTamanho: number,
    BloomLimiar: number,
    RaiosIntensidade: number,
}

PerfisIluminacaoInterna.Perfis = {
    Caverna = {
        Brightness = 0,
        ExposureCompensation = 0.4,
        Ambient = Color3.fromRGB(9, 9, 12),
        OutdoorAmbient = Color3.fromRGB(9, 9, 12),
        EnvironmentDiffuseScale = 0,
        EnvironmentSpecularScale = 0.08,
        -- Densidade 0: o Atmosphere espalha a cor do Sky (azul) mesmo com Color escuro, o que
        -- "acende" a caverna; medido em Play (haze azul em toda a cena com densidade 0.5).
        AtmosferaDensidade = 0,
        AtmosferaHaze = 0,
        AtmosferaCor = Color3.fromRGB(8, 9, 12),
        AtmosferaDecay = Color3.fromRGB(4, 5, 8),
        AtmosferaGlare = 0,
        AtmosferaOffset = 0,
        CoresTint = Color3.fromRGB(236, 238, 248),
        CoresContraste = 0.14,
        CoresBrilho = 0,
        CoresSaturacao = 0.06,
        BloomIntensidade = 0.42,
        BloomTamanho = 30,
        BloomLimiar = 1,
        RaiosIntensidade = 0,
    } :: Perfil,
    Sala = {
        Brightness = 0,
        ExposureCompensation = 0.45,
        Ambient = Color3.fromRGB(12, 11, 14),
        OutdoorAmbient = Color3.fromRGB(12, 11, 14),
        EnvironmentDiffuseScale = 0,
        EnvironmentSpecularScale = 0.1,
        AtmosferaDensidade = 0,
        AtmosferaHaze = 0,
        AtmosferaCor = Color3.fromRGB(14, 12, 18),
        AtmosferaDecay = Color3.fromRGB(7, 6, 10),
        AtmosferaGlare = 0,
        AtmosferaOffset = 0,
        CoresTint = Color3.fromRGB(240, 236, 246),
        CoresContraste = 0.12,
        CoresBrilho = 0,
        CoresSaturacao = 0.08,
        BloomIntensidade = 0.4,
        BloomTamanho = 28,
        BloomLimiar = 1,
        RaiosIntensidade = 0,
    } :: Perfil,
}

local function mistura(a: any, b: any, t: number): any
    if typeof(a) == "Color3" then
        return a:Lerp(b, t)
    end
    return a + (b - a) * t
end

-- Valor ponderado dos perfis internos (pesos nao precisam somar 1; sao normalizados).
local function compor(pesos: { [string]: number }, chave: string): any
    local soma, resultado = 0, nil
    for nome, peso in pesos do
        if peso > 0 then
            local valor = (PerfisIluminacaoInterna.Perfis :: any)[nome][chave]
            soma += peso
            resultado = if resultado == nil then valor else mistura(resultado, valor, peso / soma)
        end
    end
    return resultado
end

-- Aplica sobre o Lighting a mistura Exterior -> interior. `total` (0..1) e a soma dos pesos
-- internos; os valores exteriores sao os que estao no Lighting no momento da chamada
-- (o ciclo dia/noite os grava imediatamente antes). `efeitos` vem de IluminacaoExterior.ObterEfeitos.
function PerfisIluminacaoInterna.Aplicar(pesos: { [string]: number }, total: number, efeitos: any)
    if total <= 0 then
        return
    end
    local function alvo(chave: string): any
        return compor(pesos, chave)
    end
    iluminacao.Brightness = mistura(iluminacao.Brightness, alvo("Brightness"), total)
    iluminacao.ExposureCompensation =
        mistura(iluminacao.ExposureCompensation, alvo("ExposureCompensation"), total)
    iluminacao.Ambient = mistura(iluminacao.Ambient, alvo("Ambient"), total)
    iluminacao.OutdoorAmbient =
        mistura(iluminacao.OutdoorAmbient, alvo("OutdoorAmbient"), total)
    iluminacao.EnvironmentDiffuseScale =
        mistura(iluminacao.EnvironmentDiffuseScale, alvo("EnvironmentDiffuseScale"), total)
    iluminacao.EnvironmentSpecularScale =
        mistura(iluminacao.EnvironmentSpecularScale, alvo("EnvironmentSpecularScale"), total)
    local atmosfera, cores, brilho, raios = efeitos.atmosfera, efeitos.cores, efeitos.brilho, efeitos.raios
    atmosfera.Density = mistura(atmosfera.Density, alvo("AtmosferaDensidade"), total)
    atmosfera.Haze = mistura(atmosfera.Haze, alvo("AtmosferaHaze"), total)
    atmosfera.Color = mistura(atmosfera.Color, alvo("AtmosferaCor"), total)
    atmosfera.Decay = mistura(atmosfera.Decay, alvo("AtmosferaDecay"), total)
    atmosfera.Glare = mistura(atmosfera.Glare, alvo("AtmosferaGlare"), total)
    atmosfera.Offset = mistura(atmosfera.Offset, alvo("AtmosferaOffset"), total)
    cores.TintColor = mistura(cores.TintColor, alvo("CoresTint"), total)
    cores.Contrast = mistura(cores.Contrast, alvo("CoresContraste"), total)
    cores.Brightness = mistura(cores.Brightness, alvo("CoresBrilho"), total)
    cores.Saturation = mistura(cores.Saturation, alvo("CoresSaturacao"), total)
    brilho.Intensity = mistura(brilho.Intensity, alvo("BloomIntensidade"), total)
    brilho.Size = mistura(brilho.Size, alvo("BloomTamanho"), total)
    brilho.Threshold = mistura(brilho.Threshold, alvo("BloomLimiar"), total)
    raios.Intensity = mistura(raios.Intensity, alvo("RaiosIntensidade"), total)
    raios.Enabled = raios.Intensity > 0.001
end

return PerfisIluminacaoInterna

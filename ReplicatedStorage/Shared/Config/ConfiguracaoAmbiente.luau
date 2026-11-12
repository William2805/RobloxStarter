--!strict

return table.freeze({
    DuracaoCicloSegundos = 1200,
    HoraInicial = 10,
    AmbienteMinimo = Color3.fromRGB(78, 83, 98),
    DifusaoAmbiente = 0.65,
    ExposicaoAdicional = 0.08,
    PropriedadesCeuNoturno = {
        CelestialBodiesShown = false,
        StarCount = 5000,
        SunTextureId = "rbxassetid://6196665106",
        MoonTextureId = "rbxassetid://6444320592",
        SkyboxOrientation = Vector3.zero,
    },
    CeuDiurno = {
        SkyboxBk = "rbxassetid://18351376859",
        SkyboxDn = "rbxassetid://18351374919",
        SkyboxFt = "rbxassetid://18351376800",
        SkyboxLf = "rbxassetid://18351376469",
        SkyboxRt = "rbxassetid://18351376457",
        SkyboxUp = "rbxassetid://18351377189",
    },
    -- Asset escolhido: 116402178504134. Somente as seis imagens, sem scripts externos.
    CeuNoturno = {
        SkyboxBk = "rbxassetid://81858382098344",
        SkyboxDn = "rbxassetid://138472117789684",
        SkyboxFt = "rbxassetid://95687237979398",
        SkyboxLf = "rbxassetid://84924000207295",
        SkyboxRt = "rbxassetid://99961685452126",
        SkyboxUp = "rbxassetid://104038404823203",
    },
})

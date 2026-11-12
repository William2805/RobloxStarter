--!strict

-- Camada artística contida: evita peles de rocha empilhadas, incisões flutuantes e pisos coplanares sobrepostos.
local CollectionService = game:GetService("CollectionService")

local Detailing = {}
local ROCK = Color3.fromRGB(77, 72, 66)
local STONE = Color3.fromRGB(99, 91, 80)
local FLOOR = Color3.fromRGB(85, 77, 67)
local WOOD = Color3.fromRGB(80, 57, 38)
local IRON = Color3.fromRGB(39, 36, 33)
local WARM = Color3.fromRGB(255, 195, 125)
local CRYSTAL = Color3.fromRGB(103, 139, 153)

-- Substitui somente as camadas decorativas da caverna por uma composição minimalista, preservando colisão e marcadores funcionais.
function Detailing.Aplicar(cave: Model)
    local origin = cave:GetPivot()
    -- Remove apenas decorações geradas anteriormente; a estrutura física e os marcadores de gameplay permanecem intactos.
    for _, name in { "ArcaneRuins", "WeatheringDetails", "MinimalDetails" } do
        local old = cave:FindFirstChild(name)
        if old then
            old:Destroy()
        end
    end
    for _, child in cave:GetDescendants() do
        if child:IsA("SurfaceGui") and child.Name:match("^StoneIncisions_") then
            child:Destroy()
        end
    end
    local details = Instance.new("Folder")
    details.Name, details.Parent = "MinimalDetails", cave

    -- Cria uma peça decorativa local à caverna com aparência, forma e colisão explicitamente controladas.
    local function criarParte(
        name: string,
        size: Vector3,
        cf: CFrame,
        color: Color3,
        material: Enum.Material?,
        solid: boolean?,
        wedge: boolean?
    ): BasePart
        local p = if wedge then Instance.new("WedgePart") else Instance.new("Part")
        p.Name, p.Size, p.CFrame = name, size, origin * cf
        p.Color, p.Material = color, material or Enum.Material.Rock
        p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, solid == true, solid == true, false
        p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
        p.Parent = details
        return p
    end
    for _, p in cave:GetDescendants() do
        if p:IsA("BasePart") and p.Transparency == 0 then
            p.Color = if p.Name:find("Floor")
                    or p.Name == "EntranceRamp"
                    or p.Name == "EntranceThreshold"
                then FLOOR
                else ROCK
            p.Material = if p.Name:find("Floor")
                    or p.Name == "EntranceRamp"
                    or p.Name == "EntranceThreshold"
                then Enum.Material.Slate
                else Enum.Material.Rock
        end
    end

    -- Três grandes massas definem o exterior; suas emendas ficam enterradas para evitar superfícies coplanares piscando.
    for _, side in { -1, 1 } do
        criarParte(
            "RockCheek",
            Vector3.new(20, 32, 57),
            CFrame.new(side * 24, 5, -9),
            ROCK,
            nil,
            true
        )
        criarParte(
            "OuterRockSlope",
            Vector3.new(57, 24, 14),
            CFrame.new(side * 41, 0, -9) * CFrame.Angles(0, -side * math.pi / 2, 0),
            ROCK,
            nil,
            false,
            true
        )
    end
    local rampCeiling = cave:FindFirstChild("RampCeiling")
    if rampCeiling and rampCeiling:IsA("BasePart") then
        local localFrame = origin:ToObjectSpace(rampCeiling.CFrame)
        criarParte(
            "ContinuousRockRoof",
            Vector3.new(30, 4, rampCeiling.Size.Z + 1),
            localFrame * CFrame.new(0, 2.9, 0),
            ROCK,
            nil,
            true
        )
    end
    criarParte("EntryVault", Vector3.new(28, 7, 12), CFrame.new(0, 19, 18), ROCK, nil, true)
    -- O selo traseiro original já fecha a abertura no terreno.
    -- Os blocos do portal permanecem espaçados e usam um lintel simples, sem aduelas sobrepostas.
    for _, side in { -1, 1 } do
        criarParte(
            "PortalPillar",
            Vector3.new(3.8, 14, 4),
            CFrame.new(side * 13, 7, 23),
            STONE,
            Enum.Material.Slate
        )
        criarParte(
            "PortalFoot",
            Vector3.new(5, 1.2, 5),
            CFrame.new(side * 13, 0.6, 23),
            STONE,
            Enum.Material.Slate
        )
    end
    criarParte(
        "PortalLintel",
        Vector3.new(30, 3, 4),
        CFrame.new(0, 15.65, 23),
        STONE,
        Enum.Material.Slate
    )

    -- Um único motivo de losango dividido preserva a identidade arcana sem sobrecarregar a entrada.
    local function criarSelo(cf: CFrame, scale: number)
        local anchor = criarParte(
            "QuietRune",
            Vector3.new(0.12, 1.8, 0.12) * scale,
            cf,
            CRYSTAL,
            Enum.Material.Neon
        )
        for _, side in { -1, 1 } do
            local stroke = criarParte(
                "RuneStroke",
                Vector3.new(0.12, 1.2, 0.12) * scale,
                cf
                    * CFrame.new(side * 0.34 * scale, 0.35 * scale, 0)
                    * CFrame.Angles(0, 0, -side * 0.6),
                CRYSTAL,
                Enum.Material.Neon
            )
            stroke.Parent = anchor
        end
        anchor:SetAttribute("ReactionRadius", 20)
        anchor:SetAttribute("IdleBrightness", 0.25)
        anchor:SetAttribute("ActiveBrightness", 0.8)
        CollectionService:AddTag(anchor, "ReactiveCaveRune")
        local light = Instance.new("PointLight")
        light.Color, light.Brightness, light.Range, light.Shadows = CRYSTAL, 0.25, 12, false
        light.Parent = anchor
    end
    criarSelo(CFrame.new(0, 15.5, 25.12), 0.8)

    -- Dois suportes discretos e seis luminárias pequenas criam ritmo visual ao longo da galeria.
    for _, z in { -108, -214 } do
        for _, side in { -1, 1 } do
            criarParte(
                "TimberSupport",
                Vector3.new(1.2, 15.8, 1.4),
                CFrame.new(side * 14.8, -16.1, z),
                WOOD,
                Enum.Material.Wood
            )
        end
        criarParte(
            "TimberCrossbeam",
            Vector3.new(30.8, 1.2, 1.4),
            CFrame.new(0, -7.6, z),
            WOOD,
            Enum.Material.Wood
        )
    end

    -- Monta uma luminária de parede compacta com luz controlada, sem adicionar colisão ao corredor.
    local function criarLuminaria(cf: CFrame)
        criarParte("LampBracket", Vector3.new(0.5, 1.7, 0.8), cf, IRON, Enum.Material.Metal)
        local globe = criarParte(
            "LampGlow",
            Vector3.new(0.5, 0.9, 0.4),
            cf * CFrame.new(0, 0.15, 0.66),
            WARM,
            Enum.Material.Neon
        )
        local light = Instance.new("PointLight")
        light.Color, light.Brightness, light.Range, light.Shadows = WARM, 1.3, 26, false
        light.Parent = globe
    end
    for index, z in { -60, -98, -138, -178, -218, -252 } do
        local side = if index % 2 == 0 then 1 else -1
        criarLuminaria(CFrame.new(side * 15.6, -15.5, z) * CFrame.Angles(0, -side * math.pi / 2, 0))
    end
    local ramp = cave:FindFirstChild("EntranceRamp")
    if ramp and ramp:IsA("BasePart") then
        criarLuminaria(
            origin:ToObjectSpace(ramp.CFrame)
                * CFrame.new(-11.5, 8, 0)
                * CFrame.Angles(0, math.pi / 2, 0)
        )
    end
    -- Apenas dois pequenos grupos minerais são mantidos junto às bordas para não poluir nem bloquear o percurso.
    for index, position in { Vector3.new(21, 0, 25), Vector3.new(-13, -24, -187) } do
        for offset = 1, 2 do
            local height = if offset == 1 then 2.7 else 1.7
            criarParte(
                "Mineral",
                Vector3.new(1.1, height, 1.3),
                CFrame.new(position + Vector3.new((offset - 1) * 1.7, height / 2, 0.25 * offset))
                    * CFrame.Angles(0, index * 0.4, 0),
                CRYSTAL,
                Enum.Material.Slate,
                false,
                true
            )
        end
    end
    -- Um único relevo é posicionado com afastamento claro da parede para impedir sobreposição visual.
    criarParte(
        "OldSeal",
        Vector3.new(7, 7, 0.6),
        CFrame.new(0, -16, -265.5),
        STONE,
        Enum.Material.Slate
    )
    criarSelo(CFrame.new(0, -16, -265.08), 1.6)
    cave:SetAttribute("DetailPassVersion", 2)
end

return Detailing

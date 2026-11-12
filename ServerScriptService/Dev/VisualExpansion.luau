--!strict

local ServerStorage = game:GetService("ServerStorage")

local VisualExpansion = {}

local ROCK = Color3.fromRGB(43, 36, 56)
local ROCK_LIGHT = Color3.fromRGB(70, 58, 84)
local CARVING = Color3.fromRGB(127, 82, 174)
local BONE = Color3.fromRGB(203, 197, 169)
local IRON = Color3.fromRGB(32, 37, 46)
local FIRE = Color3.fromRGB(255, 139, 54)

-- Cria uma peça decorativa ancorada com material, cor e colisão fornecidos pelo chamador.
local function criarParte(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    material: Enum.Material?,
    collide: boolean?
): Part
    local value = Instance.new("Part")
    value.Name = name
    value.Size = size
    value.CFrame = cframe
    value.Color = color
    value.Material = material or Enum.Material.SmoothPlastic
    value.Anchored = true
    value.CanCollide = collide == true
    value.CanTouch = false
    value.CanQuery = collide == true
    value.TopSurface = Enum.SurfaceType.Smooth
    value.BottomSurface = Enum.SurfaceType.Smooth
    value.CastShadow = true
    value.Parent = parent
    return value
end

-- Cria um cilindro decorativo e aplica a rotação necessária para alinhar seu eixo ao cenário.
local function criarCilindro(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    collide: boolean?
): Part
    local value = criarParte(parent, name, size, cframe, color, Enum.Material.Slate, collide)
    value.Shape = Enum.PartType.Cylinder
    return value
end

-- Monta uma massa rochosa facetada a partir de uma peça nativa, com escala e orientação específicas.
local function criarRocha(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    collide: boolean?
): Part
    local value = criarParte(parent, name, size, cframe, color, Enum.Material.Rock, collide)
    value.Shape = Enum.PartType.Ball
    return value
end

-- Compõe um esqueleto ambiental simplificado com ossos não colidíveis posicionados relativamente à origem.
local function criarEsqueleto(parent: Instance, origin: CFrame, scale: number)
    local model = Instance.new("Model")
    model.Name = "SkeletonRemains"
    model.Parent = parent
    local skull = criarParte(
        model,
        "Skull",
        Vector3.new(1.1, 0.9, 1) * scale,
        origin * CFrame.new(-1.25 * scale, 0.45 * scale, 0),
        BONE,
        Enum.Material.SmoothPlastic
    )
    skull.Shape = Enum.PartType.Ball
    for _, x in { -0.22, 0.22 } do
        local eye = criarParte(
            model,
            "EyeSocket",
            Vector3.new(0.2, 0.18, 0.12) * scale,
            origin * CFrame.new((-1.25 + x) * scale, 0.5 * scale, -0.48 * scale),
            IRON,
            Enum.Material.SmoothPlastic
        )
        eye.Shape = Enum.PartType.Ball
    end
    criarCilindro(
        model,
        "Spine",
        Vector3.new(0.2, 2.4, 0.2) * scale,
        origin * CFrame.new(0, 0.25 * scale, 0) * CFrame.Angles(0, 0, math.pi / 2),
        BONE
    )
    for index = 1, 5 do
        criarCilindro(
            model,
            "Rib",
            Vector3.new(0.12, 1.25, 0.12) * scale,
            origin
                * CFrame.new((-0.55 + index * 0.28) * scale, 0.38 * scale, 0)
                * CFrame.Angles(math.pi / 2, 0, 0),
            BONE
        )
    end
    for index, offset in
        {
            Vector3.new(0.7, 0.12, 0.45),
            Vector3.new(1.2, 0.1, -0.35),
            Vector3.new(-0.35, 0.1, -0.45),
        }
    do
        criarCilindro(
            model,
            "LooseBone",
            Vector3.new(0.16, 1.5, 0.16) * scale,
            origin * CFrame.new(offset * scale) * CFrame.Angles(0, 0, index * 0.7),
            BONE
        )
    end
end

-- Monta um painel de pedra em uma lateral da galeria, combinando moldura e relevos esculpidos.
local function criarPainelEsculpido(
    parent: Instance,
    side: number,
    y: number,
    z: number,
    index: number
)
    local x = side * 15.82
    local facingOffset = -side * 0.22
    local panel = criarParte(
        parent,
        "CarvedPanel_" .. index,
        Vector3.new(0.32, 6, 5),
        CFrame.new(x, y, z),
        ROCK_LIGHT,
        Enum.Material.Slate
    )
    local runeColor = if index % 2 == 0 then CARVING else Color3.fromRGB(73, 118, 168)
    criarParte(
        parent,
        "Carving",
        Vector3.new(0.16, 2.9, 0.28),
        CFrame.new(x + facingOffset, y + 0.7, z) * CFrame.Angles(math.rad(35), 0, 0),
        runeColor,
        Enum.Material.Neon
    )
    criarParte(
        parent,
        "Carving",
        Vector3.new(0.16, 0.28, 3.2),
        CFrame.new(x + facingOffset, y - 0.5, z),
        runeColor,
        Enum.Material.Neon
    )
    criarParte(
        parent,
        "Carving",
        Vector3.new(0.16, 1.8, 0.28),
        CFrame.new(x + facingOffset, y - 0.6, z + 1.15) * CFrame.Angles(math.rad(-28), 0, 0),
        runeColor,
        Enum.Material.Neon
    )
    local light = Instance.new("PointLight")
    light.Color = runeColor
    light.Brightness = 0.3
    light.Range = 8
    light.Parent = panel
end

-- Constrói um pilar segmentado de ruína na posição indicada, variando detalhes conforme seu índice.
local function criarPilar(parent: Instance, x: number, z: number, index: number)
    criarCilindro(
        parent,
        "PillarBase_" .. index,
        Vector3.new(2.8, 1, 2.8),
        CFrame.new(x, -24, z) * CFrame.Angles(0, 0, math.pi / 2),
        ROCK_LIGHT,
        false
    )
    criarCilindro(
        parent,
        "Pillar_" .. index,
        Vector3.new(2.1, 13, 2.1),
        CFrame.new(x, -17.5, z) * CFrame.Angles(0, 0, math.pi / 2),
        ROCK,
        false
    )
    criarCilindro(
        parent,
        "PillarCap_" .. index,
        Vector3.new(2.7, 0.7, 2.7),
        CFrame.new(x, -10.7, z) * CFrame.Angles(0, 0, math.pi / 2),
        ROCK_LIGHT,
        false
    )
end

-- Forma uma corrente suspensa com elos cilíndricos alternados e sem colisão funcional.
local function criarCorrentePendente(
    parent: Instance,
    x: number,
    z: number,
    length: number,
    index: number
)
    for linkIndex = 1, length do
        local link = criarParte(
            parent,
            "Chain_" .. index,
            Vector3.new(0.22, 0.65, 0.4),
            CFrame.new(x, -8.7 - linkIndex * 0.52, z)
                * CFrame.Angles(0, if linkIndex % 2 == 0 then math.pi / 2 else 0, 0),
            IRON,
            Enum.Material.Metal
        )
        link.Shape = Enum.PartType.Cylinder
    end
end

-- Compõe um braseiro decorativo com suporte, fonte luminosa e partículas de chama controladas.
local function criarBraseiro(parent: Instance, position: Vector3, index: number)
    local bowl = criarCilindro(
        parent,
        "Brazier_" .. index,
        Vector3.new(1.8, 0.6, 1.8),
        CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
        IRON,
        false
    )
    local flame = criarParte(
        parent,
        "Flame_" .. index,
        Vector3.new(0.75, 1.5, 0.75),
        CFrame.new(position + Vector3.new(0, 1, 0)),
        FIRE,
        Enum.Material.Neon
    )
    flame.Shape = Enum.PartType.Ball
    local light = Instance.new("PointLight")
    light.Color = FIRE
    light.Brightness = 1.2
    light.Range = 17
    light.Shadows = true
    light.Parent = flame
end

-- Acrescenta ao conjunto visual props decorativos opcionais já disponíveis no catálogo do projeto.
local function adicionarDetalhesMarketplace(visual: Folder)
    local content = ServerStorage:FindFirstChild("Content")
    local quarantine = content and content:FindFirstChild("MarketplaceQuarantine")
    local crystalTemplate = quarantine and quarantine:FindFirstChild("Marketplace_CaveCrystals")
    if crystalTemplate and crystalTemplate:IsA("Model") then
        for index, spec in
            {
                { CFrame.new(-14.3, -21.5, -102) * CFrame.Angles(0, 0.45, math.rad(-8)), 0.7 },
                { CFrame.new(14.2, -21.8, -168) * CFrame.Angles(0, -0.6, math.rad(6)), 0.62 },
                { CFrame.new(-13.8, -21.7, -232) * CFrame.Angles(0, 0.25, math.rad(-5)), 0.78 },
            }
        do
            local crystal = crystalTemplate:Clone()
            crystal.Name = "MarketplaceCrystal_" .. index
            crystal:SetAttribute("CreatorStoreAssetId", "117841224800224")
            for _, descendant in crystal:GetDescendants() do
                if descendant:IsA("LuaSourceContainer") then
                    descendant:Destroy()
                elseif descendant:IsA("BasePart") then
                    descendant.Anchored = true
                    descendant.CanCollide = false
                    descendant.CanTouch = false
                    descendant.CanQuery = false
                end
            end
            crystal.Parent = visual
            crystal:ScaleTo(spec[2])
            crystal:PivotTo(spec[1])
        end
    end

    local audioAnchor = criarParte(
        visual,
        "CaveAudioAnchor",
        Vector3.one,
        CFrame.new(0, -15, -135),
        ROCK,
        Enum.Material.SmoothPlastic
    )
    audioAnchor.Transparency = 1
    audioAnchor.CastShadow = false
    audioAnchor:SetAttribute("CreatorStoreAmbienceAssetId", "273398061")
    audioAnchor:SetAttribute("CreatorStoreImpactAssetId", "9119386959")
    local ambienceTemplate = quarantine and quarantine:FindFirstChild("Marketplace_CaveAmbience")
    if ambienceTemplate and ambienceTemplate:IsA("Sound") then
        local ambience = ambienceTemplate:Clone()
        ambience.Name = "CaveAmbience"
        ambience.Looped = true
        ambience.Volume = 0.18
        ambience.RollOffMinDistance = 18
        ambience.RollOffMaxDistance = 180
        ambience.Playing = true
        ambience.Parent = audioAnchor
    end
    local impactTemplate = quarantine and quarantine:FindFirstChild("Marketplace_DeepImpact")
    if impactTemplate and impactTemplate:IsA("Sound") then
        local impact = impactTemplate:Clone()
        impact.Name = "EntranceDeepImpact"
        impact.Looped = false
        impact.Volume = 0.32
        impact.RollOffMinDistance = 8
        impact.RollOffMaxDistance = 70
        impact.Parent = audioAnchor
    end
end

-- Expande a aparência de uma base com elementos de castelo alinhados ao pivô e à orientação do modelo.
local function aplicarCastelo(base: Model)
    local floor = base:FindFirstChild("Floor")
    if not floor or not floor:IsA("BasePart") then
        return
    end
    local old = base:FindFirstChild("CastleVisual")
    if old then
        old:Destroy()
    end
    local stage = math.clamp(tonumber(base:GetAttribute("CastleStage")) or 0, 0, 3)
    base:SetAttribute("CastleStage", stage)
    local props = ServerStorage:FindFirstChild("Content")
    local baseProps = props
        and props:FindFirstChild("Props")
        and props.Props:FindFirstChild("Bases")
    local stages = baseProps and baseProps:FindFirstChild("CastleStages")
    local template = stages and stages:FindFirstChild("Stage" .. stage)
    if not template or not template:IsA("Model") then
        return
    end
    local castle = template:Clone()
    castle.Name = "CastleVisual"
    castle:SetAttribute("CastleStage", stage)
    castle.Parent = base
    castle:PivotTo(floor.CFrame)
    for _, descendant in castle:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
        end
    end
end

-- Percorre os templates de salas e adiciona detalhes ambientais compatíveis sem alterar anchors de encontro e loot.
local function decorarModelosEncontro()
    local content = ServerStorage:FindFirstChild("Content")
    local props = content and content:FindFirstChild("Props")
    local caveProps = props and props:FindFirstChild("Cave")
    local rooms = caveProps and caveProps:FindFirstChild("EncounterRooms")
    if not rooms then
        return
    end
    for roomIndex, room in rooms:GetChildren() do
        if room:IsA("Model") then
            local old = room:FindFirstChild("ExpansionDecor")
            if old then
                old:Destroy()
            end
            local decor = Instance.new("Folder")
            decor.Name = "ExpansionDecor"
            decor.Parent = room
            criarPilar(decor, -16, -23, roomIndex * 10 + 1)
            criarPilar(decor, 16, -37, roomIndex * 10 + 2)
            criarEsqueleto(
                decor,
                CFrame.new(12, 1.1, -42) * CFrame.Angles(0, roomIndex * 0.7, 0),
                0.75
            )
        end
    end
end

-- Reconstrói a camada de expansão visual do mundo, decorando bases e templates sem duplicar uma aplicação anterior.
function VisualExpansion.AplicarAoMundo(world: Model)
    if world:GetAttribute("HubLayoutVersion") then
        return
    end
    local cave = world:FindFirstChild("CaveSector")
    if not cave or not cave:IsA("Model") then
        return
    end
    local surfaceGround = world:FindFirstChild("SurfaceGround")
    if surfaceGround then
        for _, ground in surfaceGround:GetChildren() do
            if ground:IsA("BasePart") and not string.find(ground.Name, "SafeZone", 1, true) then
                ground.Size = Vector3.new(ground.Size.X, 4, ground.Size.Z)
                ground.Position = Vector3.new(ground.Position.X, -2, ground.Position.Z)
            end
        end
    end
    local ramp = cave:FindFirstChild("EntranceRamp")
    local leftRamp = cave:FindFirstChild("RampLeftWall")
    local rightRamp = cave:FindFirstChild("RampRightWall")
    local rampCeiling = cave:FindFirstChild("RampCeiling")
    if ramp and ramp:IsA("BasePart") then
        local rampFrame = ramp.CFrame
        local length = ramp.Size.Z
        ramp.Size = Vector3.new(24, 2, length)
        if leftRamp and leftRamp:IsA("BasePart") then
            leftRamp.Size = Vector3.new(2, 14, length)
            leftRamp.CFrame = rampFrame * CFrame.new(-13, 6, 0)
        end
        if rightRamp and rightRamp:IsA("BasePart") then
            rightRamp.Size = Vector3.new(2, 14, length)
            rightRamp.CFrame = rampFrame * CFrame.new(13, 6, 0)
        end
        if rampCeiling and rampCeiling:IsA("BasePart") then
            rampCeiling.Size = Vector3.new(28, 2, length)
            rampCeiling.CFrame = rampFrame * CFrame.new(0, 13, 0)
        end
    end
    local extraction = cave:FindFirstChild("CaveExtractionZone")
    if extraction and extraction:IsA("BasePart") then
        extraction.Size = Vector3.new(28, 12, 5)
    end

    local gallery = cave:FindFirstChild("MainGallery")
    if gallery and gallery:IsA("Model") then
        local floor = gallery:FindFirstChild("GalleryFloor")
        local ceiling = gallery:FindFirstChild("GalleryCeiling")
        local back = gallery:FindFirstChild("GalleryBackWall")
        if floor and floor:IsA("BasePart") then
            floor.Size = Vector3.new(32, 2, 220)
            floor.CFrame = CFrame.new(0, -25, -155)
        end
        if ceiling and ceiling:IsA("BasePart") then
            ceiling.Size = Vector3.new(36, 2, 220)
            ceiling.CFrame = CFrame.new(0, -7, -155)
        end
        if back and back:IsA("BasePart") then
            back.Size = Vector3.new(34, 18, 2)
            back.CFrame = CFrame.new(0, -16, -265)
        end
        for _, wall in gallery:GetChildren() do
            if wall:IsA("BasePart") and string.find(wall.Name, "GalleryWall_L_", 1, true) == 1 then
                wall.Size = Vector3.new(2, 18, wall.Size.Z)
                wall.Position = Vector3.new(-17, -16, wall.Position.Z)
            elseif
                wall:IsA("BasePart") and string.find(wall.Name, "GalleryWall_R_", 1, true) == 1
            then
                wall.Size = Vector3.new(2, 18, wall.Size.Z)
                wall.Position = Vector3.new(17, -16, wall.Position.Z)
            end
        end
        local leftTail = gallery:FindFirstChild("GalleryWall_L_4")
            or criarParte(
                gallery,
                "GalleryWall_L_4",
                Vector3.new(2, 18, 65),
                CFrame.new(-17, -16, -232.5),
                ROCK,
                Enum.Material.Rock,
                true
            )
        local rightTail = gallery:FindFirstChild("GalleryWall_R_3")
            or criarParte(
                gallery,
                "GalleryWall_R_3",
                Vector3.new(2, 18, 65),
                CFrame.new(17, -16, -232.5),
                ROCK,
                Enum.Material.Rock,
                true
            )
        leftTail.Size = Vector3.new(2, 18, 65)
        leftTail.CFrame = CFrame.new(-17, -16, -232.5)
        rightTail.Size = Vector3.new(2, 18, 65)
        rightTail.CFrame = CFrame.new(17, -16, -232.5)
        for _, socket in gallery:GetChildren() do
            if
                socket:IsA("BasePart")
                and string.find(socket.Name, "EncounterSocket_", 1, true) == 1
            then
                local side = if socket.Position.X < 0 then -1 else 1
                socket.CFrame = CFrame.lookAt(
                    Vector3.new(side * 17, -25, socket.Position.Z),
                    Vector3.new(side * 18, -25, socket.Position.Z)
                )
            end
        end
    end

    local old = cave:FindFirstChild("VisualUpgrade")
    if old then
        old:Destroy()
    end
    local visual = Instance.new("Folder")
    visual.Name = "VisualUpgrade"
    visual:SetAttribute("GeneratedBy", "VisualExpansionV2")
    visual.Parent = cave

    criarParte(
        visual,
        "EntranceBerm_L",
        Vector3.new(15, 16, 38),
        CFrame.new(-20, -2.5, -5) * CFrame.Angles(0, math.rad(-3), math.rad(-5)),
        ROCK,
        Enum.Material.Rock,
        true
    )
    criarParte(
        visual,
        "EntranceBerm_R",
        Vector3.new(15, 16, 38),
        CFrame.new(20, -2.5, -5) * CFrame.Angles(0, math.rad(3), math.rad(5)),
        ROCK,
        Enum.Material.Rock,
        true
    )
    criarParte(
        visual,
        "EntranceUnderfill",
        Vector3.new(48, 22, 34),
        CFrame.new(0, -18.5, 9),
        ROCK,
        Enum.Material.Rock,
        true
    )

    if ramp and ramp:IsA("BasePart") then
        local rampFrame = ramp.CFrame
        local length = ramp.Size.Z
        criarParte(
            visual,
            "RampFoundation",
            Vector3.new(36, 18, length + 6),
            rampFrame * CFrame.new(0, -10, 0),
            ROCK,
            Enum.Material.Rock,
            true
        )
        criarParte(
            visual,
            "RampSideFill_L",
            Vector3.new(7, 20, length + 4),
            rampFrame * CFrame.new(-15.5, -3.5, 0),
            ROCK,
            Enum.Material.Rock,
            true
        )
        criarParte(
            visual,
            "RampSideFill_R",
            Vector3.new(7, 20, length + 4),
            rampFrame * CFrame.new(15.5, -3.5, 0),
            ROCK,
            Enum.Material.Rock,
            true
        )
        for index, zOffset in { -0.4, -0.1, 0.22, 0.47 } do
            local side = if index % 2 == 0 then 1 else -1
            criarRocha(
                visual,
                "RampEdgeRock_" .. index,
                Vector3.new(7 + index, 5 + index % 2, 9),
                rampFrame
                    * CFrame.new(side * 15.2, 3.1, zOffset * length)
                    * CFrame.Angles(index * 0.17, index * 0.28, side * 0.16),
                if index % 2 == 0 then ROCK_LIGHT else ROCK
            )
        end
    end

    for index, spec in
        {
            {
                Vector3.new(-17, 2.5, 14),
                Vector3.new(12, 13, 10),
                Vector3.new(0.04, -0.1, -0.12),
                ROCK,
            },
            {
                Vector3.new(17, 2.2, 14),
                Vector3.new(12, 12, 10),
                Vector3.new(-0.04, 0.12, 0.14),
                ROCK_LIGHT,
            },
            {
                Vector3.new(-21.5, 0, 12.5),
                Vector3.new(14, 10, 13),
                Vector3.new(0.08, 0.2, -0.08),
                ROCK_LIGHT,
            },
            {
                Vector3.new(21.8, -0.2, 12.5),
                Vector3.new(15, 10, 13),
                Vector3.new(-0.06, -0.18, 0.1),
                ROCK,
            },
            {
                Vector3.new(-14.5, 7.7, 14.5),
                Vector3.new(10, 10, 9),
                Vector3.new(0.12, -0.06, -0.1),
                ROCK_LIGHT,
            },
            {
                Vector3.new(14.2, 7.8, 14.5),
                Vector3.new(10, 10, 9),
                Vector3.new(-0.1, 0.08, 0.11),
                ROCK,
            },
            {
                Vector3.new(-8, 11.5, 14.8),
                Vector3.new(13, 7, 9),
                Vector3.new(0.05, 0.12, -0.06),
                ROCK,
            },
            {
                Vector3.new(7, 11.7, 14.8),
                Vector3.new(14, 7, 9),
                Vector3.new(-0.06, -0.1, 0.07),
                ROCK_LIGHT,
            },
            {
                Vector3.new(-24, 5.8, 13.5),
                Vector3.new(11, 12, 11),
                Vector3.new(0.12, 0.08, -0.09),
                ROCK,
            },
            {
                Vector3.new(24, 5.5, 13.5),
                Vector3.new(11, 12, 11),
                Vector3.new(-0.1, -0.08, 0.08),
                ROCK_LIGHT,
            },
            {
                Vector3.new(-14, 12.8, 15.2),
                Vector3.new(12, 7, 10),
                Vector3.new(0.06, 0.16, -0.04),
                ROCK_LIGHT,
            },
            {
                Vector3.new(14, 13, 15.2),
                Vector3.new(13, 7, 10),
                Vector3.new(-0.08, -0.15, 0.05),
                ROCK,
            },
            {
                Vector3.new(0, 14, 15.2),
                Vector3.new(16, 6, 10),
                Vector3.new(0.04, 0.06, -0.03),
                ROCK,
            },
        }
    do
        criarParte(
            visual,
            "EntranceLayeredRock_" .. index,
            spec[2],
            CFrame.new(spec[1]) * CFrame.Angles(spec[3].X, spec[3].Y, spec[3].Z),
            spec[4],
            Enum.Material.Rock,
            index <= 4
        )
    end
    for index, spec in
        {
            { Vector3.new(-8.7, 8.3, 13.5), Vector3.new(2.2, 5.8, 2.8), math.rad(-11) },
            { Vector3.new(8.2, 8.6, 13.7), Vector3.new(2.1, 5.1, 2.7), math.rad(13) },
            { Vector3.new(-4.5, 11, 13.6), Vector3.new(1.7, 3.8, 2.2), math.rad(-7) },
        }
    do
        criarParte(
            visual,
            "EntranceFang_" .. index,
            spec[2],
            CFrame.new(spec[1]) * CFrame.Angles(0, 0, spec[3]),
            ROCK_LIGHT,
            Enum.Material.Slate
        )
    end
    criarEsqueleto(visual, CFrame.new(-17.5, 0.5, 8.5) * CFrame.Angles(0, 0.7, 0), 0.85)
    criarBraseiro(visual, Vector3.new(-11.5, 0.5, 9), 90)
    criarBraseiro(visual, Vector3.new(11.5, 0.5, 9), 91)

    for index, z in { -58, -96, -134, -172, -210, -248 } do
        local tint = if index % 2 == 0 then ROCK_LIGHT else ROCK
        criarParte(
            visual,
            "GalleryRibL_" .. index,
            Vector3.new(2.2, 16, 4),
            CFrame.new(-15.3, -16, z) * CFrame.Angles(0, 0, math.rad(-5)),
            tint,
            Enum.Material.Rock
        )
        criarParte(
            visual,
            "GalleryRibR_" .. index,
            Vector3.new(2.2, 16, 4),
            CFrame.new(15.3, -16, z) * CFrame.Angles(0, 0, math.rad(5)),
            tint,
            Enum.Material.Rock
        )
        criarParte(
            visual,
            "GalleryRibTop_" .. index,
            Vector3.new(28, 2, 4),
            CFrame.new(0, -8.3, z),
            tint,
            Enum.Material.Rock
        )
    end

    for index, z in { -68, -88, -112, -150, -178, -218, -246 } do
        for _, side in { -1, 1 } do
            local x = side * (14.7 + (index % 2) * 0.5)
            local outcrop = criarParte(
                visual,
                "WallOutcrop_" .. index,
                Vector3.new(3.2 + (index % 3), 2.4 + (index % 2), 5.5),
                CFrame.new(x, -18.5 + (index % 3), z)
                    * CFrame.Angles(index * 0.19, side * index * 0.13, index * 0.11),
                if index % 2 == 0 then ROCK_LIGHT else ROCK,
                Enum.Material.Rock
            )
            outcrop.Shape = Enum.PartType.Ball
        end
        local ceilingRock = criarParte(
            visual,
            "CeilingOutcrop_" .. index,
            Vector3.new(4.5, 2.2, 6),
            CFrame.new(if index % 2 == 0 then -7 else 7, -8.1, z - 5),
            ROCK,
            Enum.Material.Rock
        )
        ceilingRock.Shape = Enum.PartType.Ball
    end

    for index, spec in
        {
            { -13.2, -70 },
            { 13.2, -105 },
            { -13.2, -145 },
            { 13.2, -185 },
            { -13.2, -225 },
            { 13.2, -252 },
        }
    do
        criarPilar(visual, spec[1], spec[2], index)
    end
    for index, spec in
        {
            { -1, -15.5, -76 },
            { 1, -15.5, -118 },
            { -1, -15.5, -160 },
            { 1, -15.5, -202 },
            { -1, -15.5, -242 },
        }
    do
        criarPainelEsculpido(visual, spec[1], spec[2], spec[3], index)
    end
    for index, spec in
        {
            { CFrame.new(-10, -23.8, -64) * CFrame.Angles(0, 0.35, 0), 0.8 },
            { CFrame.new(9, -23.8, -126) * CFrame.Angles(0, -0.7, 0), 0.9 },
            { CFrame.new(-8, -23.8, -194) * CFrame.Angles(0, 1.2, 0), 0.85 },
            { CFrame.new(5, -23.8, -248) * CFrame.Angles(0, -0.4, 0), 1.0 },
        }
    do
        criarEsqueleto(visual, spec[1], spec[2])
    end
    for index, spec in { { -7, -82, 5 }, { 8, -138, 7 }, { -5, -192, 6 }, { 7, -238, 8 } } do
        criarCorrentePendente(visual, spec[1], spec[2], spec[3], index)
    end
    criarBraseiro(visual, Vector3.new(-10, -23.5, -252), 1)
    criarBraseiro(visual, Vector3.new(10, -23.5, -252), 2)
    criarParte(
        visual,
        "DeepShrine",
        Vector3.new(12, 1.5, 8),
        CFrame.new(0, -23.8, -252),
        ROCK_LIGHT,
        Enum.Material.Slate,
        true
    )
    criarPainelEsculpido(visual, -1, -15.5, -260, 20)
    criarPainelEsculpido(visual, 1, -15.5, -260, 21)

    local basesModel = world:FindFirstChild("Bases")
    if basesModel then
        for _, base in basesModel:GetChildren() do
            if base:IsA("Model") then
                aplicarCastelo(base)
            end
        end
    end
    adicionarDetalhesMarketplace(visual)
    decorarModelosEncontro()
end

return VisualExpansion

--!strict

local UpgradeConfig = require(game:GetService("ReplicatedStorage").Shared.Config.UpgradeConfig)
local EnemyDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local RarityDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.RarityDefinitions)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local VisualExpansion = require(script.Parent.VisualExpansion)

local WorldBuilder = {}

local GENERATED_ATTRIBUTE = "GeneratedByRUM"
local TEMPORARY_LIGHT_TAG = "TemporaryCaveLight"
local CRYSTAL_BLUE = Color3.fromRGB(80, 170, 255)
local CRYSTAL_PURPLE = Color3.fromRGB(165, 95, 255)

-- Retorna uma pasta existente com o nome indicado ou cria o contêiner necessário para o conteúdo gerado.
local function garantirPasta(parent: Instance, name: string): Folder
    local existing = parent:FindFirstChild(name)
    if existing and existing:IsA("Folder") then
        return existing
    end
    local folder = Instance.new("Folder")
    folder.Name = name
    folder.Parent = parent
    return folder
end

-- Cria a hierarquia compartilhada de animações e preenche sequências ausentes usadas pelos rigs de monstros.
local function garantirCatalogoAnimacoes()
    local shared = ReplicatedStorage:WaitForChild("Shared")
    local animations = garantirPasta(shared, "Animations")
    local playerAnimations = garantirPasta(animations, "Player")
    local legacySwordAttacks = animations:FindFirstChild("SwordAttacks")
    if legacySwordAttacks and not playerAnimations:FindFirstChild("SwordAttacks") then
        legacySwordAttacks.Parent = playerAnimations
    end
    garantirPasta(playerAnimations, "SwordAttacks")

    local monsters = garantirPasta(animations, "Monsters")
    for _, definition in EnemyDefinitions.ObterTodos() do
        local enemyId = definition.Id
        local enemyFolder = garantirPasta(monsters, definition.Animations.FolderName)
        for _, clipName in { "Idle", "Walk", "Attack", "Death" } do
            local assetName = (definition.Animations :: any)[clipName] :: string
            local existing = enemyFolder:FindFirstChild(assetName)
            if not existing then
                local animation = Instance.new("Animation")
                animation.Name = assetName
                animation:SetAttribute("EnemyId", enemyId)
                animation:SetAttribute("Clip", clipName)
                animation.Parent = enemyFolder
            end
        end
    end
end

-- Expõe a preparação idempotente do catálogo de animações para ferramentas de reconstrução executadas separadamente.
function WorldBuilder.GarantirCatalogoAnimacoes()
    garantirCatalogoAnimacoes()
end

-- Cria uma Part ancorada com tamanho, transformação, cor, material e colisão definidos pelo gerador.
local function criarParte(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    transparency: number?
): Part
    local value = Instance.new("Part")
    value.Name = name
    value.Size = size
    value.CFrame = cframe
    value.Color = color
    value.Material = Enum.Material.SmoothPlastic
    value.Anchored = true
    value.TopSurface = Enum.SurfaceType.Smooth
    value.BottomSurface = Enum.SurfaceType.Smooth
    value.Transparency = transparency or 0
    value.Parent = parent
    return value
end

-- Cria uma peça invisível e não colidível usada como volume, anchor ou socket pelos serviços de gameplay.
local function criarMarcador(parent: Instance, name: string, size: Vector3, cframe: CFrame): Part
    local value = criarParte(parent, name, size, cframe, Color3.new(1, 1, 1), 1)
    value.CanCollide = false
    value.CanTouch = false
    value.CanQuery = false
    return value
end

-- Anexa um ProximityPrompt padronizado à peça para oferecer a ação e o nome informados.
local function adicionarPrompt(parent: BasePart, action: string, object: string): ProximityPrompt
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = action
    prompt.ObjectText = object
    prompt.HoldDuration = 0.15
    prompt.MaxActivationDistance = 10
    prompt.RequiresLineOfSight = false
    prompt.Parent = parent
    return prompt
end

-- Compõe um cristal decorativo de partes nativas com brilho e cor coerentes com a variação solicitada.
local function adicionarCristal(
    parent: Instance,
    name: string,
    cframe: CFrame,
    color: Color3,
    brightness: number,
    range: number
): Part
    local crystal = criarParte(parent, name, Vector3.new(1.2, 4, 1.2), cframe, color)
    crystal.Material = Enum.Material.Neon
    crystal.CanCollide = false
    crystal.CanTouch = false
    crystal.CanQuery = false
    crystal:SetAttribute(GENERATED_ATTRIBUTE, true)
    CollectionService:AddTag(crystal, TEMPORARY_LIGHT_TAG)
    local light = Instance.new("PointLight")
    light.Name = "CrystalGlow"
    light.Color = color
    light.Brightness = brightness
    light.Range = range
    light.Shadows = false
    light.Parent = crystal
    return crystal
end

-- Aplica ao modelo de tesouro a iluminação e as partículas correspondentes à configuração de sua raridade.
local function adicionarEfeitosTesouro(primary: BasePart, rarity: string)
    local definition = RarityDefinitions.ObterPorId(rarity)
    if definition.VisualConfig.GlowBrightness > 0 and not primary:FindFirstChild("RarityGlow") then
        local light = Instance.new("PointLight")
        light.Name, light.Color, light.Brightness, light.Range, light.Shadows =
            "RarityGlow",
            definition.VisualConfig.Color,
            definition.VisualConfig.GlowBrightness,
            definition.VisualConfig.GlowRange,
            false
        light.Parent = primary
    end
    if
        definition.VisualConfig.ParticleRate > 0 and not primary:FindFirstChild("RarityParticles")
    then
        local attachment = Instance.new("Attachment")
        attachment.Name, attachment.Parent = "RarityParticles", primary
        local particles = Instance.new("ParticleEmitter")
        particles.Texture, particles.Color, particles.LightEmission, particles.Rate =
            "rbxasset://textures/particles/sparkles_main.dds",
            ColorSequence.new(definition.VisualConfig.Color),
            0.8,
            definition.VisualConfig.ParticleRate
        particles.Lifetime, particles.Speed, particles.SpreadAngle =
            NumberRange.new(0.5, 1.1), NumberRange.new(0.5, 1.5), Vector2.new(180, 180)
        particles.Parent = attachment
    end
end

-- Gera no catálogo um modelo de tesouro para a raridade indicada e prepara sua peça primária e efeitos visuais.
local function criarModeloTesouro(parent: Folder, name: string, rarity: string)
    local existing = parent:FindFirstChild(name)
    if existing and existing:IsA("Model") then
        local primary = existing.PrimaryPart or existing:FindFirstChildWhichIsA("BasePart", true)
        if primary then
            existing.PrimaryPart = primary
            existing:SetAttribute("Rarity", rarity)
            adicionarEfeitosTesouro(primary, rarity)
        end
        return
    end
    local rarityDefinition = RarityDefinitions.ObterPorId(rarity)
    local color = rarityDefinition.VisualConfig.Color
    local model = Instance.new("Model")
    model.Name = name
    model:SetAttribute("PropContract", "TreasureV1")
    model:SetAttribute("Rarity", rarity)
    model:SetAttribute("RarityVisualApplied", true)
    local scale = rarityDefinition.VisualConfig.Scale
    local core = criarParte(model, "Core", Vector3.new(2.2, 2.2, 2.2) * scale, CFrame.new(), color)
    core.Shape = if rarity == "Legendary" then Enum.PartType.Cylinder else Enum.PartType.Ball
    core.Material = Enum.Material.Neon
    if rarity == "Epic" or rarity == "Mythic" or rarity == "Legendary" or rarity == "Secret" then
        local ornamentCount = if rarity == "Epic"
            then 3
            else if rarity == "Mythic" then 4 else if rarity == "Legendary" then 6 else 8
        for index = 1, ornamentCount do
            local angle = index / ornamentCount * math.pi * 2
            local ornament = criarParte(
                model,
                `Ornament_{index}`,
                Vector3.new(0.3, 1.2 + scale, 0.3),
                CFrame.new(math.cos(angle) * 1.5 * scale, 0, math.sin(angle) * 1.5 * scale)
                    * CFrame.Angles(0, -angle, math.rad(35)),
                color:Lerp(Color3.new(1, 1, 1), 0.25)
            )
            ornament.Material = Enum.Material.Neon
            ornament.CanCollide = false
        end
    end
    adicionarEfeitosTesouro(core, rarity)
    model.PrimaryPart = core
    model.Parent = parent
end

-- Une duas peças por WeldConstraint para que permaneçam como um único conjunto físico.
local function soldar(part0: BasePart, part1: BasePart)
    local constraint = Instance.new("WeldConstraint")
    constraint.Part0 = part0
    constraint.Part1 = part1
    constraint.Parent = part1
end

-- Constrói um rig de criatura com partes, Humanoid, atributos e articulações exigidos pelo EnemyService.
local function criarModeloCriatura(
    parent: Folder,
    name: string,
    displayName: string,
    color: Color3,
    scale: number
)
    if parent:FindFirstChild(name) then
        return
    end
    local model = Instance.new("Model")
    model.Name = name
    model:SetAttribute("PropContract", "CreatureV1")
    local root = criarParte(
        model,
        "HumanoidRootPart",
        Vector3.new(2, 2, 1) * scale,
        CFrame.new(),
        Color3.new(1, 1, 1),
        1
    )
    root.Anchored = false
    root.CanCollide = true
    local torso = criarParte(
        model,
        "Torso",
        Vector3.new(3.5, 3, 2.5) * scale,
        CFrame.new(0, 1.5 * scale, 0),
        color
    )
    torso.Anchored = false
    torso.CanCollide = false
    local head = criarParte(
        model,
        "Head",
        Vector3.new(2.5, 2.5, 2.5) * scale,
        CFrame.new(0, 4 * scale, 0),
        color:Lerp(Color3.new(1, 1, 1), 0.2)
    )
    head.Shape = Enum.PartType.Ball
    head.Anchored = false
    head.CanCollide = false
    soldar(root, torso)
    soldar(root, head)
    local humanoid = Instance.new("Humanoid")
    humanoid.DisplayName = displayName
    humanoid.WalkSpeed = 10
    humanoid.Parent = model
    model.PrimaryPart = root
    model.Parent = parent
end

-- Cria no catálogo o baú base e suas variantes visuais por raridade.
local function criarModeloBau(parent: Folder)
    -- Monta uma variante nomeada do baú com cores, escala e efeitos derivados da raridade opcional.
    local function criar(name: string, rarity: string?)
        local existing = parent:FindFirstChild(name)
        if existing and existing:IsA("Model") then
            local primary = existing.PrimaryPart
                or existing:FindFirstChildWhichIsA("BasePart", true)
            if rarity and primary then
                existing.PrimaryPart = primary
                existing:SetAttribute("Rarity", rarity)
                adicionarEfeitosTesouro(primary, rarity)
            end
            return
        end
        local color = if rarity
            then assert(RarityDefinitions.ObterPorId(rarity)).VisualConfig.Color
            else Color3.fromRGB(165, 95, 255)
        local model = Instance.new("Model")
        model.Name, model.Parent = name, parent
        model:SetAttribute("PropContract", "CargoV1")
        local body = criarParte(
            model,
            "Body",
            Vector3.new(3.4, 2.2, 2.5),
            CFrame.new(),
            Color3.fromRGB(93, 55, 35)
        )
        local lid = criarParte(
            model,
            "Lid",
            Vector3.new(3.5, 0.8, 2.6),
            CFrame.new(0, 1.45, 0),
            Color3.fromRGB(137, 82, 43)
        )
        lid.Material = Enum.Material.Wood
        local seal = criarParte(
            model,
            "ArcaneSeal",
            Vector3.new(0.55, 1.2, 0.35),
            CFrame.new(0, 0.6, -1.4),
            color
        )
        seal.Material = Enum.Material.Neon
        if rarity then
            model:SetAttribute("Rarity", rarity)
            adicionarEfeitosTesouro(seal, rarity)
        end
        model.PrimaryPart = body
    end
    criar("SealedChest", nil)
    for _, rarity in RarityDefinitions.ObterOrdem() do
        criar(`SealedChest_{rarity}`, rarity)
    end
end

-- Gera os templates das armas disponíveis para que o inventário possa instanciar suas entidades por nível.
local function criarModelosEquipamento(parent: Folder)
    if not parent:FindFirstChild("StarterSword") then
        local sword = Instance.new("Model")
        sword.Name = "StarterSword"
        local handle = criarParte(
            sword,
            "Handle",
            Vector3.new(0.4, 3, 0.6),
            CFrame.new(),
            Color3.fromRGB(125, 125, 125)
        )
        sword.PrimaryPart = handle
        sword.Parent = parent
    end
    if not parent:FindFirstChild("UpgradedSword") then
        local sword = Instance.new("Model")
        sword.Name = "UpgradedSword"
        local handle = criarParte(
            sword,
            "Handle",
            Vector3.new(0.5, 3.5, 0.7),
            CFrame.new(),
            Color3.fromRGB(84, 188, 255)
        )
        handle.Material = Enum.Material.Neon
        sword.PrimaryPart = handle
        sword.Parent = parent
    end
end

-- Constrói uma base completa no CFrame de layout informado, incluindo spawn, pedestais, oficina e zona segura etiquetada.
local function criarBase(parent: Model, index: number, baseCFrame: CFrame)
    local model = Instance.new("Model")
    model.Name = string.format("BaseSlot_%02d", index)
    model:SetAttribute("BaseSlotId", index)
    model:SetAttribute("OwnerUserId", 0)
    model:SetAttribute("OwnerName", "Livre")
    model:SetAttribute(GENERATED_ATTRIBUTE, true)
    CollectionService:AddTag(model, "BaseSlot")

    local floor =
        criarParte(model, "Floor", Vector3.new(42, 1, 32), baseCFrame, Color3.fromRGB(45, 53, 64))
    floor.Material = Enum.Material.Slate
    local safeZone =
        criarMarcador(model, "SafeZone", Vector3.new(42, 12, 32), baseCFrame * CFrame.new(0, 6, 0))
    CollectionService:AddTag(safeZone, "SafeZone")
    local spawn = Instance.new("SpawnLocation")
    spawn.Name = "OwnerSpawn"
    spawn.Size = Vector3.new(4, 1, 4)
    spawn.CFrame = baseCFrame * CFrame.new(0, 1, 10)
    spawn.Color = Color3.fromRGB(79, 168, 255)
    spawn.Material = Enum.Material.Neon
    spawn.Transparency = 0.35
    spawn.Anchored = true
    spawn.CanCollide = false
    spawn.Neutral = true
    spawn.Duration = 0
    spawn.AllowTeamChangeOnTouch = false
    spawn.Parent = model

    local pedestals = Instance.new("Folder")
    pedestals.Name = "Pedestals"
    pedestals.Parent = model
    local offsets = {
        Vector3.new(-10, 1.75, -7),
        Vector3.new(0, 1.75, -7),
        Vector3.new(10, 1.75, -7),
        Vector3.new(-10, 1.75, 1),
        Vector3.new(0, 1.75, 1),
        Vector3.new(10, 1.75, 1),
    }
    for slotIndex, offset in offsets do
        local pedestal = criarParte(
            pedestals,
            string.format("Pedestal_%02d", slotIndex),
            Vector3.new(4, 2.5, 4),
            baseCFrame * CFrame.new(offset),
            Color3.fromRGB(133, 111, 78)
        )
        pedestal:SetAttribute("SlotIndex", slotIndex)
        CollectionService:AddTag(pedestal, "PedestalSlot")
    end

    local workshopPad = criarParte(
        model,
        "WorkshopPad",
        Vector3.new(7, 0.5, 7),
        baseCFrame * CFrame.new(14, 0.75, 9),
        Color3.fromRGB(255, 157, 64)
    )
    workshopPad.Material = Enum.Material.Neon
    CollectionService:AddTag(workshopPad, "WorkshopPad")
    adicionarPrompt(workshopPad, "Construir oficina", `{UpgradeConfig.WorkshopCost} moedas`)
    local workshop = Instance.new("Model")
    workshop.Name = "WorkshopVisual"
    workshop.Parent = model
    local tablePart = criarParte(
        workshop,
        "WorkBench",
        Vector3.new(10, 3, 5),
        baseCFrame * CFrame.new(12, 2, -8),
        Color3.fromRGB(92, 65, 45),
        0.8
    )
    tablePart.CanCollide = false
    local sign = criarParte(
        workshop,
        "Sign",
        Vector3.new(8, 4, 0.5),
        baseCFrame * CFrame.new(12, 5, -10),
        Color3.fromRGB(255, 184, 77),
        0.8
    )
    sign.CanCollide = false

    local labelPart = criarParte(
        model,
        "BaseLabel",
        Vector3.new(6, 5, 0.5),
        baseCFrame * CFrame.new(0, 4, 15),
        Color3.fromRGB(24, 27, 32)
    )
    local surface = Instance.new("SurfaceGui")
    surface.Face = Enum.NormalId.Front
    surface.Parent = labelPart
    local text = Instance.new("TextLabel")
    text.Name = "OwnerText"
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundTransparency = 1
    text.Text = `Base {index}`
    text.TextColor3 = Color3.new(1, 1, 1)
    text.TextScaled = true
    text.Font = Enum.Font.GothamBold
    text.Parent = surface
    model.PrimaryPart = floor
    model.Parent = parent
end

-- Cria uma seção de terreno transitável do hub e a identifica para validações de zona segura.
local function criarParteSoloSeguro(parent: Model, name: string, size: Vector3, position: Vector3)
    local ground = criarParte(parent, name, size, CFrame.new(position), Color3.fromRGB(75, 151, 75))
    ground.Material = Enum.Material.Grass
    local zone = criarMarcador(
        parent,
        name .. "SafeZone",
        Vector3.new(size.X, 30, size.Z),
        CFrame.new(position.X, 15, position.Z)
    )
    CollectionService:AddTag(zone, "SafeZone")
end

-- Remove a Baseplate padrão quando ela conflita com o hub gerado e cria o piso segmentado que mantém o pátio livre.
local function substituirBaseplatePadrao(world: Model)
    local baseplate = Workspace:FindFirstChild("Baseplate")
    if baseplate then
        assert(
            baseplate:IsA("BasePart")
                and (baseplate.Size - Vector3.new(2048, 16, 2048)).Magnitude < 0.1,
            "RUM: Baseplate personalizada encontrada; recusando substituição automática"
        )
        baseplate:Destroy()
    end
    local ground = Instance.new("Model")
    ground.Name = "SurfaceGround"
    ground:SetAttribute(GENERATED_ATTRIBUTE, true)
    ground.Parent = world
    criarParteSoloSeguro(
        ground,
        "GroundLeft",
        Vector3.new(1012, 16, 2048),
        Vector3.new(-518, -8, 0)
    )
    criarParteSoloSeguro(
        ground,
        "GroundRight",
        Vector3.new(1012, 16, 2048),
        Vector3.new(518, -8, 0)
    )
    criarParteSoloSeguro(ground, "GroundFront", Vector3.new(24, 16, 1004), Vector3.new(0, -8, 522))
    criarParteSoloSeguro(ground, "GroundBack", Vector3.new(24, 16, 972), Vector3.new(0, -8, -538))
end

-- Constrói uma sequência de paredes laterais a partir de intervalos, permitindo aberturas planejadas no perímetro.
local function criarSegmentosParede(
    parent: Model,
    sideX: number,
    segments: { { number } },
    color: Color3
)
    for index, segment in segments do
        local startZ = segment[1]
        local endZ = segment[2]
        local length = math.abs(endZ - startZ)
        local wall = criarParte(
            parent,
            `GalleryWall_{if sideX < 0 then "L" else "R"}_{index}`,
            Vector3.new(2, 14, length),
            CFrame.new(sideX, -18, (startZ + endZ) * 0.5),
            color
        )
        wall.Material = Enum.Material.Rock
    end
end

-- Cria e etiqueta o socket de uma sala, registrando orientação e índice usados pela geração de encontros.
local function criarPontoEncontro(parent: Model, index: number, position: Vector3, outward: Vector3)
    local socket = criarMarcador(
        parent,
        string.format("EncounterSocket_%02d", index),
        Vector3.new(3, 3, 3),
        CFrame.lookAt(position, position + outward)
    )
    socket:SetAttribute("SocketId", string.format("Encounter_%02d", index))
    socket:SetAttribute("Level", 1)
    CollectionService:AddTag(socket, "EncounterSocket")
end

-- Monta a estrutura física original da caverna e seus marcadores de encontros, extração, inimigos e loot.
local function criarCavernaFisica(parent: Model)
    local cave = Instance.new("Model")
    cave.Name = "CaveSector"
    cave:SetAttribute(GENERATED_ATTRIBUTE, true)
    cave.Parent = parent
    local rock = Color3.fromRGB(37, 34, 43)
    local floorColor = Color3.fromRGB(56, 50, 62)

    local rampStart = Vector3.new(0, 0, 16)
    local rampEnd = Vector3.new(0, -24, -50)
    local midpoint = (rampStart + rampEnd) * 0.5
    local length = (rampEnd - rampStart).Magnitude
    local rampCFrame = CFrame.lookAt(midpoint, rampEnd)
    local rampFloor =
        criarParte(cave, "EntranceRamp", Vector3.new(18, 2, length), rampCFrame, floorColor)
    rampFloor.Material = Enum.Material.Slate
    criarParte(
        cave,
        "RampLeftWall",
        Vector3.new(2, 14, length),
        rampCFrame * CFrame.new(-10, 6, 0),
        rock
    ).Material =
        Enum.Material.Rock
    criarParte(
        cave,
        "RampRightWall",
        Vector3.new(2, 14, length),
        rampCFrame * CFrame.new(10, 6, 0),
        rock
    ).Material =
        Enum.Material.Rock
    criarParte(
        cave,
        "RampCeiling",
        Vector3.new(22, 2, length),
        rampCFrame * CFrame.new(0, 13, 0),
        rock
    ).Material =
        Enum.Material.Rock
    local extraction =
        criarMarcador(cave, "CaveExtractionZone", Vector3.new(20, 12, 5), CFrame.new(0, 5, 17))
    extraction.CanTouch = true
    CollectionService:AddTag(extraction, "CaveExtractionZone")

    local gallery = Instance.new("Model")
    gallery.Name = "MainGallery"
    gallery.Parent = cave
    local galleryFloor = criarParte(
        gallery,
        "GalleryFloor",
        Vector3.new(18, 2, 150),
        CFrame.new(0, -25, -125),
        floorColor
    )
    galleryFloor.Material = Enum.Material.Slate
    criarParte(gallery, "GalleryCeiling", Vector3.new(22, 2, 150), CFrame.new(0, -11, -125), rock).Material =
        Enum.Material.Rock
    criarParte(gallery, "GalleryBackWall", Vector3.new(20, 14, 2), CFrame.new(0, -18, -200), rock).Material =
        Enum.Material.Rock
    criarSegmentosParede(gallery, -10, { { -50, -78 }, { -92, -158 }, { -172, -200 } }, rock)
    criarSegmentosParede(gallery, 10, { { -50, -118 }, { -132, -200 } }, rock)
    criarPontoEncontro(gallery, 1, Vector3.new(-10, -25, -85), Vector3.new(-1, 0, 0))
    criarPontoEncontro(gallery, 2, Vector3.new(10, -25, -125), Vector3.new(1, 0, 0))
    criarPontoEncontro(gallery, 3, Vector3.new(-10, -25, -165), Vector3.new(-1, 0, 0))
    return cave
end

-- Gera um template modular de sala com piso, limites e anchors necessários para encaixe em um EncounterSocket.
local function criarModeloSalaEncontro(
    parent: Folder,
    name: string,
    floorColor: Color3,
    accentColor: Color3,
    variant: number
)
    local old = parent:FindFirstChild(name)
    if old then
        if old:GetAttribute(GENERATED_ATTRIBUTE) ~= true then
            return
        end
        old:Destroy()
    end
    local model = Instance.new("Model")
    model.Name = name
    model:SetAttribute("PropContract", "EncounterRoomV1")
    model:SetAttribute(GENERATED_ATTRIBUTE, true)
    local connector = criarMarcador(model, "Connector", Vector3.new(2, 2, 2), CFrame.new())
    local corridor =
        criarParte(model, "BranchFloor", Vector3.new(14, 2, 16), CFrame.new(0, 0, -7), floorColor)
    corridor.Material = Enum.Material.Slate
    criarParte(
        model,
        "BranchLeftWall",
        Vector3.new(2, 14, 16),
        CFrame.new(-8, 7, -7),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "BranchRightWall",
        Vector3.new(2, 14, 16),
        CFrame.new(8, 7, -7),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "BranchCeiling",
        Vector3.new(18, 2, 16),
        CFrame.new(0, 14, -7),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    local roomFloor =
        criarParte(model, "RoomFloor", Vector3.new(42, 2, 34), CFrame.new(0, 0, -30), floorColor)
    roomFloor.Material = Enum.Material.Slate
    criarParte(
        model,
        "LeftWall",
        Vector3.new(2, 14, 34),
        CFrame.new(-21, 7, -30),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "RightWall",
        Vector3.new(2, 14, 34),
        CFrame.new(21, 7, -30),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "BackWall",
        Vector3.new(42, 14, 2),
        CFrame.new(0, 7, -47),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "FrontWallLeft",
        Vector3.new(14, 14, 2),
        CFrame.new(-14, 7, -13),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "FrontWallRight",
        Vector3.new(14, 14, 2),
        CFrame.new(14, 7, -13),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarParte(
        model,
        "RoomCeiling",
        Vector3.new(44, 2, 36),
        CFrame.new(0, 14, -30),
        Color3.fromRGB(37, 34, 43)
    ).Material =
        Enum.Material.Rock
    criarMarcador(model, "EnemyAnchor", Vector3.new(3, 1, 3), CFrame.new(0, 1.5, -30))
    criarMarcador(model, "LootAnchor", Vector3.new(3, 1, 3), CFrame.new(0, 1.5, -30))
    criarMarcador(model, "RoomBounds", Vector3.new(40, 14, 32), CFrame.new(0, 7, -30))
    criarMarcador(model, "ReturnPoint", Vector3.new(4, 4, 4), CFrame.new(0, 2, 5))
    if variant == 1 then
        for _, x in { -13, 13 } do
            criarParte(
                model,
                `RockPillar{x}`,
                Vector3.new(4, 8, 4),
                CFrame.new(x, 4, -34),
                accentColor
            ).Material =
                Enum.Material.Rock
        end
    elseif variant == 2 then
        for _, z in { -22, -38 } do
            criarParte(
                model,
                `StoneColumn{z}`,
                Vector3.new(3, 10, 3),
                CFrame.new(-14, 5, z),
                accentColor
            ).Material =
                Enum.Material.Slate
            criarParte(
                model,
                `StoneColumnR{z}`,
                Vector3.new(3, 10, 3),
                CFrame.new(14, 5, z),
                accentColor
            ).Material =
                Enum.Material.Slate
        end
    else
        for index, position in
            {
                Vector3.new(-14, 4, -22),
                Vector3.new(14, 4, -22),
                Vector3.new(-14, 4, -39),
                Vector3.new(14, 4, -39),
            }
        do
            adicionarCristal(
                model,
                `RoomCrystal{index}`,
                CFrame.new(position) * CFrame.Angles(0, index, math.rad(35)),
                accentColor,
                2.5,
                24
            )
        end
    end
    if variant ~= 3 then
        local positions = {
            Vector3.new(-18, 6, -18),
            Vector3.new(18, 6, -18),
            Vector3.new(-18, 6, -42),
            Vector3.new(18, 6, -42),
        }
        for index, position in positions do
            adicionarCristal(
                model,
                `RoomCrystal{index}`,
                CFrame.new(position) * CFrame.Angles(0, index, math.rad(35)),
                if index % 2 == 1 then CRYSTAL_BLUE else CRYSTAL_PURPLE,
                2.5,
                24
            )
        end
    end
    model.PrimaryPart = connector
    model.Parent = parent
end

-- Recria uma camada de luzes auxiliares no mundo ou modelo informado para facilitar inspeção da cena em desenvolvimento.
function WorldBuilder.AdicionarIluminacaoTemporaria(worldOverride: Model?): Folder
    local world = worldOverride or Workspace:FindFirstChild("RUM_MVP")
    assert(world and world:IsA("Model"), "RUM: Workspace.RUM_MVP não encontrado")
    local cave = world:FindFirstChild("CaveSector")
    assert(cave and cave:IsA("Model"), "RUM: CaveSector não encontrado")
    local old = cave:FindFirstChild("TemporaryLighting")
    if old then
        assert(
            old:GetAttribute(GENERATED_ATTRIBUTE) == true,
            "RUM: iluminação temporária não gerada"
        )
        old:Destroy()
    end
    local folder = Instance.new("Folder")
    folder.Name = "TemporaryLighting"
    folder:SetAttribute(GENERATED_ATTRIBUTE, true)
    folder.Parent = cave
    local index = 0
    for _, position in
        {
            Vector3.new(-7, 5, 9),
            Vector3.new(7, 2, -8),
            Vector3.new(-7, -5, -25),
            Vector3.new(7, -12, -42),
        }
    do
        index += 1
        adicionarCristal(
            folder,
            `RampCrystal{index}`,
            CFrame.new(position) * CFrame.Angles(0, index, math.rad(40)),
            if index % 2 == 1 then CRYSTAL_BLUE else CRYSTAL_PURPLE,
            2,
            20
        )
    end
    for _, z in { -60, -80, -100, -120, -140, -160, -180, -195 } do
        index += 1
        local x = if index % 2 == 1 then -8 else 8
        adicionarCristal(
            folder,
            `GalleryCrystal{index}`,
            CFrame.new(x, -18, z) * CFrame.Angles(0, index, math.rad(40)),
            if index % 2 == 1 then CRYSTAL_BLUE else CRYSTAL_PURPLE,
            2.2,
            22
        )
    end
    for _, x in { -7, 7 } do
        index += 1
        adicionarCristal(
            folder,
            `EntranceCrystal{index}`,
            CFrame.new(x, 5, 18) * CFrame.Angles(0, index, math.rad(40)),
            if index % 2 == 1 then CRYSTAL_BLUE else CRYSTAL_PURPLE,
            2,
            18
        )
    end
    return folder
end

-- Reconstrói o mundo de desenvolvimento e os catálogos privados, aplicando layout, caverna, bases e expansão visual.
-- A função devolve o modelo RUM_MVP final usado pelos serviços durante a sessão.
function WorldBuilder.Construir(): Model
    garantirCatalogoAnimacoes()
    local oldWorld = Workspace:FindFirstChild("RUM_MVP")
    if oldWorld and oldWorld:IsA("Model") then
        return require(script.Parent.HubRebuild).Aplicar(oldWorld)
    end
    if oldWorld then
        assert(
            oldWorld:GetAttribute(GENERATED_ATTRIBUTE) == true,
            "RUM_MVP não está marcado como gerado; recusando sobrescrever"
        )
        oldWorld:Destroy()
    end
    local world = Instance.new("Model")
    world.Name = "RUM_MVP"
    world:SetAttribute(GENERATED_ATTRIBUTE, true)
    world.Parent = Workspace
    substituirBaseplatePadrao(world)

    local bases = Instance.new("Model")
    bases.Name = "Bases"
    bases.Parent = world
    local radius = 95
    for index = 1, 10 do
        local angle = ((index - 1) / 10) * math.pi * 2
        local position = Vector3.new(math.cos(angle) * radius, 1, math.sin(angle) * radius)
        criarBase(bases, index, CFrame.lookAt(position, Vector3.new(0, 1, 0)))
    end
    criarCavernaFisica(world)

    local content = garantirPasta(ServerStorage, "Content")
    local props = garantirPasta(content, "Props")
    garantirPasta(props, "Bases")
    local caveProps = garantirPasta(props, "Cave")
    local encounterRooms = garantirPasta(caveProps, "EncounterRooms")
    local creatures = garantirPasta(props, "Creatures")
    local treasures = garantirPasta(props, "Treasures")
    local equipment = garantirPasta(props, "Equipment")
    criarModeloSalaEncontro(
        encounterRooms,
        "SmallGrotto",
        Color3.fromRGB(57, 51, 61),
        Color3.fromRGB(88, 80, 91),
        1
    )
    criarModeloSalaEncontro(
        encounterRooms,
        "StoneArena",
        Color3.fromRGB(68, 63, 61),
        Color3.fromRGB(119, 108, 99),
        2
    )
    criarModeloSalaEncontro(
        encounterRooms,
        "CrystalDen",
        Color3.fromRGB(50, 47, 68),
        CRYSTAL_PURPLE,
        3
    )
    criarModeloCriatura(
        creatures,
        "CaveCrawler",
        "Rastejante da Caverna",
        Color3.fromRGB(71, 132, 92),
        0.72
    )
    criarModeloCriatura(
        creatures,
        "StoneBrute",
        "Brutamontes de Pedra",
        Color3.fromRGB(112, 104, 99),
        1
    )
    criarModeloCriatura(
        creatures,
        "CaveGuardian",
        "Guardião da Caverna",
        Color3.fromRGB(100, 55, 138),
        1.25
    )
    criarModeloBau(treasures)
    for _, definition in TreasureDefinitions.ObterTodos() do
        local name = definition.Id
        criarModeloTesouro(treasures, name, definition.Rarity)
    end
    criarModelosEquipamento(equipment)
    WorldBuilder.AdicionarIluminacaoTemporaria(world)
    VisualExpansion.AplicarAoMundo(world)
    return require(script.Parent.HubRebuild).Aplicar(world)
end

return WorldBuilder

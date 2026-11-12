--!strict

local CollectionService = game:GetService("CollectionService")

local Layout = require(script.Parent.HubLayout)

local Cave = {}
local ROCK = Color3.fromRGB(77, 72, 66)
local LIGHT = Color3.fromRGB(88, 81, 72)

-- Gera uma caverna modular nativa na origem recebida, incluindo entrada, rampa, galeria fechada e marcadores funcionais.
function Cave.Construir(origin: CFrame): Model
    local cave = Instance.new("Model")
    cave.Name = "CaveSector"
    cave:SetAttribute("GeneratedByRUM", true)
    cave:SetAttribute("NativeCaveVersion", Layout.Version)
    local gallery = Instance.new("Model")
    gallery.Name, gallery.Parent = "MainGallery", cave

    -- Cria uma peça no espaço local da caverna com material rochoso e colisão definida pelo chamador.
    local function criarPeca(
        parent: Instance,
        name: string,
        size: Vector3,
        cf: CFrame,
        color: Color3,
        solid: boolean?,
        wedge: boolean?
    ): BasePart
        local p = if wedge then Instance.new("WedgePart") else Instance.new("Part")
        p.Name, p.Size, p.CFrame = name, size, origin * cf
        p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, solid == true, solid == true, false
        p.Color, p.Material = color, Enum.Material.Rock
        p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
        p.Parent = parent
        return p
    end
    -- A casca contínua concentra a colisão; peças ornamentais nunca interferem no percurso do jogador.
    local start, finish = Vector3.new(0, -1, 16), Vector3.new(0, -25, -50)
    local ramp = CFrame.lookAt((start + finish) / 2, finish)
    local length = (finish - start).Magnitude + 2
    criarPeca(cave, "EntranceRamp", Vector3.new(24, 2, length), ramp, LIGHT, true).Material =
        Enum.Material.Slate
    criarPeca(cave, "EntranceThreshold", Vector3.new(28, 2, 8), CFrame.new(0, -1, 20), LIGHT, true).Material =
        Enum.Material.Slate
    for _, side in { -1, 1 } do
        criarPeca(
            cave,
            "RampWall" .. side,
            Vector3.new(3, 19, length + 4),
            ramp * CFrame.new(side * 13.5, 8, 0),
            ROCK,
            true
        )
    end
    criarPeca(
        cave,
        "RampCeiling",
        Vector3.new(30, 3, length + 4),
        ramp * CFrame.new(0, 18, 0),
        ROCK,
        true
    )
    -- A cobertura horizontal encontra o terreno sem atravessar o corredor transitável em declive.
    criarPeca(cave, "RearSeal", Vector3.new(34, 3, 28), CFrame.new(0, -1.5, -48), ROCK, true)
    criarPeca(cave, "GalleryFloor", Vector3.new(34, 2, 224), CFrame.new(0, -25, -156), LIGHT, true).Parent =
        gallery
    criarPeca(
        gallery,
        "GalleryCeiling",
        Vector3.new(40, 3, 224),
        CFrame.new(0, -5.5, -156),
        ROCK,
        true
    )
    criarPeca(
        gallery,
        "GalleryBackWall",
        Vector3.new(40, 22, 4),
        CFrame.new(0, -15, -268),
        ROCK,
        true
    )
    for _, spec in
        {
            { -18, -44, -78 },
            { -18, -92, -158 },
            { -18, -172, -270 },
            { 18, -44, -118 },
            {
                18,
                -132,
                -270,
            },
        }
    do
        criarPeca(
            gallery,
            "GalleryWall",
            Vector3.new(4, 22, math.abs(spec[3] - spec[2])),
            CFrame.new(spec[1], -15, (spec[2] + spec[3]) / 2),
            ROCK,
            true
        )
    end
    for index, pos in Layout.SocketPositions do
        local socket = criarPeca(
            gallery,
            string.format("EncounterSocket_%02d", index),
            Vector3.new(3, 3, 3),
            CFrame.lookAt(pos, pos + Vector3.new(math.sign(pos.X), 0, 0)),
            ROCK
        )
        socket.Transparency = 1
        socket:SetAttribute("SocketId", string.format("Encounter_%02d", index))
        socket:SetAttribute("Level", 1)
        CollectionService:AddTag(socket, "EncounterSocket")
        criarPeca(
            gallery,
            "DoorLintel",
            Vector3.new(4, 5, 14),
            CFrame.new(math.sign(pos.X) * 18, -6.5, pos.Z),
            LIGHT,
            true
        )
    end
    local extraction =
        criarPeca(cave, "CaveExtractionZone", Vector3.new(28, 12, 5), CFrame.new(0, 5, 18), ROCK)
    extraction.Transparency, extraction.CanTouch = 1, true
    CollectionService:AddTag(extraction, "CaveExtractionZone")
    cave.WorldPivot = origin
    require(script.Parent.CaveDetailing).Aplicar(cave)
    return cave
end

return Cave

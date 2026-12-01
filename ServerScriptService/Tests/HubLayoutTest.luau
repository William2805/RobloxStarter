--!strict

local CollectionService = game:GetService("CollectionService")

local Layout = require(game.ServerScriptService.Dev.HubLayout)
local DungeonConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DungeonConfig)

-- Valida o hub em U, o pátio livre, a caverna fechada, as tags funcionais e os limites de peças e luzes.

-- Orçamento da caverna. Subido de 1800/64 para 3200/220 por pedido do usuário: mais detalhe
-- nas galerias e luzes com origem (PointLight com Range <= 26 e sem sombras). O teste segue
-- como guarda contra explosão de peças e luzes, não como meta de quantidade.
local CAVE_VISUAL_BUDGET = 3200
local CAVE_LIGHT_BUDGET = 220

return function()
    -- A zona de extração pode ser criada pelo bootstrap; aguarda a inicialização
    -- antes de validar o contrato do mapa, sem depender da ordem dos Scripts.
    local prazoInicializacao = os.clock() + 15
    while not game:GetAttribute("RUM_Ready") and os.clock() < prazoInicializacao do
        task.wait(0.1)
    end
    assert(
        game:GetAttribute("RUM_Ready"),
        "Bootstrap não concluiu a inicialização em 15 segundos"
    )
    local world = workspace:FindFirstChild("RUM_MVP")
    assert(
        world and world:IsA("Model") and world:GetAttribute("HubLayoutVersion") == Layout.Version,
        "Native hub missing"
    )
    local origin = Layout.ResolverOrigem(world)
    local cave = world:FindFirstChild("CaveSector") :: Model
    local bases = world:FindFirstChild("Bases") :: Model
    assert(cave and bases)

    -- Conta apenas instâncias etiquetadas que continuam no Workspace, excluindo backups mantidos no ServerStorage.
    local function contarComEtiqueta(tag: string): number
        local count = 0
        for _, p in CollectionService:GetTagged(tag) do
            if p:IsDescendantOf(workspace) then
                count += 1
            end
        end
        return count
    end
    -- EncounterSocket é dinâmico: ActiveEncounters é o mínimo exigido pelo DungeonService.
    assert(
        contarComEtiqueta("BaseSlot") == 10
            and contarComEtiqueta("EncounterSocket") >= DungeonConfig.ActiveEncounters
            and contarComEtiqueta("CaveExtractionZone") == 1,
        "Gameplay tag counts changed"
    )
    local rectangles = {}
    local ids = {}
    for _, base in bases:GetChildren() do
        assert(base:IsA("Model"))
        local id = base:GetAttribute("BaseSlotId")
        assert(typeof(id) == "number" and not ids[id], "Duplicate base")
        ids[id] = true
        local floorPart = base:FindFirstChild("Floor") :: BasePart
        local localFrame = origin:ToObjectSpace(floorPart.CFrame)
        local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
        for _, x in { -1, 1 } do
            for _, z in { -1, 1 } do
                local p = localFrame
                    * Vector3.new(x * floorPart.Size.X / 2, 0, z * floorPart.Size.Z / 2)
                minX, maxX, minZ, maxZ =
                    math.min(minX, p.X),
                    math.max(maxX, p.X),
                    math.min(minZ, p.Z),
                    math.max(maxZ, p.Z)
            end
        end
        assert(
            maxX <= -50 or minX >= 50 or maxZ <= -50 or minZ >= 50,
            "Base obstructs reserved courtyard"
        )
        for _, r in rectangles do
            assert(maxX <= r[1] or minX >= r[2] or maxZ <= r[3] or minZ >= r[4], "Base overlap")
        end
        table.insert(rectangles, { minX, maxX, minZ, maxZ })
        local spawn = base:FindFirstChild("OwnerSpawn") :: BasePart
        assert(
            spawn
                and base:FindFirstChild("Pedestals")
                and base:FindFirstChild("SafeZone")
                and base:FindFirstChild("WorkshopPad"),
            "Base contract incomplete"
        )
        local outward = (spawn.Position - floorPart.Position).Unit
        local inward = (origin.Position - floorPart.Position).Unit
        assert(outward:Dot(inward) > 0.5, "Base entrance faces away from hub")
    end
    local extraction = cave:FindFirstChild("CaveExtractionZone") :: BasePart
    assert(origin:PointToObjectSpace(extraction.Position).Z < -100, "Cave is not behind the hub")
    local visuals, lights = 0, 0
    for _, p in cave:GetDescendants() do
        if p:IsA("LuaSourceContainer") then
            error("Adereço da mina contém código executável")
        end
        if p:IsA("BasePart") and p.Transparency < 1 then
            visuals += 1
        end
        if p:IsA("PointLight") then
            lights += 1
            assert(p.Range <= 26 and not p.Shadows)
        end
    end
    assert(
        visuals <= CAVE_VISUAL_BUDGET and lights <= CAVE_LIGHT_BUDGET,
        "Cave visual budget exceeded"
    )
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { cave, world.SurfaceGround }
    params.RespectCanCollide = true
    local caveFrame = origin * Layout.CaveOffset
    for _, z in { 18, 0, -20, -40, -60, -90, -130, -170, -220, -260 } do
        local y = if z >= 16 then 3 elseif z > -50 then 3 + (z - 16) * 24 / 66 else -21
        local p = caveFrame * Vector3.new(0, y, z)
        assert(workspace:Raycast(p, -origin.UpVector * 10, params), "Missing route floor")
        if z < 10 then
            assert(workspace:Raycast(p, origin.UpVector * 30, params), "Missing roof")
        end
    end
    for _, z in { -50, -35, -20, 0 } do
        assert(
            workspace:Raycast(caveFrame * Vector3.new(0, 35, z), -origin.UpVector * 45, params),
            "Open rear trench"
        )
    end
    assert(cave:FindFirstChild("MinaAbandonada"), "Expansão da mina ausente")
    for _, pos in Layout.SocketPositions do
        local p = caveFrame * (pos + Vector3.new(-math.sign(pos.X) * 5, 4, 0))
        assert(
            not workspace:Raycast(
                p,
                caveFrame:VectorToWorldSpace(Vector3.new(math.sign(pos.X) * 10, 0, 0)),
                params
            ),
            "Encounter doorway blocked"
        )
    end
end

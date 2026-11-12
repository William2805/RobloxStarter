--!strict

local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Layout = require(script.Parent.HubLayout)
local NativeCave = require(script.Parent.NativeCave)

local Rebuild = {}

-- Reutiliza ou cria uma pasta nomeada para organizar as versões arquivadas da construção anterior.
local function obterOuCriarPasta(parent: Instance, name: string): Folder
    local found = parent:FindFirstChild(name)
    if found then
        assert(found:IsA("Folder"))
        return found
    end
    local value = Instance.new("Folder")
    value.Name, value.Parent = name, parent
    return value
end

-- Reconstrói caverna e layout do hub a partir de uma origem local, preservando bases funcionais e arquivando a versão anterior.
function Rebuild.Aplicar(world: Model): Model
    assert(world:GetAttribute("GeneratedByRUM") == true, "Expected generated RUM world")
    local origin = Layout.ResolverOrigem(world)
    local bases = world:FindFirstChild("Bases")
    assert(bases and bases:IsA("Model"), "Bases missing")
    local slots: { [number]: Model } = {}
    for _, base in bases:GetChildren() do
        if base:IsA("Model") then
            local id = base:GetAttribute("BaseSlotId")
            assert(
                typeof(id) == "number" and id >= 1 and id <= 10 and not slots[id],
                "Invalid base ID"
            )
            assert(
                base:FindFirstChild("Floor") and base.Floor:IsA("BasePart"),
                "Base floor missing"
            )
            slots[id] = base
        end
    end
    for id = 1, 10 do
        assert(slots[id], "Missing base")
    end
    -- Constrói a substituição antes de alterar a cena atual, mantendo o mundo intacto caso a geração falhe.
    local replacement = NativeCave.Construir(origin * Layout.CaveOffset)
    local backup =
        obterOuCriarPasta(obterOuCriarPasta(ServerStorage, "CaveRemakeOriginals"), "BlenderCaveV1")

    -- Move uma instância legada para o backup, desativa seus efeitos e remove tags que interfeririam nas consultas de gameplay.
    local function arquivar(value: Instance)
        value:SetAttribute("OriginalParent", value.Parent and value.Parent:GetFullName() or "")
        value:SetAttribute("ArchiveReason", "Replaced by native arcane cave and U hub")
        -- CollectionService também retorna tags de objetos no ServerStorage; por isso backups não podem conservar tags funcionais.
        local all = value:GetDescendants()
        table.insert(all, value)
        for _, child in all do
            local tags = CollectionService:GetTags(child)
            if #tags > 0 then
                child:SetAttribute("ArchivedTags", table.concat(tags, ","))
            end
            for _, tag in tags do
                CollectionService:RemoveTag(child, tag)
            end
        end
        value.Parent = backup
    end
    local old = world:FindFirstChild("CaveSector")
    if old then
        if old:GetAttribute("NativeCaveVersion") then
            old:Destroy()
        else
            local imported = old:FindFirstChild("CaveRemake")
            if imported then
                arquivar(imported)
            end
            arquivar(old)
        end
    end
    local content = ServerStorage:FindFirstChild("Content")
    local props = content and content:FindFirstChild("Props")
    local caveProps = props and props:FindFirstChild("Cave")
    local template = caveProps and caveProps:FindFirstChild("CaveRemakeGeometry")
    if template then
        arquivar(template)
    end
    for _, child in workspace:GetChildren() do
        if child.Name == "EntranceLayeredRock_4" and child:IsA("BasePart") then
            local p = origin:PointToObjectSpace(child.Position)
            if math.abs(p.X) < 35 and p.Z > -65 and p.Z < 30 and p.Y > -30 and p.Y < 10 then
                arquivar(child)
            end
        end
    end
    local ground = world:FindFirstChild("SurfaceGround")
    if ground then
        if ground:GetAttribute("HubLayoutVersion") then
            ground:Destroy()
        else
            arquivar(ground)
        end
    end
    local surface = Instance.new("Model")
    surface.Name, surface.Parent = "SurfaceGround", world
    surface:SetAttribute("HubLayoutVersion", Layout.Version)

    -- Cria uma laje de preenchimento somente quando o retângulo possui dimensões positivas, mantendo livre o pátio reservado.
    local function criarLaje(name: string, x0: number, x1: number, z0: number, z1: number)
        local p = Instance.new("Part")
        p.Name, p.Size = name, Vector3.new(x1 - x0, 4, z1 - z0)
        p.CFrame = origin * CFrame.new((x0 + x1) / 2, -2, (z0 + z1) / 2)
        p.Anchored, p.Material, p.Color = true, Enum.Material.Grass, Color3.fromRGB(75, 151, 75)
        p.TopSurface, p.BottomSurface, p.Parent =
            Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, surface
        local safe = p:Clone()
        safe.Name, safe.Size = name .. "SafeZone", Vector3.new(p.Size.X, 30, p.Size.Z)
        safe.CFrame = origin * CFrame.new((x0 + x1) / 2, 15, (z0 + z1) / 2)
        safe.Transparency, safe.CanCollide, safe.CanTouch, safe.CanQuery = 1, false, false, false
        safe.Parent = surface
        CollectionService:AddTag(safe, "SafeZone")
    end
    local mouthZ = Layout.CaveOffset.Z
    criarLaje("GroundLeft", -1024, -17, -1024, 1024)
    criarLaje("GroundRight", 17, 1024, -1024, 1024)
    criarLaje("GroundFront", -17, 17, mouthZ + 20, 1024)
    criarLaje("GroundBack", -17, 17, -1024, mouthZ - 62)
    for id, frame in Layout.ObterReferenciaisBases() do
        local base = slots[id]
        local floorPart = base.Floor :: BasePart
        base:PivotTo(origin * frame * floorPart.CFrame:Inverse() * base:GetPivot())
    end
    replacement.Parent = world
    world:SetAttribute("HubOrigin", origin)
    world:SetAttribute("HubBuiltPivot", world:GetPivot())
    world:SetAttribute("HubLayoutVersion", Layout.Version)
    if ServerStorage.Content.Props.Cave:FindFirstChild("AderecosMina") then
        require(script.Parent.ExpansaoMina).Aplicar(world)
    end
    if ServerStorage.Content.Props.Cave:FindFirstChild("KitBlenderMina") then
        require(script.Parent.DiversidadeMina).Aplicar(world)
    end
    return world
end

return Rebuild

--!strict

local ServerStorage = game:GetService("ServerStorage")

local CaveRemake = {}

-- Retorna uma pasta existente ou cria o contêiner solicitado para organizar backups e geometria gerada.
local function obterOuCriarPasta(parent: Instance, name: string): Folder
    local existing = parent:FindFirstChild(name)
    if existing and existing:IsA("Folder") then
        return existing
    end
    local result = Instance.new("Folder")
    result.Name = name
    result.Parent = parent
    return result
end

-- Identifica peças decorativas legadas da galeria pelos nomes usados na versão importada.
local function ehDecoracaoGaleria(instance: Instance): boolean
    if instance:IsA("BasePart") then
        return instance.Position.Z <= -45
    end
    if instance:IsA("Model") and instance:FindFirstChildWhichIsA("BasePart", true) then
        local bounds = instance:GetBoundingBox()
        return bounds.Position.Z <= -45
    end
    return false
end

-- Valida a importação Blender, arquiva a caverna substituída e instala a geometria de remake quando seus MeshParts são utilizáveis.
function CaveRemake.Aplicar(world: Model)
    local content = ServerStorage:FindFirstChild("Content")
    local props = content and content:FindFirstChild("Props")
    local caveProps = props and props:FindFirstChild("Cave")
    local template = caveProps and caveProps:FindFirstChild("CaveRemakeGeometry")
    if not template or not template:IsA("Model") then
        return
    end
    -- Objetos de malha provisórios do modo Edit não sobrevivem à replicação; somente imports com MeshId publicado são aceitos.
    local meshCount = 0
    for _, instance in template:GetDescendants() do
        if instance:IsA("MeshPart") then
            if instance.MeshId == "" then
                warn("[RUM] CaveRemake: importe o FBX antes de aplicar; malha sem asset publicado")
                return
            end
            meshCount += 1
        end
    end
    if meshCount == 0 then
        return
    end
    local cave = world:FindFirstChild("CaveSector")
    local gallery = cave and cave:FindFirstChild("MainGallery")
    local floorPart = gallery and gallery:FindFirstChild("GalleryFloor")
    if not cave or not gallery or not floorPart or not floorPart:IsA("BasePart") then
        return
    end

    -- Mantém os originais recuperáveis sem deixar iluminação ou colisão legada ativa no Workspace.
    local backup = obterOuCriarPasta(ServerStorage, "CaveRemakeOriginals")

    -- Move a instância para o backup e registra categoria, origem e motivo da substituição em atributos.
    local function arquivar(instance: Instance, category: string)
        instance:SetAttribute(
            "CaveRemakeOriginalParent",
            instance.Parent and instance.Parent:GetFullName() or ""
        )
        instance.Parent = obterOuCriarPasta(backup, category)
    end
    local topY = floorPart.Position.Y + floorPart.Size.Y / 2
    -- A cena original mantinha alguns props legados da caverna soltos fora do modelo RUM_MVP.
    for _, instance in world.Parent:GetChildren() do
        if
            instance:IsA("Model")
            and instance ~= world
            and (
                instance.Name == "Cristais"
                or instance.Name == "Classic Rock"
                or instance.Name == "Studded Rock"
                or instance.Name == "Model"
            )
        then
            local cf, size = instance:GetBoundingBox()
            local p = cf.Position
            if
                math.abs(p.X) < 32
                and p.Z < -45
                and p.Z > -281
                and p.Y > topY - 5
                and p.Y < topY + 22
                and size.Magnitude < 30
            then
                arquivar(instance, "LooseWorkspaceProps")
            end
        end
    end
    if floorPart:GetAttribute("CaveRemakeOriginalMaterial") == nil then
        floorPart:SetAttribute("CaveRemakeOriginalMaterial", floorPart.Material.Name)
        floorPart:SetAttribute("CaveRemakeOriginalColor", floorPart.Color)
    end
    local finishedFloor = template:FindFirstChild("Floor_Main", true)
    if finishedFloor and finishedFloor:IsA("BasePart") then
        floorPart.Material = finishedFloor.Material
        floorPart.Color = finishedFloor.Color
    else
        floorPart.Material = Enum.Material.SmoothPlastic
        floorPart.Color = Color3.new(0.28, 0.30, 0.32)
    end
    local ceiling = gallery:FindFirstChild("GalleryCeiling")
    if ceiling then
        arquivar(ceiling, "MainGallery")
    end
    for _, wall in gallery:GetChildren() do
        if
            wall:IsA("BasePart")
            and (
                string.find(wall.Name, "GalleryWall_", 1, true) == 1
                or wall.Name == "GalleryBackWall"
            )
        then
            if wall:GetAttribute("CaveRemakeOriginalTransparency") == nil then
                wall:SetAttribute("CaveRemakeOriginalTransparency", wall.Transparency)
            end
            wall.Transparency = 1
            if wall.Position.Z < -200 then
                if wall:GetAttribute("CaveRemakeOriginalCanCollide") == nil then
                    wall:SetAttribute("CaveRemakeOriginalCanCollide", wall.CanCollide)
                end
                wall.CanCollide = false
            end
        end
    end
    for _, category in { "VisualUpgrade", "TemporaryLighting" } do
        local source = cave:FindFirstChild(category)
        if source then
            for _, child in source:GetChildren() do
                if ehDecoracaoGaleria(child) then
                    arquivar(child, category)
                end
            end
        end
    end

    local installed = cave:FindFirstChild("CaveRemake")
    if not installed then
        local clone = template:Clone()
        clone.Name = "CaveRemake"
        clone:SetAttribute("GeneratedBy", "CaveRemakeV1")
        clone:PivotTo(CFrame.new(0, floorPart.Position.Y + floorPart.Size.Y / 2, 0))
        for _, descendant in clone:GetDescendants() do
            if descendant:IsA("BasePart") then
                descendant.Anchored = true
                descendant.CanTouch = false
                local solid = string.find(descendant.Name, "Floor_", 1, true) == 1
                    or string.find(descendant.Name, "Spire_", 1, true) == 1
                    or string.find(descendant.Name, "Collider_", 1, true) == 1
                local solidOverride = descendant:GetAttribute("CaveRemakeSolid")
                if typeof(solidOverride) == "boolean" then
                    solid = solidOverride
                end
                descendant.CanCollide = solid
                local queryOverride = descendant:GetAttribute("CaveRemakeCanQuery")
                descendant.CanQuery = if typeof(queryOverride) == "boolean"
                    then queryOverride
                    else solid
            end
        end
        clone.Parent = cave
    elseif installed:IsA("Model") and installed:GetAttribute("GeneratedBy") == "CaveRemakeV1" then
        installed:PivotTo(CFrame.new(0, floorPart.Position.Y + floorPart.Size.Y / 2, 0))
    end
end

return CaveRemake

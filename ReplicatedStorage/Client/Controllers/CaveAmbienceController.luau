--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Controller = {}
local started = false
local connections: { RBXScriptConnection } = {}

-- Desconecta o acompanhamento local e permite iniciar novamente.
function Controller.Parar()
    for _, connection in connections do
        connection:Disconnect()
    end
    table.clear(connections)
    started = false
end

-- Inicia uma única vez o acompanhamento local das runas reativas e sua atualização visual por proximidade.
-- Luz, partículas e cor são interpoladas no cliente, sem comunicar posição ou efeitos ao servidor.
function Controller.Iniciar()
    if started then
        return
    end
    started = true
    local entries: { [BasePart]: any } = {}

    -- Registra uma runa e suas peças decorativas, preservando a cor original usada na interpolação de brilho.
    local function adicionar(instance: Instance)
        if not instance:IsA("BasePart") or entries[instance] then
            return
        end
        local strokes = { instance }
        for _, child in instance:GetDescendants() do
            if child:IsA("BasePart") then
                table.insert(strokes, child)
            end
        end
        entries[instance] = {
            amount = 0,
            color = instance.Color,
            strokes = strokes,
            light = instance:FindFirstChildOfClass("PointLight"),
            particles = instance:FindFirstChildOfClass("ParticleEmitter"),
        }
    end
    for _, instance in CollectionService:GetTagged("ReactiveCaveRune") do
        adicionar(instance)
    end
    table.insert(
        connections,
        CollectionService:GetInstanceAddedSignal("ReactiveCaveRune"):Connect(adicionar)
    )
    table.insert(
        connections,
        CollectionService:GetInstanceRemovedSignal("ReactiveCaveRune"):Connect(function(instance)
            entries[instance :: BasePart] = nil
        end)
    )
    local elapsed = 0
    table.insert(connections, RunService.Heartbeat:Connect(function(dt)
        elapsed += dt
        if elapsed < 0.1 then
            return
        end
        local smoothing = 1 - math.exp(-elapsed * 4)
        elapsed = 0
        local character = Players.LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        for anchor, entry in entries do
            local distance = if root
                    and root:IsA("BasePart")
                    and anchor:IsDescendantOf(workspace)
                then (root.Position - anchor.Position).Magnitude
                else math.huge
            local radius = tonumber(anchor:GetAttribute("ReactionRadius")) or 26
            local target = math.clamp(1 - distance / math.max(radius, 1), 0, 1)
            entry.amount += (target - entry.amount) * smoothing
            local amount = entry.amount
            local idle = tonumber(anchor:GetAttribute("IdleBrightness")) or 0.35
            local active = tonumber(anchor:GetAttribute("ActiveBrightness")) or 1.8
            if entry.light then
                entry.light.Brightness = idle + (active - idle) * amount
            end
            if entry.particles then
                entry.particles.Rate = if distance < radius then 3 * amount else 0
                entry.particles.LightEmission = 0.4 + 0.5 * amount
            end
            for _, stroke in entry.strokes do
                stroke.Color = entry.color:Lerp(Color3.new(1, 1, 1), amount * 0.32)
            end
        end
    end))
end

return Controller

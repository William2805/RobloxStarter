--!strict

-- Todas as posições são relativas à superfície do hub, inclusive quando o Place inteiro é transladado ou rotacionado.
local Layout = {}
Layout.Version = 2
Layout.CaveOffset = CFrame.new(0, 0, -146) -- entrance lip is at local Z=16
Layout.CourtyardSize = Vector3.new(100, 0, 100)
Layout.SocketPositions =
    { Vector3.new(-17, -25, -85), Vector3.new(17, -25, -125), Vector3.new(-17, -25, -165) }

-- Gera os dez CFrames das bases em U e orienta suas entradas para o pátio central.
function Layout.ObterReferenciaisBases(): { CFrame }
    local frames = {}
    for _, x in { -92, 92 } do
        for _, z in { -90, -38, 14, 66 } do
            local p = Vector3.new(x, 1, z)
            -- A entrada e o spawn do modelo de base existente ficam no eixo local +Z.
            table.insert(frames, CFrame.lookAt(p, p + Vector3.new(math.sign(x), 0, 0)))
        end
    end
    for _, x in { -30, 30 } do
        table.insert(frames, CFrame.new(x, 1, 114) * CFrame.Angles(0, math.pi, 0))
    end
    return frames
end

-- Usa o pivô de RUM_MVP como origem do contrato de layout e recorre ao CFrame global quando o modelo não está disponível.
function Layout.ResolverOrigem(world: Model): CFrame
    local saved = world:GetAttribute("HubOrigin")
    local built = world:GetAttribute("HubBuiltPivot")
    if typeof(saved) == "CFrame" and typeof(built) == "CFrame" then
        return world:GetPivot() * built:Inverse() * saved
    end
    local ground = world:FindFirstChild("SurfaceGround")
    local front = ground and ground:FindFirstChild("GroundFront")
    if front and front:IsA("BasePart") then
        return front.CFrame * CFrame.new(0, front.Size.Y / 2, -522)
    end
    return CFrame.new()
end

return table.freeze(Layout)

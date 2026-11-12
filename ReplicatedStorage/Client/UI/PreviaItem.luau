--!strict

local Previa = {}

function Previa.Criar(pai: Instance, modelo: Model, posicao: UDim2, tamanho: UDim2): ViewportFrame
    local janela = Instance.new("ViewportFrame")
    janela.Name = "Previa"
    janela.Position = posicao
    janela.Size = tamanho
    janela.BackgroundTransparency = 1
    janela.Ambient = Color3.fromRGB(210, 205, 190)
    janela.LightColor = Color3.fromRGB(255, 241, 213)
    janela.LightDirection = Vector3.new(-1, -1, -1)
    janela.Parent = pai
    local mundo = Instance.new("WorldModel")
    mundo.Parent = janela
    local copia = modelo:Clone()
    copia.Parent = mundo
    local quadro, dimensoes = copia:GetBoundingBox()
    local orientacao = if dimensoes.Z > dimensoes.X
        then CFrame.Angles(0, math.pi / 2, 0)
        else CFrame.identity
    if dimensoes.X > dimensoes.Y and dimensoes.X > dimensoes.Z then
        orientacao = CFrame.Angles(0, 0, math.pi / 2)
    elseif dimensoes.Z > dimensoes.Y then
        orientacao = CFrame.Angles(math.pi / 2, 0, 0)
    end
    copia:PivotTo(orientacao * quadro:Inverse() * copia:GetPivot())
    local centro, tamanhoFinal = copia:GetBoundingBox()
    local camera = Instance.new("Camera")
    camera.FieldOfView = 32
    camera.Parent = janela
    janela.CurrentCamera = camera

    local function enquadrar()
        local proporcao = math.max(0.15, janela.AbsoluteSize.X / math.max(1, janela.AbsoluteSize.Y))
        local distancia = math.max(tamanhoFinal.Y, tamanhoFinal.X / proporcao)
            / (2 * math.tan(math.rad(16)))
        camera.CFrame = CFrame.lookAt(
            centro.Position + Vector3.new(0, 0, distancia * 1.15 + tamanhoFinal.Z / 2),
            centro.Position
        )
    end

    janela:GetPropertyChangedSignal("AbsoluteSize"):Connect(enquadrar)
    enquadrar()
    return janela
end

return Previa

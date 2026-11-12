--!strict

local Posicionador = {}

function Posicionador.ObterQuadroNascimento(modelo: Model, origem: BasePart, sala: Model): CFrame
    local raiz = modelo:FindFirstChild("HumanoidRootPart") :: BasePart
    local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
    assert(raiz and humanoide, "Inimigo sem raiz ou Humanoid")
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { sala }
    parametros.RespectCanCollide = true
    local contato = workspace:Raycast(
        origem.Position + Vector3.new(0, 12, 0),
        Vector3.new(0, -40, 0),
        parametros
    )
    assert(contato and contato.Normal.Y > 0.8, "Nascimento do inimigo sem piso seguro")
    local altura = raiz.Size.Y / 2 + humanoide.HipHeight
    local perna = modelo:FindFirstChild("Left Leg")
    if humanoide.RigType == Enum.HumanoidRigType.R6 and perna and perna:IsA("BasePart") then
        altura += perna.Size.Y
    end
    local quadroRaiz = CFrame.new(contato.Position + Vector3.new(0, altura + 0.05, 0))
        * origem.CFrame.Rotation
    return quadroRaiz * raiz.CFrame:ToObjectSpace(modelo:GetPivot())
end

function Posicionador.DistanciaHorizontal(origem: Vector3, destino: Vector3): number
    return ((destino - origem) * Vector3.new(1, 0, 1)).Magnitude
end

return Posicionador

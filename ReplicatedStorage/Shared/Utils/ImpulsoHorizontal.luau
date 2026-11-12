--!strict

local ImpulsoHorizontal = {}

function ImpulsoHorizontal.Criar(
    raiz: BasePart,
    velocidade: Vector3,
    nome: string,
    forca: number
): (LinearVelocity, Attachment)
    local apoio = Instance.new("Attachment")
    apoio.Name = "Apoio" .. nome
    apoio.Parent = raiz
    local impulso = Instance.new("LinearVelocity")
    impulso.Name = nome
    impulso.Attachment0 = apoio
    impulso.RelativeTo = Enum.ActuatorRelativeTo.World
    impulso.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
    impulso.PrimaryTangentAxis = Vector3.xAxis
    impulso.SecondaryTangentAxis = Vector3.zAxis
    impulso.ForceLimitsEnabled = true
    impulso.ForceLimitMode = Enum.ForceLimitMode.PerAxis
    impulso.MaxPlanarAxesForce = Vector2.new(forca, forca)
    impulso.PlaneVelocity = Vector2.new(velocidade.X, velocidade.Z)
    impulso.Parent = raiz
    return impulso, apoio
end

return ImpulsoHorizontal

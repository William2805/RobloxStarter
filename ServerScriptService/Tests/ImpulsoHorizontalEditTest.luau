--!strict

local Impulsos = require(game:GetService("ReplicatedStorage").Shared.Utils.ImpulsoHorizontal)

return function()
    local raiz = Instance.new("Part")
    local sucesso, erro = pcall(function()
        local impulso, apoio =
            Impulsos.Criar(raiz, Vector3.new(120, 99, -20), "TesteImpulso", 80000)
        assert(impulso.Attachment0 == apoio and apoio.Parent == raiz)
        assert(impulso.VelocityConstraintMode == Enum.VelocityConstraintMode.Plane)
        assert(
            impulso.PlaneVelocity == Vector2.new(120, -20),
            "Impulso horizontal nao interfere em gravidade ou salto"
        )
        assert(
            impulso.ForceLimitsEnabled and impulso.MaxPlanarAxesForce == Vector2.new(80000, 80000)
        )
        assert(raiz.CFrame == CFrame.identity, "Criar impulso nao teleporta o personagem")
    end)
    raiz:Destroy()
    assert(sucesso, erro)
end

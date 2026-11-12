--!strict

local Cooldown = require(game:GetService("ReplicatedStorage").Shared.Utils.Cooldown)

-- Confirma o comportamento do cooldown antes do primeiro uso, durante a espera e exatamente no limite de liberação.

return function()
    assert(Cooldown.estaDisponivel(nil, 10, 4), "primeiro uso deve estar liberado")
    assert(not Cooldown.estaDisponivel(10, 13.99, 4), "cooldown deve bloquear antes do limite")
    assert(Cooldown.estaDisponivel(10, 14, 4), "cooldown deve liberar exatamente no limite")
end

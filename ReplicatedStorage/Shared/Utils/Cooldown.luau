--!strict

local Cooldown = {}

-- Informa se nunca houve uso ou se já decorreu ao menos a duração não negativa desde o último uso.
function Cooldown.estaDisponivel(lastUsedAt: number?, now: number, duration: number): boolean
    return lastUsedAt == nil or now - lastUsedAt >= math.max(0, duration)
end

return table.freeze(Cooldown)

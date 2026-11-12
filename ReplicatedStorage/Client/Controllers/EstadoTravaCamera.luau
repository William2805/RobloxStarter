--!strict

-- Estado exclusivamente local; nunca autoriza acoes de combate no servidor.
local Estado = {}
local personagemAtual: Model? = nil

function Estado.DefinirPersonagem(personagem: Model?)
    personagemAtual = personagem
end

function Estado.Prioriza(personagem: Model): boolean
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    return personagemAtual == personagem
        and humanoide ~= nil
        and humanoide.Health > 0
        and not humanoide.PlatformStand
        and not personagem:GetAttribute("Ragdoll")
end

return Estado

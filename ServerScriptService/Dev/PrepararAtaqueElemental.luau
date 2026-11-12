--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")

local Preparador = {}

function Preparador.Aplicar(): Instance
    local pasta = Armazenamento:FindFirstChild("EfeitosCombateKit")
    if not pasta then
        pasta = Instance.new("Folder")
        pasta.Name = "EfeitosCombateKit"
        pasta.Parent = Armazenamento
    end

    local existente = pasta:FindFirstChild("AtaqueElemental")
    if existente then
        assert(
            existente:FindFirstChildWhichIsA("ParticleEmitter", true),
            "Efeito de ataque sem emissor"
        )
        return existente
    end

    local origem = Mundo:FindFirstChild("ataque")
    assert(origem and origem:IsA("BasePart"), "Mostruário Workspace.ataque ausente")
    assert(origem:FindFirstChildWhichIsA("ParticleEmitter", true), "Efeito escolhido sem emissor")

    local copia = origem:Clone()
    copia.Name = "AtaqueElemental"
    copia:SetAttribute("OrigemElemental", "Workspace.ataque")
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            objeto.Enabled = false
        end
    end
    copia.Parent = pasta
    return copia
end

return Preparador

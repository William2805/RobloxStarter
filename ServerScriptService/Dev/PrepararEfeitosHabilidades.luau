--!strict

-- Preparacao explicita em Edit; nunca executada pelo bootstrap do jogo.
local Preparador = {}

local function escalarSequencia(sequencia: NumberSequence, escala: number): NumberSequence
    local chaves = {}
    for _, chave in sequencia.Keypoints do
        table.insert(
            chaves,
            NumberSequenceKeypoint.new(chave.Time, chave.Value * escala, chave.Envelope * escala)
        )
    end
    return NumberSequence.new(chaves)
end

local function sanitizar(copia: Instance)
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("LuaSourceContainer") then
            objeto:Destroy()
        elseif objeto:IsA("ParticleEmitter") or objeto:IsA("Beam") or objeto:IsA("Trail") then
            objeto.Enabled = false
        end
    end
end

local function restaurarEspada(modelo: Model, origem: BasePart)
    local principal = modelo:FindFirstChild("Main") :: BasePart
    assert(principal and principal:IsA("BasePart"), "Espada sem malha principal")
    -- Clonar o conjunto preserva as referencias internas do beam aos attachments.
    local conjunto = origem:Clone()
    sanitizar(conjunto)
    local escala = principal.Size.Y / origem.Size.Y
    for _, objeto in conjunto:GetDescendants() do
        if objeto:IsA("Attachment") then
            objeto.Position *= escala
        elseif objeto:IsA("Beam") then
            objeto.Width0 *= escala
            objeto.Width1 *= escala
        elseif objeto:IsA("ParticleEmitter") then
            objeto.Size = escalarSequencia(objeto.Size, escala)
            objeto.Speed = NumberRange.new(objeto.Speed.Min * escala, objeto.Speed.Max * escala)
            objeto.Acceleration *= escala
        end
    end
    for _, objeto in principal:GetChildren() do
        if
            objeto:IsA("Attachment") and objeto.Name ~= "RUM_GripAttachment"
            or objeto:GetAttribute("EfeitoEspadaOriginal")
        then
            objeto:Destroy()
        end
    end
    for _, objeto in conjunto:GetChildren() do
        if
            objeto:IsA("Attachment")
            or objeto:IsA("ParticleEmitter")
            or objeto:IsA("Beam")
            or objeto:IsA("Trail")
        then
            objeto:SetAttribute("EfeitoEspadaOriginal", true)
            objeto.Parent = principal
        end
    end
    conjunto:Destroy()
end

function Preparador.Aplicar()
    assert(not game:GetService("RunService"):IsRunning(), "Somente em Edit")
    local armazenamento = game:GetService("ReplicatedStorage")
    local kit = armazenamento:WaitForChild("EfeitosCombateKit")
    for nome, fonte in { LaminaVendaval = "Slash-01", RastroVendaval = "Wind-01" } do
        local anterior = kit:FindFirstChild(nome)
        if anterior then
            anterior:Destroy()
        end
        local copia = workspace.Anime[fonte]:Clone()
        sanitizar(copia)
        copia.Name = nome
        copia.Anchored = true
        copia.CanCollide = false
        copia.CanTouch = false
        copia.CanQuery = false
        copia.Transparency = 1
        copia.Parent = kit
    end
    local origem = workspace.Swords.Wooden_Sword.Main
    restaurarEspada(game.ServerStorage.Content.Props.Equipment.StarterSword, origem)
    restaurarEspada(armazenamento.PreviasEspadas.StarterSword, origem)
    return "Vento preparado; efeitos originais restaurados nas duas copias da espada"
end

return Preparador

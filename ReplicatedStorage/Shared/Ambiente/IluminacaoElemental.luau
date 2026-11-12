--!strict

local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoElemental).IluminacaoArena

local Iluminacao = {}

function Iluminacao.AplicarModelo(modelo: Model)
    local raiz = modelo:FindFirstChild("HumanoidRootPart")
    if not raiz or not raiz:IsA("BasePart") then
        return
    end
    local apoio = raiz:FindFirstChild("PreenchimentoVisualElemental") :: Attachment?
    if not apoio then
        apoio = Instance.new("Attachment")
        apoio.Name = "PreenchimentoVisualElemental"
        apoio.Parent = raiz
    end
    apoio.Position = Vector3.new(0, 2.5, -7)
    local luz = apoio:FindFirstChildOfClass("PointLight")
    if not luz then
        luz = Instance.new("PointLight")
        luz.Parent = apoio
    end
    luz.Name = "LuzLegibilidadeElemental"
    luz.Color = Configuracao.CorPreenchimento
    luz.Brightness = Configuracao.BrilhoModelo
    luz.Range = Configuracao.AlcanceModelo
    luz.Shadows = false
end

function Iluminacao.AplicarSala(sala: Model)
    local pasta = sala:FindFirstChild("Iluminacao")
    if not pasta then
        return
    end
    for _, apoio in pasta:GetChildren() do
        local luz = apoio:FindFirstChildOfClass("PointLight")
        if luz and not apoio:GetAttribute("PreenchimentoElemental") then
            local indice = tonumber(apoio.Name:match("(%d+)$")) or 10
            local cristal = indice <= 6
            luz.Color = if cristal then Configuracao.CorCristais else Configuracao.CorPreenchimento
            luz.Brightness = if cristal
                then Configuracao.BrilhoCristais
                else Configuracao.BrilhoPreenchimento
            luz.Range = if cristal
                then Configuracao.AlcanceCristais
                else Configuracao.AlcancePreenchimento
            luz.Shadows = false
        end
    end
    for indice, posicao in { Vector3.new(-10, 10, -126), Vector3.new(10, 10, -145) } do
        local nome = "PreenchimentoElemental_" .. indice
        local apoio = pasta:FindFirstChild(nome) :: Part?
        if not apoio then
            apoio = Instance.new("Part")
            apoio.Name = nome
            apoio.Size = Vector3.one
            apoio.Transparency = 1
            apoio.Anchored = true
            apoio.CanCollide = false
            apoio.CanQuery = false
            apoio.CanTouch = false
            apoio:SetAttribute("PreenchimentoElemental", true)
            apoio.Parent = pasta
        end
        apoio.CFrame = sala:GetPivot() * CFrame.new(posicao)
        local luz = apoio:FindFirstChildOfClass("PointLight")
        if not luz then
            luz = Instance.new("PointLight")
            luz.Parent = apoio
        end
        luz.Name = "PreenchimentoNeutroElemental"
        luz.Color = Configuracao.CorPreenchimento
        luz.Brightness = Configuracao.BrilhoProximo
        luz.Range = Configuracao.AlcanceProximo
        luz.Shadows = false
    end
end

return Iluminacao

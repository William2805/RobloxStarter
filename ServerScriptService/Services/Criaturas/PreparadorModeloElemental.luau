--!strict

local Colecao = game:GetService("CollectionService")

local Preparador = {}

-- Os clipes publicados já estão em studs. Escala residual do FBX os reduziria novamente.
function Preparador.NormalizarEscala(modelo: Model): Model
    if math.abs(modelo:GetScale() - 1) < 0.000001 then
        return modelo
    end
    local normalizado = Instance.new("Model")
    normalizado.Name = modelo.Name
    normalizado.Archivable = modelo.Archivable
    normalizado.ModelStreamingMode = modelo.ModelStreamingMode
    normalizado.LevelOfDetail = modelo.LevelOfDetail
    normalizado.WorldPivot = modelo:GetPivot()
    for nome, valor in modelo:GetAttributes() do
        normalizado:SetAttribute(nome, valor)
    end
    for _, etiqueta in Colecao:GetTags(modelo) do
        Colecao:AddTag(normalizado, etiqueta)
    end
    local raiz = modelo.PrimaryPart
    for _, objeto in modelo:GetChildren() do
        objeto.Parent = normalizado
    end
    normalizado.PrimaryPart = raiz
    normalizado:SetAttribute("EscalaAnteriorFBX", modelo:GetScale())
    normalizado:SetAttribute("EscalaModeloNormalizada", true)
    normalizado.Parent = modelo.Parent
    modelo:Destroy()
    return normalizado
end

return Preparador

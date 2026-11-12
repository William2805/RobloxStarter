--!strict

return function()
    local preparar = require(script.Parent.Parent.Services.Criaturas.PreparadorModeloElemental)
    local modelo = Instance.new("Model")
    modelo.Name = "EspecimeEscala"
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Size = Vector3.new(4, 6, 3)
    raiz.CFrame = CFrame.new(20, 30, 40)
    raiz.Parent = modelo
    modelo.PrimaryPart = raiz
    local osso = Instance.new("Bone")
    osso.CFrame = CFrame.new(1, 2, 3)
    osso.Parent = raiz
    modelo:SetAttribute("ContratoPreservado", "Criatura")
    modelo:ScaleTo(0.012574472464621067)
    local tamanho = raiz.Size
    local quadro = raiz.CFrame
    local quadroOsso = osso.CFrame
    local normalizado = preparar.NormalizarEscala(modelo)
    assert(normalizado:GetScale() == 1)
    assert(normalizado.PrimaryPart == raiz and raiz.Parent == normalizado)
    assert(
        (raiz.Size - tamanho).Magnitude < 0.00001
            and raiz.CFrame == quadro
            and osso.CFrame == quadroOsso
    )
    assert(normalizado:GetAttribute("ContratoPreservado") == "Criatura")
    assert(
        preparar.NormalizarEscala(normalizado) == normalizado,
        "Normalização deve ser idempotente"
    )
    normalizado:Destroy()
end

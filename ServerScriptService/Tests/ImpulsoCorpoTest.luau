--!strict

local Servico = require(script.Parent.Parent.Services.ServicoImpulso)

return function()
    local modelo = Instance.new("Model")
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Position = Vector3.new(5000, 500, 5000)
    raiz.Parent = modelo
    local membro = Instance.new("Part")
    membro.Position = raiz.Position + Vector3.new(3, 0, 0)
    membro.Parent = modelo
    local ferramenta = Instance.new("Tool")
    ferramenta.Parent = modelo
    local cabo = Instance.new("Part")
    cabo.Name = "Handle"
    cabo.Position = raiz.Position + Vector3.new(6, 0, 0)
    cabo.Parent = ferramenta
    modelo.Parent = workspace
    local sucesso, erro = pcall(function()
        local esperado = Vector3.new(65, 18, 0)
        Servico.Aplicar(modelo, esperado)
        assert(
            (raiz.AssemblyLinearVelocity - esperado).Magnitude < 0.01,
            "Raiz deve receber o lancamento"
        )
        assert(
            (membro.AssemblyLinearVelocity - esperado).Magnitude < 0.01,
            "Membro solto deve acompanhar o corpo"
        )
        assert(cabo.AssemblyLinearVelocity.Magnitude < 0.01, "Nao lancar ferramentas independentes")
        Servico.Cancelar(modelo)
        Servico.Cancelar(modelo)
    end)
    Servico.Cancelar(modelo)
    modelo:Destroy()
    assert(sucesso, erro)
end

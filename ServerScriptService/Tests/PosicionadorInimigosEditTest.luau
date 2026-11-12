--!strict

return function()
    local posicionador = require(script.Parent.Parent.Services.PosicionadorInimigos)
    assert(
        posicionador.DistanciaHorizontal(Vector3.new(0, 20, 0), Vector3.zero) == 0,
        "Altura do monstro nao pode manter a caminhada ativa no centro"
    )
    local sala = Instance.new("Model")
    sala.Name = "TesteNascimentoInimigo"
    local piso = Instance.new("Part")
    piso.Size = Vector3.new(30, 2, 30)
    piso.CFrame = CFrame.new(20000, 100, 20000)
    piso.Anchored = true
    piso.Parent = sala
    local origem = Instance.new("Part")
    origem.Size = Vector3.new(3, 1, 3)
    origem.CFrame = piso.CFrame + Vector3.new(0, 1.5, 0)
    origem.CanCollide, origem.CanQuery, origem.CanTouch = false, false, false
    origem.Parent = sala
    local modelo = Instance.new("Model")
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Size = Vector3.new(3, 6, 2.4)
    raiz.Parent = modelo
    modelo.PrimaryPart = raiz
    local humanoide = Instance.new("Humanoid")
    humanoide.HipHeight = 0
    humanoide.Parent = modelo
    sala.Parent = workspace
    local sucesso, falha = pcall(function()
        local quadro = posicionador.ObterQuadroNascimento(modelo, origem, sala)
        assert(math.abs(quadro.Y - 104.05) < 0.001, "Nascimento deve apoiar a raiz no piso real")
    end)
    modelo:Destroy()
    sala:Destroy()
    assert(sucesso, tostring(falha))
end

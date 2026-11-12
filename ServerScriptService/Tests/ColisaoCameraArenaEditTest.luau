--!strict

return function()
    local controlador = require(game.ReplicatedStorage.Client.Controllers.ControladorColisaoCamera)
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteColisaoCamera"
    pasta.Parent = workspace
    local sucesso, erro = pcall(function()
        local parede = Instance.new("Part")
        parede.Size = Vector3.new(20, 20, 2)
        parede.Position = Vector3.new(50000, 1000, 50010)
        parede.Anchored = true
        parede.Transparency = 1
        parede.CanCollide = true
        parede.CanQuery = true
        parede.Parent = pasta
        local consulta = RaycastParams.new()
        consulta.FilterType = Enum.RaycastFilterType.Include
        consulta.FilterDescendantsInstances = { pasta }
        consulta.RespectCanCollide = true
        local origem = Vector3.new(50000, 1000, 50000)
        local desejada = origem + Vector3.new(0, 0, 20)
        local limitada = controlador.Resolver(origem, desejada, consulta)
        assert(limitada.Z < parede.Position.Z - parede.Size.Z / 2 - 0.4)
        assert(limitada.Z > origem.Z, "A câmera deve aproximar, sem atravessar o alvo")
        parede.CanCollide = false
        local livre = controlador.Resolver(origem, desejada, consulta)
        assert((livre - desejada).Magnitude < 0.001, "Marcadores sem colisão devem ser ignorados")
        parede.CanCollide = true
        parede.Position += Vector3.new(30, 0, 0)
        assert((controlador.Resolver(origem, desejada, consulta) - desejada).Magnitude < 0.001)
        assert(controlador.Resolver(origem, origem, consulta) == origem)
    end)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
    return true
end

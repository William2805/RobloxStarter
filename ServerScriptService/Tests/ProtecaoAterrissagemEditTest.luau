--!strict

return function()
    local protecao = require(game.ServerScriptService.Services.Criaturas.ProtecaoAterrissagem)
    local chefe = Instance.new("Model")
    local personagem = Instance.new("Model")
    chefe.Parent = workspace
    personagem.Parent = workspace
    local encerrar: (() -> ())?
    local sucesso, erro = pcall(function()
        local colisor = Instance.new("Part")
        colisor.Name = "HumanoidRootPart"
        colisor.Size = Vector3.new(5, 8, 5)
        colisor.Position = Vector3.new(50000, 1000, 50000)
        colisor.Anchored = true
        colisor.Parent = chefe
        local corpo = Instance.new("Part")
        corpo.Size = Vector3.new(2, 2, 2)
        corpo.Position = colisor.Position
        corpo.Anchored = true
        corpo.Parent = personagem
        personagem:SetAttribute("Ragdoll", true)
        encerrar = protecao.Iniciar(chefe, { personagem })
        local pasta = chefe:FindFirstChild("ProtecaoAterrissagem")
        assert(pasta and #pasta:GetChildren() == 1)
        local vinculo = pasta:FindFirstChildOfClass("NoCollisionConstraint")
        assert(vinculo and vinculo.Part0 == colisor and vinculo.Part1 == corpo)
        assert(
            colisor.CanCollide and corpo.CanCollide,
            "O chão precisa continuar sólido para ambos"
        )
        encerrar()
        assert(pasta.Parent, "Não reativar colisão enquanto o corpo estiver sob o chefe")
        corpo.Position += Vector3.new(20, 0, 0)
        encerrar()
        assert(not pasta.Parent, "A proteção deve terminar após a separação")
        assert(colisor.CanCollide and corpo.CanCollide)
    end)
    chefe:Destroy()
    personagem:Destroy()
    assert(sucesso, tostring(erro))
    return true
end

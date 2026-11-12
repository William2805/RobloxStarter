--!strict

return function()
    local Movimento = require(script.Parent.Parent.Services.Criaturas.MovimentacaoCriatura)
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteMovimentoElemental"
    pasta.Parent = workspace
    local sucesso, erro = xpcall(function()
        local centro = Vector3.new(50000, 30, 50000)
        local modelo = Instance.new("Model")
        modelo.Parent = pasta
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Size = Vector3.new(3, 6, 2.4)
        raiz.Anchored = true
        raiz.CFrame = CFrame.lookAt(centro - Vector3.zAxis * 5, centro)
        raiz.Parent = modelo
        modelo.PrimaryPart = raiz
        Instance.new("Humanoid").Parent = modelo
        local alvo = Instance.new("Part")
        alvo.Size = Vector3.one
        alvo.Anchored = true
        alvo.CanCollide = false
        alvo.CFrame = CFrame.lookAt(centro, centro - Vector3.zAxis)
        alvo.Parent = pasta
        local limites = Instance.new("Part")
        limites.Anchored = true
        limites.CanCollide = false
        limites.Size = Vector3.new(80, 30, 80)
        limites.Position = centro
        limites.Parent = pasta
        local movimento = Movimento.Novo(modelo, limites)
        local livre = movimento:PlanejarFlanco(alvo)
        assert(livre and livre.Pontuacao > 0.1, "Deve existir flanco em espaço aberto")
        local final = livre.Pontos[#livre.Pontos]
        assert((final - centro).Unit:Dot(-alvo.CFrame.LookVector) > 0.1)
        raiz.CFrame = CFrame.lookAt(centro - Vector3.zAxis * 12, centro)
        local aproximacao = movimento:PlanejarFlanco(alvo)
        assert(aproximacao, "Um dash lateral curto deve existir sem exigir chegar as costas")
        assert((aproximacao.Pontos[#aproximacao.Pontos] - centro).Magnitude <= 10.51)
        raiz.CFrame = CFrame.lookAt(centro - Vector3.zAxis * 5, centro)
        local parede = Instance.new("Part")
        parede.Size = Vector3.new(40, 20, 2)
        parede.Anchored = true
        parede.Position = centro
        parede.Parent = pasta
        assert(movimento:PlanejarFlanco(alvo) == nil, "Não pode atravessar uma parede")
        assert(movimento:Andar(raiz.CFrame.LookVector, 100), "Deve tentar contornar a parede")
        parede:Destroy()
        limites.Size = Vector3.new(7, 30, 7)
        assert(movimento:PlanejarFlanco(alvo) == nil, "Não pode sair da arena")
        assert(not movimento:Andar(raiz.CFrame.LookVector, 100), "Deve parar sem caminho seguro")
        limites.Size = Vector3.new(80, 30, 80)
        alvo.CFrame = CFrame.lookAt(centro, centro + Vector3.zAxis)
        local girado = movimento:PlanejarFlanco(alvo)
        assert(
            girado == nil or girado.Pontuacao > 0.1,
            "Destino deve considerar orientação atual do jogador"
        )
        assert(not movimento:Permite(Vector3.xAxis * 100), "Deslocamento fora dos limites")
    end, debug.traceback)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

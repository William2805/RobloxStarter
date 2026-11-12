--!strict

return function()
    if game:GetService("RunService"):IsRunning() then
        return
    end -- Superficies so sao editadas em Edit.
    local moduloConteudo = script.Parent.Parent.Services.ConteudoVisualEncontro:Clone()
    moduloConteudo.Parent = script.Parent
    local conteudo = require(moduloConteudo)
    moduloConteudo:Destroy()
    local moduloPreparador =
        game.ReplicatedStorage.Client.Controllers.PreparadorConteudoVisual:Clone()
    moduloPreparador.Parent = script.Parent
    local preparador = require(moduloPreparador)
    moduloPreparador:Destroy()
    local modelo = Instance.new("Model")
    local malha = Instance.new("SpecialMesh")
    malha.MeshId, malha.TextureId = "rbxassetid://100", "rbxassetid://200"
    malha.Parent = modelo
    local superficie = Instance.new("SurfaceAppearance")
    superficie.ColorMap, superficie.RoughnessMap = "rbxassetid://300", "rbxassetid://400"
    superficie.EmissiveMaskContent = Content.fromUri("rbxassetid://4")
    superficie.Parent = modelo
    assert(conteudo.CorrigirMascarasInvalidas(modelo) == 1)
    conteudo.RegistrarMapas(modelo)
    assert(
        superficie.ColorMap == "rbxassetid://300" and superficie.EmissiveMaskContent == Content.none,
        "Correcao deve preservar a textura de cor e remover apenas a mascara invalida"
    )
    local manifesto = conteudo.Obter({ modelo, modelo })
    assert(#manifesto == 2, "Manifesto deve incluir malha, textura e PBR sem duplicacao")
    local objetos = preparador.CriarObjetos(manifesto)
    assert(#objetos == 3, "Mapas PBR usam apenas imagens em runtime, sem escrever na superficie")
    for _, objeto in objetos do
        objeto:Destroy()
    end
    local tentativas = 0
    local provedor = {
        PreloadAsync = function(_eu: any, recebidos: { Instance }, retorno: any)
            assert(#recebidos == 3)
            tentativas += 1
            retorno(
                "rbxassetid://300",
                if tentativas == 1
                    then Enum.AssetFetchStatus.Failure
                    else Enum.AssetFetchStatus.Success
            )
        end,
    }
    local aprovado = preparador.Carregar(manifesto, os.clock() + 2, function()
        return true
    end, provedor)
    assert(aprovado and tentativas == 2, "Falha transitoria deve permitir uma segunda tentativa")
    local falhando = {
        PreloadAsync = function(_eu: any, _objetos: any, retorno: any)
            retorno("rbxassetid://300", Enum.AssetFetchStatus.Failure)
        end,
    }
    assert(not preparador.Carregar(manifesto, os.clock() + 2, function()
        return true
    end, falhando), "PreloadAsync pode retornar sem erro mesmo com textura indisponivel")
    local lento = {
        PreloadAsync = function(_eu: any, _objetos: any, retorno: any)
            task.wait(0.15)
            retorno("rbxassetid://300", Enum.AssetFetchStatus.Success)
        end,
    }
    assert(not preparador.Carregar(manifesto, os.clock() + 0.03, function()
        return true
    end, lento), "Resultado tardio nao pode aprovar entrada depois do prazo")
    local vigente = true
    task.delay(0.02, function()
        vigente = false
    end)
    assert(not preparador.Carregar(manifesto, os.clock() + 1, function()
        return vigente
    end, lento), "Cancelamento invalida o carregamento em andamento")
    task.wait(0.2)
    modelo:Destroy()
end

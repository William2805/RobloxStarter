--!strict

-- Usa Blockcast real em uma area temporaria distante da arena.
return function()
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteContatoPisoElemental"
    pasta.Parent = workspace
    local fonte = game.ServerScriptService.Services.Criaturas.GolpesEspeciaisElemental
    local modulo = fonte:Clone()
    modulo.Name = "ContatoPisoTemporario"
    modulo.Source = modulo.Source:gsub(
        "return Especiais%s*$",
        "Especiais.DescerTeste = descer\nreturn Especiais"
    )
    modulo.Parent = fonte.Parent
    local sucesso, erro = xpcall(function()
        local especiais = require(modulo)
        local centro = Vector3.new(50000, 100, 50000)
        local piso = Instance.new("Part")
        piso.Anchored = true
        piso.Size = Vector3.new(40, 2, 40)
        piso.Position = centro
        piso.Parent = pasta
        local modelo = Instance.new("Model")
        modelo.Parent = pasta
        local raiz = Instance.new("Part")
        raiz.Anchored = true
        raiz.Size = Vector3.new(2, 2, 2)
        raiz.Position = centro + Vector3.new(0, 10, 0)
        raiz.Parent = modelo
        local parametros = RaycastParams.new()
        parametros.FilterType = Enum.RaycastFilterType.Exclude
        parametros.FilterDescendantsInstances = { modelo }
        parametros.RespectCanCollide = true
        local movimento = {
            Modelo = modelo,
            Raiz = raiz,
            Volume = raiz.Size,
            AlturaVolume = 0,
            Parametros = parametros,
            Dentro = function()
                return true
            end,
        }
        local valido, tocou = especiais.DescerTeste(movimento, centro - Vector3.yAxis * 5)
        assert(valido and tocou, "Contato real com o piso deve confirmar aterrissagem")
        assert(raiz.Position.Y >= centro.Y + 1.9, "A raiz nao pode atravessar o piso")

        raiz.Position = centro + Vector3.new(0, 10, 0)
        local parede = Instance.new("Part")
        parede.Anchored = true
        parede.Size = Vector3.new(1, 30, 30)
        parede.Position = centro + Vector3.new(4, 10, 0)
        parede.Parent = pasta
        local anterior = raiz.Position
        local livre, chao = especiais.DescerTeste(movimento, centro + Vector3.new(10, 5, 0))
        assert(not livre and not chao, "Parede nao pode disparar impacto no chao")
        assert(raiz.Position == anterior, "A queda nao pode atravessar a parede")
    end, debug.traceback)
    modulo:Destroy()
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

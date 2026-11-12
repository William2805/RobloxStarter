--!strict

-- Verifica a geometria real das tres rotas, inclusive as curvas e as bocas das salas.

return function()
    local caverna = workspace.RUM_MVP.CaveSector
    local rede = caverna:FindFirstChild("RedeExploracao")
    assert(rede, "Rede de exploracao ausente")
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { caverna }
    parametros.RespectCanCollide = true
    local v = Vector3.new
    local rotas = {
        Principal = {
            v(66, -24, -399),
            v(66, -24, -366),
            v(66, -12, -330),
            v(66, -12, -317),
            v(0, -12, -317),
            v(0, -12, -304),
            v(0, 0, -268),
            v(0, 0, -50),
        },
        Oeste = {
            v(0, -12, -317),
            v(0, -12, -365),
            v(-128, -12, -365),
            v(-128, -8, -269),
            v(-128, -8, -235),
            v(-128, -8, -201),
            v(-128, 0, -62),
            v(-128, 0, -50),
            v(0, 0, -50),
        },
        Leste = {
            v(66, -24, -399),
            v(128, -24, -399),
            v(128, -24, -385),
            v(128, -12, -332),
            v(128, -12, -317),
            v(128, -8, -273),
            v(128, -8, -235),
            v(128, -8, -197),
            v(128, 0, -62),
            v(128, 0, -50),
            v(0, 0, -50),
        },
    }
    local amostras = 0
    for nome, pontos in rotas do
        for indice = 1, #pontos - 1 do
            local inicio, fim = pontos[indice], pontos[indice + 1]
            local quantidade = math.ceil((fim - inicio).Magnitude / 2)
            local lateral = Vector3.new(-(fim - inicio).Z, 0, (fim - inicio).X).Unit
            for amostra = 0, quantidade do
                local ponto = inicio:Lerp(fim, amostra / quantidade)
                local posicao = origem * (ponto + v(0, 3.5, 0))
                local piso = workspace:Raycast(posicao, -origem.UpVector * 9, parametros)
                assert(piso, `Piso ausente na rota {nome}: {ponto}`)
                for _, deslocamento in { -3, 3 } do
                    local borda = origem * (ponto + lateral * deslocamento + v(0, 3.5, 0))
                    assert(
                        workspace:Raycast(borda, -origem.UpVector * 9, parametros),
                        `Buraco na borda da rota {nome}: {ponto}, {deslocamento}`
                    )
                end
                if amostra < quantidade then
                    local proximo = origem
                        * (inicio:Lerp(fim, (amostra + 1) / quantidade) + v(0, 3.5, 0))
                    local bloqueio = workspace:Raycast(posicao, proximo - posicao, parametros)
                    assert(
                        not bloqueio,
                        `Rota {nome} bloqueada: {ponto}, {if bloqueio
                            then bloqueio.Instance:GetFullName()
                            else ""}`
                    )
                end
                amostras += 1
            end
        end
    end
    assert(rede.CamaraDasRuinas:GetAttribute("RaioExploravel") == 34)
    assert(rede.JardimDosCristais:GetAttribute("RaioExploravel") == 38)
    local amostrasBocas = 0
    for _, objeto in rede:GetDescendants() do
        if objeto:IsA("BasePart") and objeto.Name == "PisoDaBoca" then
            for x = -7, 7, 2 do
                for z = -6, 6, 2 do
                    local posicao = objeto.CFrame * v(x, 4, z)
                    assert(
                        workspace:Raycast(posicao, -origem.UpVector * 10, parametros),
                        `Buraco na boca de {objeto.Parent.Name}: {x}, {z}`
                    )
                    amostrasBocas += 1
                end
            end
        end
    end
    local caixas, carrinhos, malhas = 0, 0, 0
    local salasAtivas = workspace:FindFirstChild("RUM_RuntimeDungeon")
    if game:GetService("RunService"):IsRunning() and salasAtivas then
        parametros.FilterDescendantsInstances = { caverna, salasAtivas }
        for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
            if ponto:IsA("BasePart") and ponto:IsDescendantOf(caverna) then
                for x = -6, 6, 2 do
                    -- Somente a aproximacao externa e transitavel; atras da nevoa nao ha sala local.
                    for z = 3, 6 do
                        assert(
                            workspace:Raycast(
                                ponto.CFrame * v(x, 4, z),
                                -origem.UpVector * 10,
                                parametros
                            ),
                            `Buraco diante da nevoa de {ponto.Name}: {x}, {z}`
                        )
                    end
                end
            end
        end
    end
    for _, objeto in caverna:GetDescendants() do
        if objeto.Name == "CaixaQuenty" and objeto:IsA("Model") then
            caixas += 1
        end
        if objeto.Name == "VagonetaCrocs" and objeto:IsA("Model") then
            carrinhos += 1
        end
        if objeto:IsA("MeshPart") and objeto:GetAttribute("OrigemBlender") then
            malhas += 1
            assert(objeto.Anchored and not objeto.CanCollide, "Malha visual interfere na fisica")
        end
        assert(not objeto:IsA("LuaSourceContainer"), "Codigo no mapa")
    end
    assert(caixas >= 11 and carrinhos >= 2, "Aderecos aprovados removidos")
    assert(malhas >= 100, "Kit Blender nao integrado")
    print(`[Mina] {amostras * 3} amostras nas rotas e {amostrasBocas} nas bocas das salas`)
end

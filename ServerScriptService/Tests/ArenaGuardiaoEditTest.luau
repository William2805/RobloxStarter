--!strict

return function()
    local catalogo = game.ServerStorage.Content.Props.Cave.EncounterRooms
    local modelo = catalogo:FindFirstChild("ArenaGuardiao") :: Model
    assert(modelo and modelo:GetAttribute("VersaoArena") == 6, "Arena Blender ausente")
    local sala = modelo:Clone()
    local quadro = CFrame.new(24000, 0, 24000)
    sala:PivotTo(quadro)
    sala.Parent = workspace
    local sucesso, falha = pcall(function()
        local parametros = RaycastParams.new()
        parametros.FilterType = Enum.RaycastFilterType.Include
        parametros.FilterDescendantsInstances = { sala.Colisores.PisoContinuo }
        parametros.RespectCanCollide = true
        for x = -80, 80, 8 do
            for z = -197, -45, 8 do
                if (x / 100) ^ 2 + ((z + 130) / 108) ^ 2 < 0.85 then
                    local piso = workspace:Raycast(
                        quadro * Vector3.new(x, 10, z),
                        Vector3.new(0, -12, 0),
                        parametros
                    )
                    assert(
                        piso
                            and piso.Instance.Name == "PisoContinuo"
                            and math.abs(piso.Position.Y - 1) < 0.01,
                        "Piso de combate sem colisao continua"
                    )
                end
            end
        end
        parametros.FilterDescendantsInstances = { sala }
        for indice = 1, 31 do
            local angulo = indice * math.pi * 2 / 32
            local origem = quadro * Vector3.new(0, 30, -130)
            local contato = workspace:Raycast(
                origem,
                Vector3.new(math.sin(angulo) * 130, 0, math.cos(angulo) * 135),
                parametros
            )
            assert(contato, "Perimetro aberto sem colisao")
        end
        assert(
            not workspace:Raycast(
                quadro * Vector3.new(0, 6, -6),
                Vector3.new(0, 0, -80),
                parametros
            ),
            "Entrada bloqueada"
        )
        local trono =
            workspace:Raycast(quadro * Vector3.new(0, 50, -229), Vector3.new(0, -50, 0), parametros)
        assert(trono and trono.Instance.Name == "AssentoTrono", "Trono sem colisao")
        local cobertura = sala:FindFirstChild("CoberturaSolida")
        assert(cobertura and #cobertura:GetChildren() == 36, "Cobertura solida incompleta")
        for _, bloco in cobertura:GetChildren() do
            assert(
                bloco:IsA("BasePart")
                    and bloco.Anchored
                    and bloco.CanCollide
                    and bloco.CanQuery
                    and bloco.Transparency == 0
                    and bloco.CastShadow,
                "Cobertura precisa de fisica e bloqueio real de luz"
            )
        end
        parametros.FilterDescendantsInstances = { cobertura }
        for x = -80, 80, 40 do
            for z = -205, -45, 40 do
                local contato = workspace:Raycast(
                    quadro * Vector3.new(x, 50, z),
                    Vector3.new(0, 60, 0),
                    parametros
                )
                assert(contato, "Abertura para o ceu acima da arena")
            end
        end
        assert(
            workspace:Raycast(quadro * Vector3.new(0, 5, -6), Vector3.new(0, 0, 30), parametros),
            "Fundo do vestibulo deixa entrar luz externa"
        )
        for _, nome in { "EnemyAnchor", "LootAnchor", "RoomBounds", "Connector" } do
            local marcador = sala:FindFirstChild(nome) :: BasePart
            assert(
                marcador
                    and not marcador.CanCollide
                    and not marcador.CanQuery
                    and not marcador.CanTouch,
                "Marcador interfere na fisica"
            )
        end
        local quantidade = 0
        for _, malha in sala.MalhasBlender:GetChildren() do
            assert(malha:IsA("MeshPart") and malha.Anchored)
            if string.find(malha.Name, "Basalto") then
                assert(malha.TextureID ~= "", "Textura de pedra perdida")
            end
            quantidade += 1
        end
        assert(quantidade >= 16, "Grupos de materiais perdidos na importacao")
        for _, apoio in sala.Iluminacao:GetChildren() do
            local luz = apoio:FindFirstChildOfClass("PointLight") :: PointLight
            assert(
                luz and luz.Brightness <= 2 and not luz.Shadows and luz.Color.R >= luz.Color.G,
                "Iluminacao deve ser suave, com roxo e preenchimento neutro"
            )
        end
        local rochas = sala.MalhasBlender.Rochas_Basalto :: MeshPart
        rochas.CanQuery = true
        parametros.RespectCanCollide = false
        parametros.FilterDescendantsInstances = { rochas }
        for _, pilar in sala.Colisores:GetChildren() do
            if pilar.Name == "Contraforte" and pilar:IsA("BasePart") then
                for _, altura in { 3, 12, 28, 44 } do
                    for _, deslocamento in { -7, 0, 7 } do
                        local ponto = Vector3.new(
                            pilar.Position.X - 7,
                            altura,
                            pilar.Position.Z + deslocamento
                        )
                        assert(
                            not workspace:Raycast(ponto, Vector3.new(14, 0, 0), parametros),
                            "Rocha invade o volume reservado ao pilar"
                        )
                    end
                end
            end
        end
    end)
    sala:Destroy()
    assert(sucesso, tostring(falha))
    for _, nome in { "StoneBrute", "CaveGuardian" } do
        for _, animacao in game.ReplicatedStorage.Shared.Animations.Monsters[nome]:GetChildren() do
            if animacao:IsA("Animation") then
                assert(animacao:GetAttribute("VersaoEspacoRaiz") == 2, "Clipe antigo ainda ativo")
            end
        end
        for _, sequencia in game.ServerStorage.AnimacoesFonte.MonstrosCombate20261021:GetChildren() do
            if
                sequencia:IsA("KeyframeSequence")
                and string.sub(sequencia.Name, 1, #nome + 1) == nome .. "_"
            then
                for _, quadroAnimacao in sequencia:GetKeyframes() do
                    local raiz = quadroAnimacao:FindFirstChild("Root", true) :: Pose
                    assert(
                        raiz and raiz.CFrame.Position.Magnitude < 0.01,
                        "Regressao: animacao levanta o monstro do piso"
                    )
                end
            end
        end
    end
end

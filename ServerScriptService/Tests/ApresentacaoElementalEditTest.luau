--!strict

-- Usa instâncias temporárias e relógio controlado, sem cliente ou animações.

return function()
    local temporario = Instance.new("Folder")
    temporario.Name = "TesteApresentacaoElemental"
    temporario.Parent = workspace

    local apresentacao: any = nil
    local configuracao: ModuleScript? = nil
    local sucesso, erro = pcall(function()
        configuracao = game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental:Clone()
        local parametros = configuracao :: ModuleScript
        parametros.Name = "ConfiguracaoApresentacaoTeste"
        parametros.Parent = game.ReplicatedStorage.Shared.Config

        local modulo =
            game.ReplicatedStorage.Client.Controllers.ApresentacaoAtaquesElemental:Clone()
        modulo.Source = modulo.Source:gsub(
            "Shared%.Config%.ConfiguracaoElemental",
            "Shared.Config.ConfiguracaoApresentacaoTeste"
        )
        modulo.Parent = temporario
        local fabricar = require(modulo)

        local tempo = 100
        local sinal: any = { Conexoes = {} }

        function sinal:Connect(retorno: any)
            local conexao: any = { Ativa = true, Retorno = retorno }

            function conexao:Disconnect()
                self.Ativa = false
            end
            table.insert(self.Conexoes, conexao)
            return conexao
        end

        function sinal:Disparar()
            for _, conexao in table.clone(self.Conexoes) do
                if conexao.Ativa then
                    conexao.Retorno()
                end
            end
        end

        local modelo = Instance.new("Model")
        modelo.Name = "ElementalTeste"
        modelo.Parent = temporario
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Anchored = true
        raiz.Transparency = 1
        raiz.CanCollide = false
        raiz.Position = Vector3.new(0, -10000, 0)
        raiz.Parent = modelo
        local malha = raiz:Clone()
        malha.Name = "Rocha_Elemental"
        malha.Parent = modelo
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = modelo
        for _, lado in { "L", "R" } do
            for indice = 1, 4 do
                local osso = Instance.new("Bone")
                osso.Name = "Deformacao_Hand_" .. lado .. "_" .. indice
                osso.Position = Vector3.new(indice, 2, if lado == "L" then -1 else 1)
                osso.Parent = malha
            end
        end

        local pasta = assert(game.ReplicatedStorage:FindFirstChild("EfeitosCombateKit"))
        local efeito = assert(pasta:FindFirstChild("AtaqueElemental"))
        local emissorOriginal =
            efeito:FindFirstChildWhichIsA("ParticleEmitter", true) :: ParticleEmitter
        local texturaOriginal = emissorOriginal.Texture
        local tamanhoOriginal = tostring(emissorOriginal.Size)
        apresentacao = fabricar.Novo({
            Relogio = function()
                return tempo
            end,
            Atualizacao = sinal,
            PastaEfeitos = pasta,
        })

        apresentacao:Apresentar("Preparacao", modelo, "R", 100, 1, "m1", 11)
        local aura = modelo:FindFirstChild("AuraAtaqueElemental") :: Highlight
        assert(aura and aura.FillColor == Color3.new(1, 1, 1))
        assert(aura.Adornee == modelo and aura.FillTransparency >= 0.75)
        assert(not aura.Enabled, "Preparacao nao deve acender o corpo")
        apresentacao:Apresentar("Preparacao", modelo, "R", 100, 1, "m1", 11)
        local quantidade = 0
        for _, filho in modelo:GetChildren() do
            if filho:IsA("Highlight") then
                quantidade += 1
            end
        end
        assert(quantidade == 1, "Preparação duplicada criou duas auras")

        tempo = 100.23
        apresentacao:Apresentar("Brilho", modelo, "R", tempo, 0.15, "m1", 11)
        local ponto = malha:FindFirstChild("BrilhoMaoElemental_R") :: Attachment
        assert(ponto and not malha:FindFirstChild("BrilhoMaoElemental_L"))
        assert(aura.Enabled and apresentacao.Registros[modelo].Luz.Enabled)
        local emissor = ponto:FindFirstChildWhichIsA("ParticleEmitter", true) :: ParticleEmitter
        assert(emissor.Texture == texturaOriginal and tostring(emissor.Size) == tamanhoOriginal)
        assert(not emissor.Enabled and emissor.LightEmission == 1 and emissor.LockedToPart)
        assert(emissor.Color.Keypoints[1].Value == Color3.new(1, 1, 1))
        assert(math.abs(emissor.Lifetime.Max - 0.12) < 0.0001)
        apresentacao:Apresentar("Brilho", modelo, "R", tempo, 0.15, "m1", 11)
        assert(#apresentacao.Registros[modelo].Brilhos == 1)

        local centro = Vector3.zero
        for indice = 1, 4 do
            local osso = malha:FindFirstChild("Deformacao_Hand_R_" .. indice) :: Bone
            osso.Transform = CFrame.new(0, 1, 0)
            centro += osso.TransformedWorldCFrame.Position
        end
        sinal:Disparar()
        assert(
            (ponto.WorldPosition - centro / 4).Magnitude < 0.001,
            "Brilho não acompanhou os ossos"
        )
        tempo = 100.39
        sinal:Disparar()
        assert(not malha:FindFirstChild("BrilhoMaoElemental_R"))
        assert(
            modelo:FindFirstChild("AuraAtaqueElemental"),
            "Registro deve permanecer ate encerrar a etapa"
        )
        assert(not aura.Enabled and not apresentacao.Registros[modelo].Luz.Enabled)

        apresentacao:Apresentar("Preparacao", modelo, "Ambas", tempo, 1.5, "m4", 14)
        local registro = apresentacao.Registros[modelo]
        assert(registro.Realce.FillColor == Color3.new(1, 0, 0))
        assert(registro.LuzCorpo:FindFirstChildOfClass("PointLight").Color == Color3.new(1, 0, 0))
        apresentacao:Apresentar("EncerrarAtaque", modelo, "", tempo, 0, nil, 11)
        assert(apresentacao.Registros[modelo] == registro, "Encerramento antigo removeu o m4")
        apresentacao:Apresentar("Brilho", modelo, "Ambas", tempo - 0.05, 0.15, "m4", 14)
        assert(#registro.Brilhos == 2)
        for _, brilho in registro.Brilhos do
            local vermelho =
                brilho.Ponto:FindFirstChildWhichIsA("ParticleEmitter", true) :: ParticleEmitter
            assert(vermelho.Color.Keypoints[1].Value == Color3.new(1, 0, 0))
            assert(
                math.abs(vermelho.Lifetime.Max - 0.07) < 0.0001,
                "Atraso não foi descontado do flash"
            )
        end

        apresentacao:Apresentar("EncerrarAtaque", modelo, "", tempo, 0, nil, 14)
        assert(
            not apresentacao.Registros[modelo] and not modelo:FindFirstChild("AuraAtaqueElemental")
        )
        assert(not raiz:FindFirstChild("LuzCorpoElemental") and #malha:GetChildren() == 8)
        apresentacao:Apresentar("Preparacao", modelo, "Ambas", tempo, 1.5, "m4", 14)
        assert(not apresentacao.Registros[modelo], "Evento encerrado recriou efeitos")

        apresentacao:Apresentar("Preparacao", modelo, "L", tempo, 1, "m2", 21)
        apresentacao:Apresentar("Brilho", modelo, "L", tempo - 0.2, 0.15, "m2", 21)
        assert(#apresentacao.Registros[modelo].Brilhos == 0, "Flash vencido foi emitido")
        tempo += 1.01
        sinal:Disparar()
        assert(not apresentacao.Registros[modelo], "Fim da etapa deixou uma aura ativa")

        apresentacao:Apresentar("Preparacao", modelo, "R", tempo, 1, "m3", 30)
        apresentacao:Apresentar("Brilho", modelo, "R", tempo + 0.05, 0.12, "m3", 30)
        local agendado = apresentacao.Registros[modelo]
        assert(not agendado.Realce.Enabled and #agendado.Brilhos == 0)
        tempo += 0.049
        sinal:Disparar()
        assert(not agendado.Realce.Enabled, "Corpo adiantou a dica do punho")
        tempo += 0.002
        sinal:Disparar()
        assert(agendado.Realce.Enabled and agendado.Luz.Enabled and #agendado.Brilhos == 1)
        tempo += 0.121
        sinal:Disparar()
        assert(not agendado.Realce.Enabled and not agendado.Luz.Enabled and #agendado.Brilhos == 0)

        apresentacao:Apresentar("Preparacao", modelo, "R", tempo, 1, "m3", 31)
        humanoide.Health = 0
        sinal:Disparar()
        assert(not apresentacao.Registros[modelo], "Morte deixou efeitos ativos")
        humanoide.Health = 100
        apresentacao:Apresentar("Preparacao", modelo, "R", tempo, 1, "m3", 41)
        modelo.Parent = nil
        sinal:Disparar()
        assert(not apresentacao.Registros[modelo], "Remoção do modelo deixou efeitos ativos")
        modelo:Destroy()

        for _, conexao in sinal.Conexoes do
            assert(not conexao.Ativa, "Conexão de atualização vazou")
        end
        assert(
            emissorOriginal.Texture == texturaOriginal
                and tostring(emissorOriginal.Size) == tamanhoOriginal
        )
    end)

    if apresentacao then
        apresentacao:Destruir()
    end
    if configuracao then
        configuracao:Destroy()
    end
    temporario:Destroy()
    assert(sucesso, tostring(erro))
    return "Efeitos: cores, mãos, sincronização, duplicação e limpeza validados"
end

--!strict

-- O relogio, as colisoes e o Heartbeat sao isolados; nao inicia Play.
return function()
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte = game.ServerScriptService.Services.Criaturas.GolpesEspeciaisElemental.Source
        fonte = fonte:gsub(
            'local Ciclo = game:GetService%("RunService"%)',
            "local Ciclo = ambiente.Ciclo"
        )
        fonte = fonte:gsub(
            'local Jogadores = game:GetService%("Players"%)',
            "local Jogadores = ambiente.Jogadores"
        )
        fonte = fonte:gsub(
            'local Mundo = game:GetService%("Workspace"%)',
            "local Mundo = ambiente.Mundo"
        )
        fonte = fonte:gsub(
            "local Configuracao = require%([^\n]+",
            "local Configuracao = ambiente.Configuracao"
        )
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = pasta
        local fabricar = require(modulo)
        local configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental)

        local function criarCenario(quantidade: number)
            local modelo = Instance.new("Model")
            modelo.Parent = pasta
            local raiz = Instance.new("Part")
            raiz.Name = "HumanoidRootPart"
            raiz.Position = Vector3.new(0, 3, 0)
            raiz.Parent = modelo
            local alvo = Instance.new("Model")
            alvo.Parent = pasta
            local raizAlvo = Instance.new("Part")
            raizAlvo.Name = "HumanoidRootPart"
            raizAlvo.Position = Vector3.new(0, 3, -16)
            raizAlvo.Parent = alvo
            Instance.new("Humanoid").Parent = alvo
            local limites = Instance.new("Part")
            limites.Size = Vector3.new(200, 160, 200)
            limites.Parent = pasta
            local dados: any = {
                Tempo = 0,
                Conexoes = {},
                Eventos = {},
                Resultados = {},
                Dano = 0,
                Obstaculo = false,
                Configuracao = configuracao,
            }
            dados.Ciclo = {
                Heartbeat = {
                    Connect = function(_, retorno)
                        local conexao = { Ativa = true, Retorno = retorno }
                        function conexao:Disconnect()
                            self.Ativa = false
                        end
                        table.insert(dados.Conexoes, conexao)
                        return conexao
                    end,
                },
            }
            dados.Mundo = {
                Blockcast = function(_, _, _, deslocamento)
                    if dados.Obstaculo then
                        return { Distance = 1, Normal = Vector3.xAxis }
                    end
                    if dados.ContatoPiso and deslocamento.Y < 0 then
                        return { Distance = 0.1, Normal = Vector3.yAxis }
                    end
                    return nil
                end,
                Raycast = function(_, origem)
                    if dados.SemChao then
                        return nil
                    end
                    return { Position = Vector3.new(origem.X, 0, origem.Z), Normal = Vector3.yAxis }
                end,
            }
            dados.Jogadores = {
                GetPlayers = function()
                    return { { Character = alvo } }
                end,
            }
            local controle: any = {
                Modelo = modelo,
                Relogio = function()
                    return dados.Tempo
                end,
                Sorteio = {
                    NextInteger = function()
                        return quantidade
                    end,
                    NextNumber = function()
                        return 0
                    end,
                },
                Movimento = {
                    Modelo = modelo,
                    Raiz = raiz,
                    Limites = limites,
                    Volume = Vector3.new(2, 2, 2),
                    AlturaVolume = 0,
                    Parametros = RaycastParams.new(),
                    Dentro = function(_, posicao)
                        return math.abs(posicao.X) < 90 and math.abs(posicao.Z) < 90
                    end,
                    Parar = function() end,
                    Orientar = function() end,
                    TemVisao = function()
                        return true
                    end,
                },
                Animador = {
                    ReproduzirClipe = function()
                        return { AdjustSpeed = function() end }
                    end,
                },
                Dependencias = {
                    ValidarAlvo = function()
                        return true
                    end,
                    Capturar = function()
                        return { Resultado = dados.ResultadoCaptura or "Acerto", Dano = 0 }
                    end,
                    LiberarCaptura = function()
                        dados.Liberacoes = (dados.Liberacoes or 0) + 1
                    end,
                    Resolver = function(_, vitima, impacto)
                        dados.UltimoImpacto = impacto
                        if vitima:GetAttribute("Ragdoll") and not impacto.ataqueRagdoll then
                            return { Resultado = "Rejeitado", Dano = 0 }
                        end
                        dados.Dano += impacto.Dano
                        return { Resultado = "Acerto", Dano = impacto.Dano }
                    end,
                },
                EstaVivo = function()
                    return true
                end,
                Apresentar = function(_, tipo)
                    table.insert(dados.Eventos, tipo)
                end,
                RegistrarResultado = function(_, resultado, _, _, identificador)
                    table.insert(
                        dados.Resultados,
                        { Resultado = resultado.Resultado, Identificador = identificador }
                    )
                end,
                AoEncerrarAcao = function(_, identificador, motivo)
                    dados.Encerramento = { Identificador = identificador, Motivo = motivo }
                end,
            }
            local executor: any = { Controlador = controle, Ativo = false, Geracao = 0 }
            function executor:Cancelar(motivo)
                local identificador = self.IdentificadorExecucao
                self.IdentificadorExecucao = nil
                self.Ativo = false
                if self.Conexao then
                    self.Conexao:Disconnect()
                end
                if self.LimparEspecial then
                    self.LimparEspecial()
                    self.LimparEspecial = nil
                end
                self.Geracao += 1
                if motivo ~= "Interno" and identificador then
                    controle:AoEncerrarAcao(identificador, motivo)
                end
            end
            function executor:ComboM(vitima, identificador, apenasFinalizador)
                dados.Finalizador = {
                    Alvo = vitima,
                    Identificador = identificador,
                    ApenasFinalizador = apenasFinalizador,
                }
            end
            function executor:FinalizarCombo()
                self:Cancelar("Concluida")
            end
            local especiais = fabricar(dados)
            local function avancar(tempo: number)
                dados.Tempo += tempo
                for _, conexao in table.clone(dados.Conexoes) do
                    if conexao.Ativa then
                        conexao.Retorno(tempo)
                    end
                end
            end
            return dados, controle, executor, especiais, alvo, avancar
        end

        for quantidade = 1, 3 do
            local dados, controle, executor, especiais, alvo, avancar = criarCenario(quantidade)
            especiais.PosImagens(executor, alvo, 41)
            assert(controle.ProximasPosImagens == 15)
            local distanciaAnterior = (
                controle.Movimento.Raiz.Position - alvo.HumanoidRootPart.Position
            ).Magnitude
            for _ = 1, quantidade do
                avancar(0.17)
                local distancia = (
                    controle.Movimento.Raiz.Position - alvo.HumanoidRootPart.Position
                ).Magnitude
                assert(distancia < distanciaAnterior, "Cada dash deve aproximar o elemental")
                distanciaAnterior = distancia
            end
            local imagens = 0
            for _, evento in dados.Eventos do
                if evento == "PosImagem" then
                    imagens += 1
                end
            end
            assert(imagens == quantidade)
            assert(dados.Finalizador and dados.Finalizador.ApenasFinalizador)
            assert(dados.Finalizador.Identificador == 41 and not executor.Ativo)
        end

        do
            local dados, controle, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.Agarrar(executor, alvo, 51)
            for _ = 1, 40 do
                avancar(0.1)
            end
            assert(controle.ProximoAgarrar == 25)
            assert(dados.Dano == 40 and dados.Liberacoes == 1)
            assert(dados.Encerramento.Identificador == 51)
        end

        do
            local dados, _, executor, especiais, alvo, avancar = criarCenario(1)
            dados.ResultadoCaptura = "Bloqueio"
            especiais.Agarrar(executor, alvo, 52)
            for _ = 1, 20 do
                avancar(0.1)
            end
            assert(dados.Dano == 0 and not dados.Liberacoes)
            assert(dados.Encerramento.Motivo == "Bloqueio")
        end

        do
            local dados, controle, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.Agarrar(executor, alvo, 53)
            for _ = 1, 13 do
                avancar(0.1)
            end
            assert(controle.Movimento.Raiz:FindFirstChild("VinculoAgarradoElemental"))
            executor:Cancelar("Atordoado")
            assert(dados.Liberacoes == 1 and not controle.Movimento.Raiz.Anchored)
            assert(not controle.Movimento.Raiz:FindFirstChild("VinculoAgarradoElemental"))
            assert(dados.Dano == 0, "Interrupcao nao pode causar impacto")
        end

        do
            local dados, _, executor, especiais, alvo, avancar = criarCenario(2)
            especiais.PosImagens(executor, alvo, 42)
            dados.Obstaculo = true
            avancar(0.1)
            assert(not dados.Finalizador and dados.Encerramento.Motivo == "EtapaInviavel")
        end

        do
            local dados, controle, executor, especiais, alvo, avancar = criarCenario(1)
            alvo:SetAttribute("Ragdoll", true)
            especiais.SaltoImpacto(executor, alvo, 43)
            assert(controle.ProximoSaltoImpacto == 20)
            for _ = 1, 40 do
                avancar(0.1)
            end
            assert(dados.Dano == 30 and dados.Encerramento.Motivo == "Concluida")
            assert(dados.UltimoImpacto.ataqueRagdoll and dados.UltimoImpacto.ignoraBloqueio)
            assert(
                table.find(dados.Eventos, "AvisoSalto")
                    and table.find(dados.Eventos, "ImpactoSalto")
            )
            assert(dados.Resultados[1].Identificador == 43 and not controle.Movimento.Raiz.Anchored)
        end

        do
            local dados, _, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.SaltoImpacto(executor, alvo, 47)
            for _ = 1, 18 do
                avancar(0.1)
            end
            dados.ContatoPiso = true
            for _ = 1, 25 do
                avancar(0.1)
            end
            local impactos = 0
            for _, evento in dados.Eventos do
                if evento == "ImpactoSalto" then
                    impactos += 1
                end
            end
            assert(impactos == 1 and dados.Dano == 30, "Contato com piso deve gerar um impacto")
        end

        do
            local dados, _, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.SaltoImpacto(executor, alvo, 44)
            dados.SemChao = true
            for _ = 1, 15 do
                avancar(0.1)
            end
            assert(dados.Dano == 0 and not table.find(dados.Eventos, "ImpactoSalto"))
        end

        do
            local dados, _, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.SaltoImpacto(executor, alvo, 45)
            for _ = 1, 12 do
                avancar(0.1)
            end
            assert(table.find(dados.Eventos, "AvisoSalto"))
            alvo.HumanoidRootPart.Position = Vector3.new(50, 3, 50)
            for _ = 1, 25 do
                avancar(0.1)
            end
            assert(dados.Dano == 0 and dados.Resultados[1].Resultado == "Erro")
        end

        do
            local dados, controle, executor, especiais, alvo, avancar = criarCenario(1)
            especiais.SaltoImpacto(executor, alvo, 46)
            avancar(0.2)
            executor:Cancelar("Atordoado")
            for _ = 1, 30 do
                avancar(0.1)
            end
            assert(not controle.Movimento.Raiz.Anchored and dados.Dano == 0)
            assert(not table.find(dados.Eventos, "ImpactoSalto"))
            assert(dados.Encerramento.Identificador == 46)
        end
    end)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

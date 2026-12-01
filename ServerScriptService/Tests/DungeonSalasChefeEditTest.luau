--!strict

local DungeonConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DungeonConfig)

return function()
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteIntegracaoSalasChefe"
    pasta.Parent = workspace
    local servico: any = nil
    local sucesso, erro = xpcall(function()
        local servicos = script.Parent.Parent.Services:Clone()
        servicos.Parent = pasta
        local removido = Instance.new("BindableEvent")
        removido.Parent = pasta
        local personagem = Instance.new("Model")
        personagem.Parent = pasta
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Anchored = true
        raiz.Parent = personagem
        local gestores = {}
        local pontos = {}
        for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
            if ponto:IsDescendantOf(workspace.RUM_MVP) then
                local copia = ponto:Clone()
                copia.Parent = pasta
                table.insert(pontos, copia)
            end
        end
        table.sort(pontos, function(a, b)
            return a:GetAttribute("SocketId") < b:GetAttribute("SocketId")
        end)
        -- ActiveEncounters é o mínimo; cada socket do mapa vira uma arena.
        assert(#pontos >= DungeonConfig.ActiveEncounters, "Entradas de chefe insuficientes")
        local atributos: { [string]: any } = {}
        local ambiente: any = {
            Pasta = pasta,
            Tempo = 0,
            Criados = 0,
            Encerrados = 0,
            Reposicoes = 0,
            Expulsoes = 0,
            Falhar = false,
        }
        ambiente.Jogadores = {
            PlayerRemoving = {
                Connect = function()
                    return { Disconnect = function() end }
                end,
            },
        }
        local jogador: any = {
            UserId = -1001,
            Parent = ambiente.Jogadores,
            Character = personagem,
            CharacterRemoving = removido.Event,
            GetAttribute = function(_eu: any, nome: string)
                return atributos[nome]
            end,
            SetAttribute = function(_eu: any, nome: string, valor: any)
                atributos[nome] = valor
            end,
        }
        ambiente.Jogadores.GetPlayers = function()
            return { jogador }
        end
        ambiente.Colecao = {
            GetTagged = function()
                return pontos
            end,
            AddTag = function(_eu: any, objeto: Instance, nome: string)
                game:GetService("CollectionService"):AddTag(objeto, nome)
            end,
        }
        ambiente.Ciclo = {
            Heartbeat = {
                Connect = function()
                    return { Disconnect = function() end }
                end,
            },
        }
        ambiente.Mundo = {
            RUM_MVP = workspace.RUM_MVP,
            StreamingEnabled = false,
            FindFirstChild = function()
                return nil
            end,
            GetServerTimeNow = function()
                return ambiente.Tempo
            end,
            Raycast = function(_eu: any, ...)
                return workspace:Raycast(...)
            end,
        }
        local gestorReal = require(servicos.GestorSalaChefe)
        ambiente.Gestor = {
            novo = function(deps: any)
                local gestor = gestorReal.novo(deps)
                table.insert(gestores, gestor)
                return gestor
            end,
        }
        local receber: any = nil
        local remoto: any = {
            OnServerEvent = {
                Connect = function(_eu: any, retorno: any)
                    receber = retorno
                    return {
                        Disconnect = function()
                            receber = nil
                        end,
                    }
                end,
            },
        }
        remoto.FireClient = function(
            _eu: any,
            alvo: any,
            acao: string,
            identificador: string,
            _posicao: any,
            manifesto: any
        )
            assert(alvo == jogador)
            if acao == "Antecipar" then
                local encontrou = false
                for _, item in manifesto.Conteudo do
                    if item.Tipo == "Malha" and item.Textura == "rbxassetid://200" then
                        encontrou = true
                    end
                end
                assert(encontrou, "Textura do chefe deve acompanhar a preparacao da sala")
                receber(jogador, "SalaPronta", identificador, manifesto.Versao)
            elseif acao == "Preparar" then
                assert(
                    manifesto.Sala and manifesto.Versao and not manifesto.Conteudo,
                    "Transicao nao inicia um novo carregamento"
                )
                receber(
                    jogador,
                    if ambiente.FalharCarregamento then "FalhaCarregamento" else "Pronto",
                    identificador
                )
            end
        end
        local contexto: any = nil
        local concluir: any = nil
        local preparados = {}
        local inimigos = {
            CriarEncontro = function(_eu: any, novo: any, _id: string, retorno: any)
                preparados[novo.EncounterId] = { Contexto = novo, Concluir = retorno }
                if ambiente.Falhar then
                    return nil
                end
                ambiente.Criados += 1
                local criado = Instance.new("Model")
                local malha = Instance.new("SpecialMesh")
                malha.MeshId, malha.TextureId = "rbxassetid://100", "rbxassetid://200"
                malha.Parent = criado
                criado.Parent = novo.Room
                return criado
            end,
            EncerrarEncontro = function()
                ambiente.Encerrados += 1
            end,
            AtivarEncontro = function(_eu: any, id: string, ocupante: any)
                contexto = preparados[id].Contexto
                concluir = preparados[id].Concluir
                contexto.Ocupante = ocupante
                return true
            end,
        }
        local cargas = {
            ObterCargaTransportada = function()
                return nil
            end,
            ReposicionarCarga = function(_eu: any, id: string, posicao: Vector3, preservar: any)
                assert(id == "bau-integracao" and preservar == nil)
                assert((posicao - (pontos[1].CFrame * Vector3.new(0, 1, 6))).Magnitude < 1)
                ambiente.Reposicoes += 1
                return true
            end,
        }
        local combate = {
            AplicarRagdoll = function(
                _eu: any,
                alvo: any,
                impulso: Vector3,
                perfil: any,
                duracao: number
            )
                assert(alvo == jogador and perfil == nil and duracao == 3)
                local esperado = -pontos[1].CFrame.LookVector * 80 + Vector3.new(0, 25, 0)
                assert(
                    (impulso - esperado).Magnitude < 0.01,
                    "Expulsao aponta para fora da porta correta"
                )
                ambiente.Expulsoes += 1
            end,
        }
        local fonte = script.Parent.Parent.Services.DungeonService.Source
        for _, nome in { "Jogadores", "Colecao", "Ciclo", "Gestor" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        fonte = fonte:gsub("pasta%.Parent%s*=%s*workspace", "pasta.Parent = ambiente.Pasta")
        fonte = fonte:gsub(
            "instancia:IsDescendantOf%(workspace%)",
            "instancia:IsDescendantOf(ambiente.Pasta)"
        )
        -- Persistencia por jogador e exercitada pelo motor em Play; aqui o jogador e simulado.
        fonte = fonte:gsub("sala:AddPersistentPlayer%(jogador%)", "assert(jogador ~= nil)")
        local modulo = Instance.new("ModuleScript")
        modulo.Name = "DungeonSobTeste"
        modulo.Source = "return function(ambiente)\nlocal workspace=ambiente.Mundo\n"
            .. fonte
            .. "\nend"
        modulo.Parent = servicos
        servico = require(modulo)(ambiente)
        servico:Inicializar(inimigos, cargas, combate, remoto)
        task.wait(0.2)
        assert(
            servico:ObterQuantidadeEncontrosAtivos() == #pontos and ambiente.Criados == #pontos,
            "Cinco arenas e chefes devem existir antes de qualquer entrada"
        )
        for _, preparado in preparados do
            assert(
                preparado.Contexto.AguardarOcupante and not preparado.Contexto.Ocupante,
                "Chefe preparado aguarda um ocupante"
            )
        end
        local gestor = gestores[1]
        raiz.CFrame = pontos[1].CFrame * CFrame.new(0, 4, 6)
        -- O Heartbeat do Ciclo é simulado (não dispara), então a pré-carga só é anunciada quando o
        -- cliente pede SolicitarSalas, como o cliente real faz periodicamente. Repete até o prazo,
        -- respeitando o cooldown do servidor, e só então confirma a entrada.
        local prazoPreparo = os.clock() + 5
        local entrou = false
        while not entrou and os.clock() < prazoPreparo do
            receber(jogador, "SolicitarSalas")
            entrou = gestor:IniciarInteracao(jogador, false)
            if not entrou then
                task.wait(0.25)
            end
        end
        assert(entrou, "Primeira arena nao ficou pronta para entrada")
        ambiente.Tempo = 2
        assert(gestor:ConcluirInteracao(jogador, false))
        assert(
            ambiente.Criados == #pontos,
            `Entrar apenas transporta; nao clona sala ou chefe (criados {ambiente.Criados}, sockets {#pontos})`
        )
        assert(
            contexto.Ocupante == jogador
                and atributos.SalaChefeAtual == pontos[1]:GetAttribute("SocketId")
        )
        assert(
            (raiz.Position - pontos[1].Position).Magnitude > 1024,
            "Arena fica afastada da caverna"
        )
        local quadroSala, tamanhoSala = contexto.Room:GetBoundingBox()
        for _, posicao in { raiz.Position, contexto.EnemyAnchor.Position } do
            local localizacao = quadroSala:PointToObjectSpace(posicao)
            local metade = tamanhoSala / 2
            assert(
                math.abs(localizacao.X) <= metade.X
                    and math.abs(localizacao.Y) <= metade.Y
                    and math.abs(localizacao.Z) <= metade.Z,
                "Chefe e jogador devem estar dentro da mesma arena, inclusive no salao ampliado"
            )
        end
        concluir(15, "bau-integracao")
        assert(gestor.Fase == "Recompensa" and gestor.Prazo == 32)
        ambiente.Tempo = 32
        gestor:Atualizar()
        assert(ambiente.Expulsoes == 1 and ambiente.Reposicoes == 1 and ambiente.Encerrados == 1)
        assert(gestor.Fase == "Recarga" and not atributos.SalaChefeAtual and not gestor.Arena)
        assert(
            (raiz.Position - pontos[1].Position).Magnitude < 12,
            "Retorno usa entrada da caverna, nao marcador remoto"
        )
        ambiente.Tempo = 47
        gestor:Atualizar()
        task.wait(0.2)
        assert(ambiente.Criados == #pontos + 1, "Fim da recarga antecipa a proxima arena")
        ambiente.FalharCarregamento = true
        assert(not gestor:Entrar(jogador), "Falha visual deve cancelar a entrada")
        assert(
            gestor.Fase == "Disponivel" and not gestor.Arena and not atributos.SalaChefeAtual,
            "Texturas indisponiveis nao podem deixar a sala presa ou transferir o jogador"
        )
        ambiente.FalharCarregamento = false
        ambiente.Falhar = true
        task.wait(0.2)
        assert(not gestor:Entrar(jogador))
        assert(
            gestor.Fase == "Disponivel" and not gestor.Arena and not atributos.SalaChefeAtual,
            "Falha limpa arena parcial e libera entrada"
        )
        assert(servico:Parar())
        humanoide.Health = 0
    end, debug.traceback)
    if servico then
        servico:Parar()
    end
    pasta:Destroy()
    assert(sucesso, erro)
end

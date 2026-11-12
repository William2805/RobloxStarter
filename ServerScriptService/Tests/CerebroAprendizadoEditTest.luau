--!strict

local Cerebro = require(script.Parent.Parent.Services.Criaturas.CerebroCriatura)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

local function exercitar(retorno: (any, any) -> (), valores: { number }?)
    local temporario = Instance.new("Folder")
    local modelo = Instance.new("Model")
    modelo.Parent = temporario
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Parent = modelo
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = modelo
    local alvo = modelo:Clone()
    alvo.Parent = temporario
    local dados: any = { Agora = 0, Alvo = alvo, Vida = humanoide, Atualizacoes = {} }
    local jogador = Instance.new("Folder")
    jogador.Parent = temporario
    local limites = Instance.new("Part")
    limites.Size = Vector3.new(200, 200, 200)
    limites.Parent = temporario
    local estado = {
        Model = modelo,
        Alive = true,
        Definition = { WalkSpeed = 10 },
        Animator = { CancelarClipes = function() end, ReproduzirClipe = function() end },
        RoomBounds = limites,
        EnemyAnchor = raiz,
    }
    local cerebro = Cerebro.Novo(estado, {
        Relogio = function()
            return dados.Agora
        end,
        Sorteio = Apoio.CriarSorteio(valores or { 0.99, 0 }),
        EhStudio = false,
        ValidarAlvo = function()
            return true
        end,
        ObterAlvo = function()
            return jogador, dados.Alvo, 6
        end,
    })
    cerebro.Movimento = {
        Raiz = raiz,
        Andar = function() end,
        Parar = function() end,
        Orientar = function() end,
        TemVisao = function()
            return true
        end,
        PlanejarFlanco = function()
            return nil
        end,
    }
    cerebro.Executor = {
        Ativo = false,
        Cancelar = function(executor)
            executor.Ativo = false
        end,
        ReagirGolpe = function(executor)
            executor.Ativo = true
            cerebro.Estado = "Atordoado"
            cerebro.AtordoadoAte = dados.Agora + 1
        end,
        ComboM = function(executor)
            executor.Ativo = true
        end,
        Agarrar = function(executor)
            executor.Ativo = true
        end,
        PodePosImagens = function()
            return dados.PodePosImagens == true
        end,
        PodeSaltar = function()
            return dados.PodeSaltar == true
        end,
    }
    local atualizarOriginal = cerebro.Aprendiz.Atualizar
    cerebro.Aprendiz.Atualizar = function(aprendiz, experiencia)
        table.insert(dados.Atualizacoes, table.clone(experiencia))
        return atualizarOriginal(aprendiz, experiencia)
    end
    local sucesso, erro = pcall(retorno, cerebro, dados)
    temporario:Destroy()
    assert(sucesso, tostring(erro))
end

return function()
    return Apoio.Executar({
        DesnivelNaOrigemNaoProduzCaminhada = function()
            exercitar(function(cerebro, dados)
                local ancora = Instance.new("Part")
                ancora.Position = cerebro.Movimento.Raiz.Position + Vector3.new(0, 20, 0)
                cerebro.EstadoEncontro.EnemyAnchor = ancora
                dados.Alvo = nil
                local clipe = ""
                cerebro.Animador.ReproduzirClipe = function(_, nome)
                    clipe = nome
                end
                cerebro:Atualizar(0)
                assert(clipe == "Idle")
                ancora:Destroy()
            end)
        end,
        MovimentoBloqueadoUsaGuarda = function()
            exercitar(function(cerebro, dados)
                local clipe = ""
                cerebro.Animador.ReproduzirClipe = function(_, nome)
                    clipe = nome
                end
                cerebro.Movimento.Andar = function()
                    return false
                end
                cerebro:ExecutarPasso(
                    { Acao = "Aproximar" },
                    { Raiz = dados.Alvo.HumanoidRootPart, Distancia = 50 }
                )
                assert(clipe == "Guarda_Combate")
            end)
        end,
        EspeciaisAprendemComResultados = function()
            exercitar(function(cerebro, dados)
                for _, caso in
                    {
                        { Acao = "PosImagens", Recompensa = 0.6 },
                        { Acao = "SaltoImpacto", Recompensa = -0.5 },
                        { Acao = "Agarrar", Recompensa = 0.4 },
                    }
                do
                    local contexto = { Estado = "Teste", Acoes = { [caso.Acao] = true } }
                    local passo = cerebro.Estrategias:ObterPasso(contexto)
                    assert(passo.Acao == caso.Acao and passo.Iniciar)
                    assert(cerebro.Estrategias:ObterPasso(contexto) == nil)
                    cerebro.Estrategias:Recompensar(caso.Recompensa, passo.Identificador)
                    cerebro.Estrategias:NotificarExecucao(passo.Identificador, "Concluida")
                    dados.Agora += 1
                    cerebro.Estrategias:ObterPasso(contexto)
                    local valor = cerebro.Aprendiz:ObterValor("Teste", caso.Acao)
                    assert(if caso.Recompensa > 0 then valor > 0 else valor < 0)
                end
            end)
        end,
        RecargaPosImagensControlaDisponibilidade = function()
            exercitar(function(cerebro, dados)
                dados.PodePosImagens = true
                cerebro.ProximasPosImagens = 40
                cerebro.Dependencias.ObterAlvo = function()
                    return nil, dados.Alvo, 16
                end
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                assert(not cerebro.ContextoAtual.Acoes.PosImagens)
                dados.Agora = 40
                cerebro.Executor.Ativo = false
                cerebro.Estrategias:Limpar()
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.ContextoAtual.Acoes.PosImagens)
            end)
        end,
        RecargasEspeciaisControlamDisponibilidade = function()
            exercitar(function(cerebro, dados)
                dados.PodeSaltar = true
                cerebro.ProximoSaltoImpacto = 30
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                assert(not cerebro.ContextoAtual.Acoes.SaltoImpacto)
                dados.Agora = 30
                cerebro.Executor.Ativo = false
                cerebro.Estrategias:Limpar()
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.ContextoAtual.Acoes.SaltoImpacto)
            end)
        end,
        FlancoDisponivelSemBloqueio = function()
            exercitar(function(cerebro, dados)
                cerebro.Movimento.PlanejarFlanco = function()
                    return { Pontos = {}, Sinal = 1 }
                end
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.ContextoAtual.Acoes.DashCombo)
                assert(not cerebro.ContextoAtual.Acoes.Reposicionar)
            end)
        end,
        CerebroAguardaObservacao = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                assert(cerebro.Estrategias.Ativa == nil)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.Estrategias.Ativa.Decisao.Estrategia == "Atacar")
            end)
        end,
        EsquivaNaoDuplicaErro = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                local identificador = cerebro.Estrategias.Ativa.Identificador
                cerebro:RegistrarResultado(
                    { Resultado = "Esquiva", Dano = 0 },
                    dados.Alvo,
                    "1:1",
                    identificador
                )
                cerebro:RegistrarResultado(
                    { Resultado = "Erro", Dano = 0 },
                    dados.Alvo,
                    "1:1",
                    identificador
                )
                Apoio.Proximo(cerebro.Estrategias.Ativa.Recompensa, -0.02)
                cerebro:RegistrarResultado(
                    { Resultado = "Parry", Dano = 0 },
                    dados.Alvo,
                    "1:2",
                    identificador
                )
                Apoio.Proximo(cerebro.Estrategias.Ativa.Recompensa, -0.1)
            end)
        end,
        ResultadoAntigoNaoContaminaAprendizado = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                local identificador = cerebro.Estrategias.Ativa.Identificador
                cerebro:RegistrarResultado(
                    { Resultado = "Acerto", Dano = 10 },
                    dados.Alvo,
                    "antigo",
                    identificador + 1
                )
                Apoio.Proximo(cerebro.Estrategias.Ativa.Recompensa, 0)
                local antigo = dados.Alvo:Clone()
                antigo.Parent = dados.Alvo.Parent
                antigo:FindFirstChildOfClass("Humanoid").Health = 0
                cerebro:RegistrarResultado(
                    { Resultado = "Acerto", Dano = 100 },
                    antigo,
                    "outro",
                    identificador
                )
                assert(not cerebro.TerminalAprendizado and #dados.Atualizacoes == 0)
            end)
        end,
        DanoLetalAntesDoFechamento = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                cerebro:PrepararDano()
                dados.Vida.Health = 0
                cerebro:Destruir("Derrota")
                assert(#dados.Atualizacoes == 0)
                cerebro:ReceberDano(100)
                cerebro:Destruir("Derrota")
                assert(#dados.Atualizacoes == 1 and dados.Atualizacoes[1].Terminal)
                Apoio.Proximo(dados.Atualizacoes[1].Recompensa, -3)
                assert(cerebro.Encerrado and cerebro.Aprendiz.Atualizacoes == 0)
            end)
        end,
        VitoriaUmaUnicaVez = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                local identificador = cerebro.Estrategias.Ativa.Identificador
                dados.Alvo:FindFirstChildOfClass("Humanoid").Health = 0
                cerebro:RegistrarResultado(
                    { Resultado = "Acerto", Dano = 100 },
                    dados.Alvo,
                    "1:1",
                    identificador
                )
                cerebro:FinalizarAprendizado("Vitoria")
                assert(#dados.Atualizacoes == 1 and dados.Atualizacoes[1].Terminal)
                Apoio.Proximo(dados.Atualizacoes[1].Recompensa, 3)
            end)
        end,
        EncerramentoAdministrativoDescarta = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                cerebro.Estrategias:Recompensar(-1)
                cerebro:Destruir("Administrativo")
                assert(#dados.Atualizacoes == 0 and cerebro.Estrategias.Ativa == nil)
            end)
        end,
        TrocaDePersonagemReiniciaMemoria = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                local novo = dados.Alvo:Clone()
                novo.Parent = dados.Alvo.Parent
                dados.Alvo = novo
                dados.Agora = 0.5
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.Estrategias.Ativa == nil and cerebro.Aprendiz.Atualizacoes == 0)
                assert(#dados.Atualizacoes == 0)
            end)
        end,
        StunFechaUmaExperiencia = function()
            exercitar(function(cerebro, dados)
                cerebro:Atualizar(0)
                dados.Agora = 0.21
                cerebro:Atualizar(dados.Agora)
                assert(cerebro.Estado == "Bloqueando")
                dados.Vida.Health = 90
                cerebro:ReceberDano(10)
                dados.Agora = 0.31
                cerebro:Atualizar(dados.Agora)
                cerebro:Atualizar(dados.Agora)
                assert(#dados.Atualizacoes == 1 and not dados.Atualizacoes[1].Terminal)
                assert(dados.Atualizacoes[1].Motivo == "Atordoado")
            end, { 0.99, 0.7 })
        end,
    })
end

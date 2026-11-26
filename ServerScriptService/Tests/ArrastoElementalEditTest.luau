--!strict

return function(movimentoInformado: any?, rastroInformado: any?)
    local Movimento = movimentoInformado
        or require(script.Parent.Parent.Services.Criaturas.MovimentacaoCriatura)
    local Rastro = rastroInformado
        or require(game.ReplicatedStorage.Client.Controllers.RastroArrastoElemental)
    local pasta = Instance.new("Folder")
    pasta.Parent = workspace
    local modelo = Instance.new("Model")
    modelo.Parent = pasta
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Anchored = true
    raiz.Transparency = 1
    raiz.CanCollide = false
    raiz.Parent = modelo
    Instance.new("Humanoid").Parent = modelo
    local rastro: any
    local executorIsolado: ModuleScript?
    local configuracaoIsolada: ModuleScript?
    local sucesso, erro = pcall(function()
        local movimento: any = setmetatable({
            Raiz = raiz,
            Permite = function(_, passo: Vector3)
                return raiz.Position.Z + passo.Z <= 0.51
            end,
        }, Movimento)
        local percorrido = movimento:Recuar(Vector3.zAxis, 3)
        assert(math.abs(percorrido - 0.5) < 0.001)
        assert(raiz.Position.Z <= 0.51, "Recuo atravessou o bloqueio")
        movimento.Permite = function()
            return true
        end
        assert(math.abs(movimento:Recuar(Vector3.zAxis, 8) - 8) < 0.001)

        configuracaoIsolada = game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental:Clone()
        configuracaoIsolada.Parent = game.ReplicatedStorage.Shared.Config
        local parametros = require(configuracaoIsolada)
        executorIsolado = game.ServerScriptService.Services.Criaturas.ExecutorAcoesCriatura:Clone()
        executorIsolado.Source = "return function(ambiente)\n"
            .. executorIsolado.Source
                :gsub("local Ciclo%s*=%s*[^\n]+", "local Ciclo = ambiente.Ciclo")
                :gsub(
                    "local Configuracao%s*=%s*[^\n]+",
                    "local Configuracao = ambiente.Configuracao"
                )
            .. "\nend"
        executorIsolado.Parent = game.ServerScriptService.Services.Criaturas
        local agora = 0
        local retorno: any
        local avisos = 0
        local conexao: any = { Ativa = true }
        conexao.Disconnect = function()
            conexao.Ativa = false
        end
        local planoExecutado: any = nil
        local controle = {
            Modelo = modelo,
            AtordoadoAte = 0,
            Movimento = movimento,
            Relogio = function()
                return agora
            end,
            EstaVivo = function()
                return true
            end,
            Apresentar = function(_, tipo: string)
                assert(tipo == "Arrasto")
                avisos += 1
            end,
            Animador = { ReproduzirClipe = function() end, CancelarClipes = function() end },
            ExecutarPlano = function(_, plano)
                planoExecutado = plano
            end,
            PararMovimento = function() end,
            IniciarImunidadeStunBasico = function() end,
        }
        movimento.Parar = function() end
        -- Sem arena real neste teste: o plano só é recortado pelo Permite simulado acima.
        movimento.PermiteEntre = function(self: any, de: Vector3, para: Vector3)
            return self:Permite(para - de)
        end
        local executor = require(executorIsolado)({
            Configuracao = parametros,
            Ciclo = {
                Heartbeat = {
                    Connect = function(_, atualizar: any)
                        retorno = atualizar
                        return conexao
                    end,
                },
            },
        }).Novo(controle)
        raiz.Position = Vector3.zero
        executor:ReagirGolpe(true, Vector3.zAxis)
        for _, instante in { 0.2, 0.5, 0.8, 1.1, 2.41 } do
            agora = instante
            retorno(0.1)
        end
        -- O recuo forte agora é um plano executado pelo dono da posse; o servidor confere o destino.
        assert(planoExecutado and planoExecutado.Tipo == "Recuo", "Golpe forte planeja recuo")
        local destino = planoExecutado.Pontos[#planoExecutado.Pontos].Z
        assert(destino > 8 and destino < 8.1, "Golpe forte nao planejou todo o recuo")
        assert(avisos == 1 and not conexao.Ativa and not executor.Ativo)

        local tempo = 100
        local conexoes = {}
        local sinal = {
            Connect = function(_, retorno: any)
                local conexao: any = { Ativa = true, Retorno = retorno }
                conexao.Disconnect = function()
                    conexao.Ativa = false
                end
                table.insert(conexoes, conexao)
                return conexao
            end,
        }
        local pedras = 0
        rastro = Rastro.Novo({
            Relogio = function()
                return tempo
            end,
            Atualizacao = sinal,
        })
        rastro.EmitirPedra = function()
            pedras += 1
        end
        local camera = workspace.CurrentCamera
        raiz.Position = if camera then camera.CFrame.Position else Vector3.zero
        rastro:Iniciar(modelo, tempo, 1.15)
        rastro:Iniciar(modelo, tempo, 1.15)
        assert(#conexoes == 1, "Evento duplicado iniciou dois rastros")
        rastro:Atualizar(modelo)
        assert(pedras == 0, "Nao criar pedras sem movimento real")
        tempo += 0.1
        raiz.Position += Vector3.zAxis * 0.5
        rastro:Atualizar(modelo)
        assert(pedras == 2, "Arrasto deve deixar pedras nas duas laterais")
        tempo += 0.1
        rastro:Atualizar(modelo)
        assert(pedras == 2, "Recuo bloqueado nao deve continuar emitindo pedras")
        raiz.Position += Vector3.zAxis * 20
        rastro:Atualizar(modelo)
        assert(not rastro.Registros[modelo] and not conexoes[1].Ativa)
        rastro:Iniciar(modelo, 98, 1)
        assert(not rastro.Registros[modelo], "Evento vencido recriou o rastro")
    end)
    if rastro then
        rastro:Destruir()
    end
    if executorIsolado then
        executorIsolado:Destroy()
    end
    if configuracaoIsolada then
        configuracaoIsolada:Destroy()
    end
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

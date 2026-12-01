--!strict

-- Relógio, Heartbeat, hitboxes e Animator isolados. Não inicia Play nem animações.

return function()
    local temporario = Instance.new("Folder")
    temporario.Name = "TesteAtaquesElemental"
    temporario.Parent = game.ServerStorage

    local sucesso, erro = pcall(function()
        local fonte = game.ServerScriptService.Services.Criaturas.ExecutorAcoesCriatura.Source
        local substituicoes = {
            { "local Ciclo%s*=%s*[^\n]+", "local Ciclo = ambiente.Ciclo" },
            { "local Configuracao%s*=%s*[^\n]+", "local Configuracao = ambiente.Configuracao" },
            { "local Hitboxes%s*=%s*[^\n]+", "local Hitboxes = ambiente.Hitboxes" },
            { "local Parry%s*=%s*[^\n]+", "local Parry = ambiente.Parry" },
            { "local Especiais%s*=%s*[^\n]+", "local Especiais = {}" },
            { "local Dash%s*=%s*[^\n]+", "local Dash = {}" },
            { "local Combate%s*=%s*[^\n]+", "local Combate = {}" },
            { "local RegrasDash%s*=%s*[^\n]+", "local RegrasDash = {}" },
            { "local Mundo%s*=%s*[^\n]+", "local Mundo = ambiente.Mundo" },
            { "os%.clock%(%)", "ambiente.Tempo" },
        }
        for _, par in substituicoes do
            fonte = fonte:gsub(par[1], par[2])
        end

        local modulo = Instance.new("ModuleScript")
        modulo.Name = "ExecutorIsolado"
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        local fabricar = require(modulo)
        local configuracao = game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental:Clone()
        configuracao.Parent = game.ReplicatedStorage.Shared.Config
        local parametros = require(configuracao)
        configuracao:Destroy()

        local function criarCenario(apenasFinalizador: boolean?)
            local ambiente: any = {
                Tempo = 100,
                Configuracao = parametros,
                Retornos = {},
                Eventos = {},
                Clipes = {},
                HitboxesAbertas = 0,
                CombosEncerrados = 0,
                Vivo = true,
                AlvoValido = true,
            }
            ambiente.Ciclo = {
                Heartbeat = {
                    Connect = function(_evento: any, retorno: any)
                        local conexao: any = { Ativa = true, Retorno = retorno }

                        function conexao:Disconnect()
                            self.Ativa = false
                        end
                        table.insert(ambiente.Retornos, conexao)
                        return conexao
                    end,
                },
            }
            ambiente.Mundo = {
                GetServerTimeNow = function()
                    return ambiente.Tempo
                end,
            }
            ambiente.Hitboxes = {
                Iniciar = function(_modelo, _configuracao, _validar, aoAcertar)
                    ambiente.HitboxesAbertas += 1
                    ambiente.AoAcertar = aoAcertar
                    local aberta = true
                    return {
                        Consultar = function() end,
                        Encerrar = function()
                            if aberta then
                                aberta = false
                                ambiente.HitboxesAbertas -= 1
                            end
                        end,
                    }
                end,
            }
            ambiente.Parry = {
                EncerrarCombo = function()
                    ambiente.CombosEncerrados += 1
                end,
            }

            local modelo = Instance.new("Model")
            modelo.Parent = temporario
            local raiz = Instance.new("Part")
            raiz.Name = "HumanoidRootPart"
            raiz.Anchored = true
            raiz.Parent = modelo
            local alvo = Instance.new("Model")
            alvo.Parent = temporario
            local raizAlvo = raiz:Clone()
            raizAlvo.Position = Vector3.new(0, 0, -parametros.Distancias.Ataque)
            raizAlvo.Parent = alvo
            local humanoide = Instance.new("Humanoid")
            humanoide.Parent = alvo

            local controle: any = {
                Modelo = modelo,
                Escala = 1,
                Trajetorias = {},
                Definicao = { Damage = 15 },
                Movimento = {
                    Raiz = raiz,
                    PlanoAtivo = false,
                    Parar = function() end,
                    Orientar = function() end,
                    Avancar = function() end,
                    -- Avanço vira plano (hitbox usa a posição planejada); aqui basta a forma do plano.
                    Planejar = function(_, tipo: string, dados: any)
                        return {
                            Identificador = 1,
                            Tipo = tipo,
                            Instante = ambiente.Tempo,
                            Duracao = dados.Duracao or 0,
                            Pontos = { raiz.Position, raiz.Position + Vector3.zAxis * 0.5 },
                        }
                    end,
                },
                Animador = {
                    CancelarClipes = function() end,
                    ReproduzirClipe = function(_animador: any, nome: string)
                        if nome ~= "Idle" and nome ~= "Guarda_Combate" then
                            table.insert(ambiente.Clipes, nome)
                        end
                        return { TimePosition = 0 }
                    end,
                },
                Dependencias = {
                    ValidarAlvo = function()
                        return ambiente.AlvoValido
                    end,
                    Resolver = function(_, _, impacto)
                        ambiente.DanoAplicado = impacto.Dano
                        return { Resultado = "Acerto", Dano = impacto.Dano }
                    end,
                },
                EstaVivo = function()
                    return ambiente.Vivo
                end,
                RegistrarResultado = function() end,
                ExecutarPlano = function() end,
                PararMovimento = function() end,
                IniciarImunidadeStunBasico = function() end,
                Apresentar = function(
                    _controle: any,
                    tipo: string,
                    mao: string,
                    duracao: number,
                    golpe: string?,
                    identificador: number?,
                    instante: number?
                )
                    table.insert(ambiente.Eventos, {
                        Tipo = tipo,
                        Mao = mao,
                        Duracao = duracao,
                        Golpe = golpe,
                        Identificador = identificador,
                        Instante = instante or ambiente.Tempo,
                    })
                end,
            }
            ambiente.Controle = controle
            ambiente.RaizAlvo = raizAlvo
            ambiente.Humanoide = humanoide
            ambiente.Executor = fabricar(ambiente).Novo(controle)

            function ambiente:Avancar(decorrido: number)
                local anterior = self.Tempo
                self.Tempo = 100 + decorrido
                for _, conexao in table.clone(self.Retornos) do
                    if conexao.Ativa then
                        conexao.Retorno(self.Tempo - anterior)
                    end
                end
            end

            ambiente.Executor:ComboM(alvo, nil, apenasFinalizador)
            ambiente.Alvo = alvo
            return ambiente
        end

        for etapa = 1, 4 do
            local cenario = criarCenario()
            for anterior = 1, etapa - 1 do
                cenario:Avancar(anterior + 0.0001)
            end
            local inicio = etapa - 1
            cenario:Avancar(inicio + 0.1)
            assert(cenario.Executor.Ativo, "Alvo no limite de alcance deve manter o golpe")
            cenario.RaizAlvo.Position = Vector3.new(0, 0, -parametros.Distancias.Ataque - 0.01)
            cenario:Avancar(inicio + 0.15)
            assert(cenario.Executor.Ativo, "Sair do alcance não pode cancelar o golpe atual")
            cenario.RaizAlvo.Position = Vector3.new(0, 0, -parametros.Distancias.Ataque + 1)
            cenario:Avancar(inicio + 0.2)
            local duracao = parametros.Combo[etapa].Duracao
            cenario:Avancar(inicio + duracao + 0.0001)
            assert(
                not cenario.Executor.Ativo and #cenario.Clipes == etapa,
                "Retorno ao alcance não pode reativar a sequência"
            )
            assert(cenario.HitboxesAbertas == 0 and cenario.CombosEncerrados == 1)
            assert(not cenario.Controle.Modelo:GetAttribute("ComboAtivo"))
            assert(
                cenario.Controle.Estado == "Recuperacao" and cenario.Controle.ProximaDecisao == 0
            )
            assert(math.abs(cenario.Controle.ProximoCombo - cenario.Tempo - 1) < 0.0001)
        end

        local completo = criarCenario()
        local inicio = 0
        for etapa, definicao in parametros.Combo do
            local aviso = definicao.Impacto - 0.5
            completo:Avancar(inicio + aviso - 0.001)
            local quantidade = #completo.Eventos
            completo:Avancar(inicio + aviso + 0.001)
            assert(#completo.Eventos == quantidade + 1)
            local evento = completo.Eventos[#completo.Eventos]
            assert(
                evento.Tipo == "Brilho"
                    and evento.Mao == definicao.Mao
                    and evento.Golpe == definicao.Nome
            )
            assert(math.abs(evento.Instante - (100 + inicio + aviso)) < 0.0001)
            completo:Avancar(inicio + aviso + 0.002)
            assert(#completo.Eventos == quantidade + 1, "Um golpe deve emitir um único aviso")
            inicio += definicao.Duracao
            completo:Avancar(inicio + 0.0001)
        end
        assert(#completo.Clipes == 4 and not completo.Executor.Ativo)
        assert(completo.HitboxesAbertas == 0 and completo.CombosEncerrados == 1)

        local finalizador = criarCenario(true)
        finalizador:Avancar(parametros.Combo[4].Aceleracao + 0.01)
        finalizador.AoAcertar(finalizador.Alvo)
        assert(#finalizador.Clipes == 1 and finalizador.Clipes[1] == "m4")
        assert(finalizador.DanoAplicado == 30, "O M4 de pós-imagens deve causar 30 de dano")

        for _, motivo in { "Morte", "AlvoInvalido", "MonstroMorto", "RaizAusente" } do
            local cenario = criarCenario()
            if motivo == "Morte" then
                cenario.Humanoide.Health = 0
            elseif motivo == "AlvoInvalido" then
                cenario.AlvoValido = false
            elseif motivo == "MonstroMorto" then
                cenario.Vivo = false
            else
                cenario.RaizAlvo:Destroy()
            end
            cenario:Avancar(0.1)
            assert(not cenario.Executor.Ativo, "Alvo inválido exige cancelamento imediato")
            assert(cenario.Eventos[#cenario.Eventos].Tipo == "EncerrarAtaque")
        end
    end)

    temporario:Destroy()
    assert(sucesso, tostring(erro))
    return "Combo: quatro etapas, fuga e retorno, recarga, aviso antecipado e cancelamentos validados"
end

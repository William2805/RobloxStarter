--!strict

return function()
    local modulo = Instance.new("ModuleScript")
    modulo.Name = "ServicoDashKitIsolado"
    local fonte = game.ServerScriptService.Services.ServicoDash.Source
    fonte = fonte:gsub("local Mundo = [^\n]+", "local Mundo = ambiente.Mundo")
    fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
    fonte = fonte:gsub("local AnimadorDash = [^\n]+", "local AnimadorDash = ambiente.Animador")
    fonte =
        fonte:gsub("local OrientacaoGolpe = [^\n]+", "local OrientacaoGolpe = ambiente.Orientacao")
    fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo")
    fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
    modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
    modulo.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local atualizar: (() -> ())? = nil
        local aposHitbox: ((boolean) -> ())? = nil
        local eventos: { [string]: number } = {}
        local resultadoAcerto = false
        local temContato = false
        local quantidadeHitboxes = 0
        local obterFrenteGolpe: (() -> Vector3)? = nil
        local identificadorAtual = 0
        local ambiente: any = {
            Tempo = 0,
            Adiar = function(_tempo: number, retorno: any)
                retorno()
            end,
        }
        ambiente.Mundo = {
            GetServerTimeNow = function()
                return 100 + ambiente.Tempo
            end,
        }
        ambiente.Ciclo = {
            Heartbeat = {
                Connect = function(_evento: any, retorno: () -> ())
                    atualizar = retorno
                    return { Disconnect = function() end }
                end,
            },
        }
        ambiente.Animador = {
            IniciarGolpe = function()
                return {}
            end,
            Parar = function() end,
            Recuperar = function() end,
        }
        ambiente.Orientacao = { Iniciar = function() end, Parar = function() end }
        local servico = require(modulo)(ambiente)
        local atributos: { [string]: any } = {}
        local raiz: any = {
            Position = Vector3.zero,
            CFrame = CFrame.identity,
            Parent = true,
            Anchored = false,
            AssemblyLinearVelocity = Vector3.zero,
            IsA = function()
                return true
            end,
            CanSetNetworkOwnership = function()
                return true
            end,
            SetNetworkOwner = function() end,
            SetNetworkOwnershipAuto = function() end,
        }
        local humanoide: any = {
            Health = 100,
            Sit = false,
            PlatformStand = false,
            FloorMaterial = Enum.Material.Air,
            WalkSpeed = 16,
        }
        local personagem: any = {
            Parent = true,
            FindFirstChild = function()
                return raiz
            end,
            FindFirstChildOfClass = function()
                return humanoide
            end,
        }
        local jogador: any = {
            Character = personagem,
            GetAttribute = function(_jogador: any, nome: string)
                return atributos[nome]
            end,
            SetAttribute = function(_jogador: any, nome: string, valor: any)
                atributos[nome] = valor
            end,
        }
        local estado: any = {
            Action = "Idle",
            ActionEndsAt = 0,
            Generation = 0,
            RecargasDash = { Curto = 0, Frontal = 0 },
        }
        local combate: any = {
            AtualizarMovimento = function() end,
            ConsultarContatoDash = function()
                return temContato
            end,
            ResolverImpacto = function()
                return true
            end,
            IniciarHitboxJogador = function(
                _combate: any,
                _jogador: any,
                frontal: boolean,
                _valido: any,
                _aoAlvo: any,
                aoEncerrar: any,
                obterFrente: () -> Vector3
            )
                obterFrenteGolpe = obterFrente
                assert(frontal)
                quantidadeHitboxes += 1
                aposHitbox = aoEncerrar
                local encerrou = false
                return {
                    Encerrar = function()
                        if not encerrou then
                            encerrou = true
                            aoEncerrar(resultadoAcerto)
                        end
                    end,
                }
            end,
        }
        servico.Inicializar(combate, {
            ObterDefinicaoArmaEquipada = function()
                return { Id = "Espada", Damage = 20 }
            end,
        }, {}, {
            FireAllClients = function(
                _remoto: any,
                nome: string,
                _jogador: any,
                _modalidade: any,
                _inicio: any,
                identificador: number
            )
                eventos[nome] = (eventos[nome] or 0) + 1
                if nome == "DashIniciado" then
                    identificadorAtual = identificador
                end
            end,
        })
        assert(servico.Tentar(jogador, Vector3.zAxis, "Frente", estado, function()
            return true
        end, 1))

        local function avancar(tempo: number)
            ambiente.Tempo = tempo
            assert(atualizar)
            local retorno = atualizar :: () -> ()
            retorno()
        end
        avancar(0.4)
        assert(not aposHitbox and eventos.DashContato == 1, "Contato inicia clipe antes do dano")
        avancar(0.62)
        assert(aposHitbox and quantidadeHitboxes == 1, "Dano espera marcador de impacto")
        assert(obterFrenteGolpe)
        local consultarFrente = obterFrenteGolpe :: () -> Vector3
        local frenteAnterior = consultarFrente()
        servico.AjustarDirecao(jogador, Vector3.xAxis, identificadorAtual)
        avancar(0.625)
        assert(
            consultarFrente():Dot(Vector3.xAxis) > frenteAnterior:Dot(Vector3.xAxis),
            "Direcao validada acompanha o golpe"
        )
        assert(consultarFrente():Dot(Vector3.xAxis) < 0.999, "Servidor limita giro por tempo")
        frenteAnterior = consultarFrente()
        servico.AjustarDirecao(jogador, -Vector3.xAxis, identificadorAtual)
        servico.AjustarDirecao(jogador, Vector3.new(0 / 0, 0, 0), identificadorAtual)
        servico.AjustarDirecao(jogador, -Vector3.xAxis, identificadorAtual - 1)
        assert(
            consultarFrente() == frenteAnterior,
            "Pacotes rapidos, invalidos ou antigos nao alteram orientacao"
        )
        avancar(0.63)
        assert(
            atributos.DashEmAtaque and not atributos.GiroRecuperacaoDash,
            "Fim do impulso bloqueia deslocamento durante golpe ativo"
        )
        avancar(0.84)
        assert(
            eventos.DashRecuperacao == 1
                and estado.Action == "Dodging"
                and atributos.GiroRecuperacaoDash
        )
        avancar(1.35)
        assert(estado.Action == "Idle" and eventos.DashEncerrado == 1)
        frenteAnterior = consultarFrente()
        servico.AjustarDirecao(jogador, -Vector3.xAxis, identificadorAtual)
        assert(consultarFrente() == frenteAnterior, "Dash encerrado ignora direcao atrasada")
        assert(not atributos.GiroRecuperacaoDash and not atributos.DashEmAtaque)
        assert(
            raiz.Position == Vector3.zero,
            "Obstaculo pode impedir todo o percurso sem correcao de posicao"
        )
        ambiente.Tempo = 3
        assert(servico.Tentar(jogador, Vector3.xAxis, "Direita", estado, function()
            return true
        end, 2))
        assert(servico.PermiteAtaque(jogador, estado))
        servico.RegistrarAtaque(jogador, estado)
        estado.Generation += 1
        estado.Action = "Attacking"
        estado.ActionEndsAt = 3.55
        avancar(3.1)
        avancar(3.36)
        assert(estado.Action == "Attacking", "Fim do dash curto nao cancela o golpe sobreposto")
        assert(servico.ObterFimDash(jogador, estado) == nil)
        resultadoAcerto = true
        ambiente.Tempo = 6
        estado.Action = "Idle"
        estado.ActionEndsAt = 0
        assert(servico.Tentar(jogador, Vector3.zAxis, "Frente", estado, function()
            return true
        end, 3))
        avancar(6.4)
        avancar(6.62)
        assert(aposHitbox)
        local concluirAcerto = aposHitbox :: (boolean) -> ()
        concluirAcerto(true)
        avancar(6.75)
        assert(
            atributos.GiroRecuperacaoDash and estado.Action == "Dodging",
            "Frontal acertado libera giro no trecho final da animacao"
        )
        avancar(6.85)
        assert(
            estado.Action == "Idle"
                and not atributos.DashEmAtaque
                and not atributos.GiroRecuperacaoDash
        )
        temContato = true
        ambiente.Tempo = 12
        estado.Action = "Idle"
        estado.ActionEndsAt = 0
        aposHitbox = nil
        assert(servico.Tentar(jogador, Vector3.zAxis, "Frente", estado, function()
            return true
        end, 4))
        local antes = quantidadeHitboxes
        avancar(12.12)
        assert(
            atributos.DashEmAtaque and not aposHitbox,
            "Alvo proximo encerra avanco antes do prazo nominal"
        )
        avancar(12.25)
        assert(quantidadeHitboxes == antes, "Contato nao concede dano imediato")
        avancar(12.34)
        assert(quantidadeHitboxes == antes + 1)
        avancar(12.55)
        avancar(12.56)
        assert(estado.Action == "Idle", "Contato cedo tambem conclui a animacao cedo")
        temContato = false
        resultadoAcerto = false
        assert(not servico.Tentar(jogador, Vector3.new(0 / 0, 0, 1), "Frente", estado, function()
            return true
        end, 3))
        for indice, modalidade in { "Direita", "Esquerda", "Tras", "Frente" } do
            local inicio = 10 + indice * 10
            ambiente.Tempo = inicio
            estado.Action = "Idle"
            estado.ActionEndsAt = 0
            assert(
                servico.Tentar(jogador, Vector3.zAxis, modalidade, estado, function()
                    return true
                end, 10 + indice),
                "Todos os dashes aceitam personagem no ar"
            )
            servico.Liberar(jogador)
        end
        ambiente.Tempo = 90
        estado.Action = "Idle"
        estado.ActionEndsAt = 0
        estado.RecargasDash.Curto = 999
        assert(not servico.Tentar(jogador, Vector3.zAxis, "Frente", estado, function()
            return true
        end, 19, true), "Evasivo não pode chamar o frontal")
        assert(
            servico.Tentar(jogador, Vector3.xAxis, "Esquerda", estado, function()
                return true
            end, 20, true),
            "Evasivo deve chamar imediatamente o dash lateral existente"
        )
        assert(
            estado.RecargasDash.Curto > 90 and estado.RecargasDash.Curto < 999,
            "O dash chamado pelo evasivo deve registrar a recarga normal"
        )
        servico.Liberar(jogador)
        atributos.RecuperandoCombo = true
        estado.ActionEndsAt = 0
        ambiente.Tempo = 100
        assert(not servico.Tentar(jogador, Vector3.zAxis, "Tras", estado, function()
            return true
        end, 20), "Recuperacao impede dash mesmo com prazo externo expirado")
    end)
    modulo:Destroy()
    assert(sucesso, erro)
end

--!strict

return function()
    local armazenamento = game:GetService("ReplicatedStorage")
    local regras = require(armazenamento.Shared.Combat.RegrasEfeitosCombate)
    assert(regras.EventoAtual(10, 10.5) and not regras.EventoAtual(8, 10))
    assert(not regras.EventoAtual(0 / 0, 10) and not regras.EventoAtual(math.huge, 10))
    assert(
        regras.ObterQuantidade(nil) == 1
            and regras.ObterQuantidade(9.9) == 9
            and regras.ObterQuantidade(1000) == 100
    )
    assert(
        regras.ObterSomAcerto(false) == "Acerto" and regras.ObterSomAcerto(true) == "AcertoForte"
    )
    assert(regras.PodeEmitirCorrida(true, "Idle", true, 24, false))
    assert(not regras.PodeEmitirCorrida(true, "Idle", false, 24, false))
    assert(not regras.PodeEmitirCorrida(true, "Dodging", true, 120, false))
    assert(not regras.PodeEmitirCorrida(true, "Idle", true, 0, false))
    assert(not regras.PodeEmitirCorrida(true, "Idle", true, 24, true))
    local modelos = armazenamento.EfeitosCombateKit
    for _, objeto in modelos:GetDescendants() do
        assert(not objeto:IsA("LuaSourceContainer"), "Assets nao importam scripts do kit")
        if objeto:IsA("ParticleEmitter") then
            assert(not objeto.Enabled, "Modelos nao emitem continuamente")
        end
    end
    local kit = workspace:FindFirstChild("Battlegrounds Combat System Kit")
    if kit then
        for _, objeto in kit:GetDescendants() do
            if objeto:IsA("ParticleEmitter") then
                assert(not objeto.Enabled, "Kit nao polui o mapa")
            elseif objeto:IsA("BaseScript") then
                assert(
                    not objeto.Enabled,
                    "Scripts de referencia nao executam junto com o combate ativo"
                )
            end
        end
    end
    local temporario = Instance.new("Folder")
    temporario.Name = "TesteEfeitosCombate"
    temporario.Parent = game.ServerStorage
    local controlador: any = nil
    local jogador: any = {}
    local sucesso, erro = pcall(function()
        local personagem = Instance.new("Model")
        personagem.Parent = temporario
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Parent = personagem
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        jogador.Character = personagem
        local removidos = Instance.new("BindableEvent")
        removidos.Parent = temporario
        local atualizar: any = nil
        local atributos: { [string]: any } = { Correndo = true, CombatAction = "Idle" }
        jogador.GetAttribute = function(_eu: any, nome: string)
            return atributos[nome]
        end
        local ambiente: any = { Tempo = 10, Sons = {}, Emissoes = 0, Limpeza = {} }
        ambiente.Jogador = jogador
        ambiente.Mundo = {
            CurrentCamera = { CFrame = CFrame.identity },
            GetServerTimeNow = function()
                return ambiente.Tempo
            end,
        }
        ambiente.Tremores = 0
        ambiente.EfeitosEspada = { Golpe = function() end }
        ambiente.Tremor = {
            Disparar = function()
                ambiente.Tremores += 1
            end,
            Parar = function() end,
        }
        ambiente.Jogadores = {
            LocalPlayer = jogador,
            GetPlayers = function()
                return { jogador }
            end,
            PlayerRemoving = removidos.Event,
        }
        ambiente.Ciclo = {
            Heartbeat = {
                Connect = function(_eu: any, retorno: any)
                    atualizar = retorno
                    return {
                        Disconnect = function()
                            atualizar = nil
                        end,
                    }
                end,
            },
        }
        ambiente.Detritos = {
            AddItem = function(_eu: any, objeto: Instance, tempo: number)
                table.insert(ambiente.Limpeza, { Objeto = objeto, Tempo = tempo })
            end,
        }
        local receber: any = nil
        ambiente.Remoto = {
            OnClientEvent = {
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

        local function enviar(...: any)
            if receber then
                receber(...)
            end
        end
        ambiente.ReproduzirSom = function(som: Sound)
            table.insert(ambiente.Sons, som.Name)
        end
        ambiente.Emitir = function(_emissor: ParticleEmitter, quantidade: number)
            ambiente.Emissoes += quantidade
        end
        local fonte =
            game:GetService("ReplicatedStorage").Client.Controllers.ControladorEfeitosCombate.Source
        for _, nome in { "Jogadores", "Mundo", "Ciclo", "Detritos", "Tremor", "EfeitosEspada" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        fonte = fonte:gsub(
            "personagem:IsDescendantOf%(Mundo%)",
            "personagem:IsDescendantOf(ambiente.Recipiente)"
        )
        fonte =
            fonte:gsub("pastaLocal%.Parent%s*=%s*Mundo", "pastaLocal.Parent = ambiente.Recipiente")
        fonte = fonte:gsub("humanoide%.FloorMaterial%s*~=%s*Enum%.Material%.Air", "ambiente.NoChao")
        fonte = fonte:gsub(
            'typeof%(dado%)%s*~=%s*"Instance"%s+or%s+not%s+dado:IsA%("Player"%)',
            "dado ~= ambiente.Jogador"
        )
        fonte = fonte:gsub(
            'local remoto%s*=%s*Armazenamento:WaitForChild%("Remotes"%):WaitForChild%("RequestAbility"%)%s*::%s*RemoteEvent',
            "local remoto = ambiente.Remoto"
        )
        fonte = fonte:gsub("som:Play%(%)", "ambiente.ReproduzirSom(som)")
        fonte = fonte:gsub(
            'objeto:Emit%(Regras.ObterQuantidade%(objeto:GetAttribute%("EmitCount"%)%)%)',
            'ambiente.Emitir(objeto,Regras.ObterQuantidade(objeto:GetAttribute("EmitCount")))'
        )
        ambiente.Recipiente = temporario
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        controlador = require(modulo)(ambiente)
        controlador.Iniciar()
        controlador.Iniciar()
        enviar("EfeitoCombate", "Golpe", personagem, 4, 10, 1)
        assert(#ambiente.Sons == 1 and ambiente.Sons[1] == "Golpe")
        enviar("EfeitoCombate", "Golpe", personagem, 4, 10, 1)
        assert(#ambiente.Sons == 1, "Confirmacao duplicada nao repete som")
        assert(ambiente.Tremores == 1, "Confirmacao duplicada nao repete tremor")
        enviar("EfeitoAcerto", personagem, personagem, true, "Normal", 8)
        assert(ambiente.Emissoes == 0, "Acerto obsoleto nao cria particulas")
        enviar("EfeitoAcerto", personagem, personagem, true, "Normal", 10)
        assert(ambiente.Emissoes > 0 and ambiente.Sons[2] == "AcertoForte")
        local pasta = assert(temporario:FindFirstChild("EfeitosCombateLocais"))
        local corte = assert(pasta:FindFirstChild("EfeitoCorte"))
        assert(corte:FindFirstChild("Corte"), "Acerto usa Blade Hit exportado como Corte")
        for _, objeto in corte:GetDescendants() do
            if objeto:IsA("BasePart") then
                assert(not objeto.Anchored and not objeto.CanCollide and objeto.Massless)
            end
            if objeto:IsA("WeldConstraint") then
                assert(objeto.Part0 == raiz, "Particulas acompanham o alvo")
            end
        end
        enviar("EfeitoCombate", "Bloqueio", personagem, nil, 10)
        assert(pasta:FindFirstChild("EfeitoBloqueio") and ambiente.Sons[3] == "Bloqueio")
        local quantidade = pasta:GetChildren()
        enviar("EfeitoCombate", "Golpe", personagem, 1, 8, 2)
        assert(#pasta:GetChildren() == #quantidade, "Evento vencido nao cria efeito nem som")
        enviar("DashIniciado", jogador, "Direita", 10, 5, nil, personagem)
        local sons = #ambiente.Sons
        assert(
            ambiente.Sons[sons] ~= "Dash" and not pasta:FindFirstChild("EfeitoDash"),
            "Lateral nao reproduz som nem particulas de dash"
        )
        enviar("DashIniciado", jogador, "Direita", 10, 5, nil, personagem)
        enviar("DashIniciado", jogador, "Direita", 10, 4, nil, personagem)
        assert(
            #ambiente.Sons == sons,
            "Dash confirmado nao duplica efeito nem aceita identificador antigo"
        )
        enviar("DashEncerrado", jogador, "Direita", 10, 5, "Interrompido", personagem)
        assert(#ambiente.Limpeza > 0, "Efeitos e sons possuem prazo de limpeza")
        local emissoesAntes = ambiente.Emissoes
        enviar("DashIniciado", jogador, "Frente", 10, 6, nil, personagem)
        assert(
            #ambiente.Sons == sons
                and ambiente.Emissoes == emissoesAntes
                and not pasta:FindFirstChild("EfeitoDash"),
            "Frontal nao emite particulas de dash"
        )
        enviar("DashIniciado", jogador, "Esquerda", 10, 7, nil, personagem)
        assert(
            #ambiente.Sons == sons and ambiente.Emissoes == emissoesAntes,
            "Ambos os laterais permanecem sem som e particulas"
        )
        enviar("DashIniciado", jogador, "Tras", 10, 8, nil, personagem)
        sons += 1
        assert(
            #ambiente.Sons == sons
                and ambiente.Sons[sons] == "Dash"
                and ambiente.Emissoes == emissoesAntes,
            "Recuo conserva apenas seu som"
        )
        ambiente.NoChao = true
        raiz.AssemblyLinearVelocity = Vector3.new(24, 0, 0)
        atualizar(0.1)
        assert(
            not pasta:FindFirstChild("EfeitoCorrida"),
            "Corrida nao cria particulas mesmo correndo no chao"
        )
        local filhosAntes = #pasta:GetChildren()
        atualizar(0.1)
        assert(
            #pasta:GetChildren() == filhosAntes,
            "Corrida permanece sem efeitos nos quadros seguintes"
        )
        ambiente.NoChao = false
        atualizar(0.1)
        assert(not pasta:FindFirstChild("EfeitoCorrida"), "Salto nao cria efeitos de corrida")
        local anteriores = ambiente.Emissoes
        enviar("EfeitoAcerto", personagem, personagem, false, "Normal", 10, "Arcano")
        assert(ambiente.Emissoes == anteriores, "Magia nao usa efeito de lamina")
        controlador.Parar()
        assert(not pasta.Parent, "Parar remove efeitos locais")
        for _, objeto in raiz:GetChildren() do
            assert(not objeto:IsA("Sound"), "Parar remove sons presos ao personagem")
        end
        enviar("EfeitoAcerto", personagem, personagem, false, "Normal", 10)
        assert(#ambiente.Sons == sons, "Controlador parado desconecta os eventos")
    end)
    if controlador then
        controlador.Parar()
    end
    temporario:Destroy()
    assert(sucesso, erro)
end

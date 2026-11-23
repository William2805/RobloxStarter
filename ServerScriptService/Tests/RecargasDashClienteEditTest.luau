--!strict

return function()
    local modulo = Instance.new("ModuleScript")
    local fonte = game:GetService("ReplicatedStorage").Client.Controllers.DodgeController.Source
    for _, nome in
        {
            "Acoes",
            "Jogadores",
            "Ciclo",
            "Mundo",
            "Entrada",
            "Animador",
            "Ataques",
            "Movimento",
            "remoto",
            "Preparador",
        }
    do
        fonte =
            fonte:gsub("local " .. nome .. " = [^\n]+", "local " .. nome .. " = ambiente." .. nome)
    end
    fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo"):gsub("task.delay%(", "ambiente.Adiar(")
    modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
    modulo.Parent = game.ServerStorage
    local controlador: any = nil
    local sucesso, erro = pcall(function()
        local entrada: any = nil
        local receber: any = nil
        local solicitacoes: { any } = {}
        local adiados: { any } = {}
        local ocupado = false
        local sinal = {
            Connect = function()
                return { Disconnect = function() end }
            end,
        }
        local humanoide: any = { Health = 100, Sit = false, MoveDirection = Vector3.zero }
        local personagem: any = {
            FindFirstChildOfClass = function()
                return humanoide
            end,
            FindFirstChild = function()
                return nil
            end,
        }
        local interfaceJogador = Instance.new("Folder")
        local scriptsJogador = { WaitForChild = function() return nil end }
        local jogador: any = {
            Character = personagem,
            CharacterRemoving = sinal,
            WaitForChild = function(_jogador: any, nome: string)
                return if nome == "PlayerGui" then interfaceJogador else scriptsJogador
            end,
            GetAttribute = function(_jogador: any, nome: string)
                return if nome == "CombatAction" then "Idle" else false
            end,
        }
        local ambiente: any = { Tempo = 10 }
        ambiente.Adiar = function(_duracao: number, retorno: any)
            table.insert(adiados, retorno)
        end
        ambiente.Acoes = {
            BindAction = function(_acoes: any, _nome: string, retorno: any)
                entrada = retorno
            end,
            SetTitle = function() end,
            SetPosition = function() end,
            UnbindAction = function() end,
        }
        ambiente.Jogadores = { LocalPlayer = jogador, PlayerRemoving = sinal }
        ambiente.Ciclo = { Heartbeat = sinal }
        ambiente.Mundo = {
            CurrentCamera = { CFrame = CFrame.identity },
            GetServerTimeNow = function()
                return 100 + ambiente.Tempo
            end,
        }
        ambiente.Entrada = {
            GetFocusedTextBox = function()
                return nil
            end,
        }
        ambiente.Animador = {
            EstaOcupado = function()
                return ocupado
            end,
            Registrar = function()
                ocupado = true
            end,
            Parar = function()
                ocupado = false
            end,
            PararTodos = function()
                ocupado = false
            end,
        }
        ambiente.Ataques = {
            EstaOcupado = function()
                return false
            end,
            ReiniciarCombo = function() end,
        }
        ambiente.Movimento = { Iniciar = function() end, Parar = function() end }
        ambiente.Preparador = {
            EstaPronto = function()
                return true
            end,
        }
        ambiente.remoto = {
            OnClientEvent = {
                Connect = function(_evento: any, retorno: any)
                    receber = retorno
                    return { Disconnect = function() end }
                end,
            },
            FireServer = function(
                _remoto: any,
                acao: string,
                _direcao: Vector3,
                modalidade: string,
                identificador: number
            )
                table.insert(
                    solicitacoes,
                    { Acao = acao, Modalidade = modalidade, Identificador = identificador }
                )
            end,
        }
        controlador = require(modulo)(ambiente)
        controlador.Iniciar()

        local function tentar(movimento: Vector3)
            humanoide.MoveDirection = movimento
            entrada("RUM_Dodge", Enum.UserInputState.Begin)
        end
        tentar(Vector3.zero)
        assert(#solicitacoes == 1 and solicitacoes[1].Modalidade == "Frente")
        receber("DashResposta", jogador, "Frente", 110, 1, true, personagem)
        receber("DashEncerrado", jogador, "Frente", 110, 1, "Concluido", personagem)
        ambiente.Tempo = 10.3
        tentar(Vector3.xAxis)
        assert(#solicitacoes == 2, "Frontal nao bloqueia recarga lateral")
        receber("DashResposta", jogador, "Direita", 110.3, 2, false, personagem)
        tentar(Vector3.zero)
        assert(#solicitacoes == 2, "Rejeicao lateral nao restaura recarga frontal")
        tentar(-Vector3.xAxis)
        assert(#solicitacoes == 3, "Rejeicao restaura o grupo curto")
        adiados[3]()
        tentar(Vector3.zero)
        assert(#solicitacoes == 3, "Timeout lateral nao restaura recarga frontal")
        tentar(Vector3.zAxis)
        assert(#solicitacoes == 4 and solicitacoes[4].Modalidade == "Tras")
        receber("DashResposta", jogador, "Tras", 110.3, 4, true, personagem)
        receber("DashEncerrado", jogador, "Tras", 110.3, 4, "Concluido", personagem)
        ambiente.Tempo = 12.299
        tentar(Vector3.xAxis)
        assert(#solicitacoes == 4)
        ambiente.Tempo = 12.3
        tentar(Vector3.xAxis)
        assert(#solicitacoes == 5, "Laterais e traseiro compartilham dois segundos")
        receber("DashResposta", jogador, "Direita", 112.3, 5, false, personagem)
        ambiente.Tempo = 15
        tentar(Vector3.zero)
        assert(#solicitacoes == 6, "Frontal fica disponivel em cinco segundos")
    end)
    if controlador then
        controlador.Parar()
    end
    modulo:Destroy()
    assert(sucesso, erro)
end

--!strict

return function()
    local fonte = game.ReplicatedStorage.Client.Controllers.DodgeController.Source
    local inicio = assert(fonte:find("local function processarEsquiva", 1, true))
    local fim = assert(fonte:find("function ControladorEsquiva.Iniciar", inicio, true))
    local modulo = Instance.new("ModuleScript")
    modulo.Source = [[
return function(ambiente)
    local Entrada = ambiente.Entrada
    local Jogadores = { LocalPlayer = ambiente.Jogador }
    local Mundo = { GetServerTimeNow = function() return 100 end }
    local Regras = ambiente.Regras
    local obterFrente = function() return ambiente.Frente end
    local controlesMovimento = ambiente.Controles
    local proximaSolicitacao = 0
    local remoto = { FireServer = function(_, acao, direcao, modalidade)
        table.insert(ambiente.Solicitacoes, { Acao = acao, Direcao = direcao, Modalidade = modalidade })
    end }
]] .. fonte:sub(inicio, fim - 1) .. "\nreturn processarEsquiva\nend"
    modulo.Parent = game.ServerStorage
    local regras = game.ReplicatedStorage.Shared.Combat.RegrasDash:Clone()
    regras.Parent = game.ReplicatedStorage.Shared.Combat
    local sucesso, erro = pcall(function()
        local tecla: Enum.KeyCode? = nil
        local movimento = Vector3.zero
        local humanoide = { Health = 100, MoveDirection = Vector3.zero }
        local personagem = {
            FindFirstChildOfClass = function()
                return humanoide
            end,
            GetAttribute = function()
                return false
            end,
        }
        local jogador = {
            Character = personagem,
            GetAttribute = function(_, nome)
                return if nome == "Ragdoll" then true else nil
            end,
        }
        local ambiente = {
            Jogador = jogador,
            Regras = require(regras),
            Solicitacoes = {},
            Frente = -Vector3.zAxis,
            Entrada = {
                GetFocusedTextBox = function()
                    return nil
                end,
                IsKeyDown = function(_, valor)
                    return valor == tecla
                end,
            },
            Controles = {
                GetMoveVector = function()
                    return movimento
                end,
            },
        }
        local processar = require(modulo)(ambiente)
        for _, caso in
            {
                { Tecla = Enum.KeyCode.A, Modalidade = "Esquerda", Direcao = -Vector3.xAxis },
                { Tecla = Enum.KeyCode.D, Modalidade = "Direita", Direcao = Vector3.xAxis },
                { Tecla = Enum.KeyCode.S, Modalidade = "Tras", Direcao = Vector3.zAxis },
            }
        do
            tecla = caso.Tecla
            processar("Teste", Enum.UserInputState.Begin)
            local solicitacao = ambiente.Solicitacoes[#ambiente.Solicitacoes]
            assert(
                solicitacao.Modalidade == caso.Modalidade and solicitacao.Direcao == caso.Direcao
            )
        end
        local quantidade = #ambiente.Solicitacoes
        tecla = Enum.KeyCode.W
        processar("Teste", Enum.UserInputState.Begin)
        tecla = nil
        processar("Teste", Enum.UserInputState.Begin)
        assert(
            #ambiente.Solicitacoes == quantidade,
            "Entrada frontal ou neutra não pode ativar evasivo"
        )
        movimento = Vector3.xAxis
        ambiente.Frente = Vector3.xAxis
        processar("Teste", Enum.UserInputState.Begin)
        local solicitacao = ambiente.Solicitacoes[#ambiente.Solicitacoes]
        assert(
            solicitacao.Modalidade == "Direita" and solicitacao.Direcao == Vector3.zAxis,
            "Controle analógico deve usar a orientação atual da câmera"
        )
    end)
    modulo:Destroy()
    regras:Destroy()
    assert(sucesso, tostring(erro))
    return true
end

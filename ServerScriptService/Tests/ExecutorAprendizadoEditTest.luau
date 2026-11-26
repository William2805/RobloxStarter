--!strict

local Executor = require(script.Parent.Parent.Services.Criaturas.ExecutorAcoesCriatura)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

local function exercitar(retorno: (any, any, any) -> ())
    local modelo = Instance.new("Model")
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Parent = modelo
    local alvo = modelo:Clone()
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = alvo
    alvo.HumanoidRootPart.Position = Vector3.new(0, 0, -6)
    local notificacoes = {}
    local controle: any = {
        Modelo = modelo,
        AtordoadoAte = 0,
        ProximoCombo = 0,
        EstaVivo = function()
            return true
        end,
        Dependencias = {
            ValidarAlvo = function()
                return true
            end,
        },
        Movimento = {
            Raiz = raiz,
            Parar = function() end,
            TemVisao = function()
                return true
            end,
        },
        Animador = { CancelarClipes = function() end, ReproduzirClipe = function() end },
        PararMovimento = function() end,
        AoEncerrarAcao = function(_, identificador, motivo)
            table.insert(notificacoes, { Identificador = identificador, Motivo = motivo })
        end,
    }
    local executor = Executor.Novo(controle)
    local sucesso, erro = pcall(retorno, executor, alvo, notificacoes)
    modelo:Destroy()
    alvo:Destroy()
    assert(sucesso, tostring(erro))
end

return function()
    return Apoio.Executar({
        LimpezaInternaNaoConcluiExperiencia = function()
            exercitar(function(executor, _, notificacoes)
                executor.IdentificadorExecucao = 11
                executor:Cancelar("Interno")
                assert(#notificacoes == 0)
                executor.IdentificadorExecucao = 12
                executor:Cancelar()
                executor:Cancelar()
                assert(#notificacoes == 1 and notificacoes[1].Identificador == 12)
                assert(notificacoes[1].Motivo == "Cancelada")
            end)
        end,
        ConclusaoDepoisDaRecarga = function()
            exercitar(function(executor, _, notificacoes)
                executor.IdentificadorExecucao = 13
                executor:FinalizarCombo()
                assert(#notificacoes == 1 and notificacoes[1].Motivo == "Concluida")
                assert(executor.Controlador.ProximoCombo > 0)
            end)
        end,
        DashTransfereIdentificadorAoCombo = function()
            exercitar(function(executor, alvo, notificacoes)
                local quantidade = 0
                executor.ComboM = function(_, vitima, identificador)
                    assert(vitima == alvo and identificador == 14)
                    quantidade += 1
                end
                executor.IdentificadorExecucao = 14
                executor:FinalizarDash(alvo)
                assert(quantidade == 1 and #notificacoes == 0)
            end)
        end,
        FlancoInviavelNotificaSemAtaque = function()
            exercitar(function(executor, alvo, notificacoes)
                alvo.HumanoidRootPart.Position = Vector3.new(0, 0, -30)
                executor.ComboM = function()
                    error("Não pode atacar fora do alcance")
                end
                executor.IdentificadorExecucao = 15
                executor:FinalizarDash(alvo)
                assert(#notificacoes == 1 and notificacoes[1].Motivo == "EtapaInviavel")
            end)
        end,
    })
end

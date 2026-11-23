--!strict

local Gestor = require(script.Parent.Parent.Services.GestorSalaChefe)

return function()
    local agora = 0
    local valido = true
    local entradas = 0
    local jogador: any = { Character = {} }
    local gestor = Gestor.novo({
        Agora = function()
            return agora
        end,
        ValidarInteracao = function()
            return valido
        end,
        PodeEntrar = function()
            return true
        end,
        Vincular = function() end,
        Desvincular = function() end,
        Preparar = function()
            entradas += 1
            return {}
        end,
        Transferir = function()
            return true
        end,
        Retornar = function()
            return true
        end,
        Limpar = function() end,
        AtualizarEstado = function() end,
        InformarFalha = function(falha: string)
            error(falha)
        end,
    })
    -- Ordem e intervalo observados em Play: End seguido de Triggered em ~1,92 s.
    assert(gestor:IniciarInteracao(jogador, false))
    agora = 1.922
    gestor:FinalizarInteracao(jogador)
    assert(gestor:ConcluirInteracao(jogador, false))
    assert(entradas == 0 and gestor.Fase == "Disponivel", "Rede nao pode antecipar o transporte")
    agora = 1.999
    gestor:Atualizar()
    assert(entradas == 0)
    agora = 2.03
    gestor:Atualizar()
    assert(entradas == 1 and gestor.Fase == "Combate", "Servidor completa os dois segundos e entra")
    -- O mesmo ajuste precisa funcionar na saida da arena.
    assert(gestor:IniciarInteracao(jogador, true))
    agora = 3.95
    gestor:FinalizarInteracao(jogador)
    assert(gestor:ConcluirInteracao(jogador, true) and gestor.Fase == "Combate")
    agora = 4.04
    gestor:Atualizar()
    assert(gestor.Fase == "Disponivel")
    assert(gestor:IniciarInteracao(jogador, false))
    -- 1,16 s: abaixo de DuracaoInteracao - AntecipacaoConclusaoInteracao (1,25 s).
    agora = 5.2
    gestor:FinalizarInteracao(jogador)
    assert(
        not gestor:ConcluirInteracao(jogador, false),
        "Interacao realmente curta continua rejeitada"
    )
    agora = 6
    assert(gestor:IniciarInteracao(jogador, false))
    agora = 7.92
    assert(gestor:ConcluirInteracao(jogador, false))
    valido = false
    gestor:Atualizar()
    valido = true
    agora = 8.1
    gestor:Atualizar()
    assert(entradas == 1, "Sair do alcance durante espera cancela entrada")
    agora = 9
    assert(gestor:IniciarInteracao(jogador, false))
    agora = 10.92
    assert(gestor:ConcluirInteracao(jogador, false))
    jogador.Character = {}
    agora = 11.1
    gestor:Atualizar()
    assert(entradas == 1, "Respawn invalida uma conclusao pendente")
    gestor:Parar()
end

--!strict

local Gestor = require(script.Parent.Parent.Services.GestorSalaChefe)
local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoSalasChefe)

return function()
    local agora = 0
    local valido = true
    local permitir = true
    local falhar = false
    local ocupado = false
    local recompensaOcupada = false
    local retornoPronto = true
    local simularPreservacao = false
    local movimentos = 0
    local limpezas, retornos, expulsoes, falhas = 0, 0, 0, 0
    local preservado: any = nil
    local gestor: any
    local jogador: any = { Character = {} }
    local outro: any = { Character = {} }
    local deps: any = {
        Agora = function()
            return agora
        end,
        ValidarInteracao = function()
            return valido
        end,
        PodeEntrar = function()
            return permitir and not ocupado
        end,
        Vincular = function()
            ocupado = true
        end,
        Desvincular = function()
            ocupado = false
        end,
        Preparar = function()
            assert(
                gestor.Fase == "Preparando" and not gestor:Entrar(outro),
                "Reserva precede preparacao"
            )
            if falhar then
                error("falha esperada")
            end
            return {}
        end,
        Transferir = function()
            return true
        end,
        MoverBau = function(identificador: string, portador: any)
            movimentos += 1
            assert(identificador == "bau-unico")
            preservado = portador
            return not recompensaOcupada, simularPreservacao and portador ~= nil
        end,
        Retornar = function()
            retornos += 1
            simularPreservacao = false
            return retornoPronto
        end,
        Expulsar = function()
            expulsoes += 1
        end,
        Limpar = function()
            limpezas += 1
        end,
        AtualizarEstado = function() end,
        InformarFalha = function()
            falhas += 1
        end,
    }
    gestor = Gestor.novo(deps)
    assert(not gestor:ConcluirInteracao(jogador, false), "Triggered sem Begin nao entra")
    assert(gestor:IniciarInteracao(jogador, false))
    agora = 1
    assert(not gestor:ConcluirInteracao(jogador, false), "Hold menor que dois segundos nao entra")
    assert(gestor:IniciarInteracao(jogador, false))
    agora = 4
    gestor:CancelarInteracao(jogador)
    assert(not gestor:ConcluirInteracao(jogador, false), "Hold interrompido nao entra")
    assert(gestor:IniciarInteracao(jogador, false))
    valido = false
    gestor:Atualizar()
    valido = true
    agora = 8
    assert(not gestor:ConcluirInteracao(jogador, false), "Sair do alcance invalida hold")
    assert(gestor:IniciarInteracao(jogador, false))
    jogador.Character = {}
    agora = 10
    assert(not gestor:ConcluirInteracao(jogador, false), "Respawn invalida hold anterior")
    permitir = false
    assert(not gestor:IniciarInteracao(jogador, false))
    permitir = true
    assert(gestor:IniciarInteracao(jogador, false))
    assert(gestor:IniciarInteracao(outro, false))
    agora = 12
    assert(gestor:ConcluirInteracao(jogador, false))
    assert(
        gestor.Ocupante == jogador and not gestor:ConcluirInteracao(outro, false),
        "Somente um jogador entra"
    )
    assert(not gestor:IniciarInteracao(outro, true), "Somente ocupante usa saida")
    local antiga = gestor.Geracao
    gestor:Encerrar("Morte")
    assert(gestor.Fase == "Disponivel" and not ocupado and limpezas == 1)
    gestor:Vencer(antiga, 15, "bau-unico")
    assert(gestor.Fase == "Disponivel", "Morte antiga nao cria vitoria")
    falhar = true
    assert(not gestor:Entrar(jogador))
    falhar = false
    assert(
        gestor.Fase == "Disponivel" and falhas == 1 and not ocupado,
        "Preparacao falha libera reserva"
    )
    assert(gestor:Entrar(jogador))
    gestor:Encerrar("Saida")
    assert(gestor.Fase == "Disponivel", "Desistencia reinicia sem recarga")
    assert(gestor:Entrar(jogador))
    gestor:Vencer(gestor.Geracao, 15, "bau-unico")
    local prazo = gestor.Prazo
    gestor:Vencer(gestor.Geracao, 99, "duplicado")
    assert(
        gestor.Prazo == prazo and gestor.Bau == "bau-unico",
        "Vitoria nao duplica nem renova premio"
    )
    gestor:Encerrar("Saida")
    assert(preservado == jogador and gestor.Fase == "Recarga" and expulsoes == 0)
    assert(not gestor:Entrar(outro))
    agora += 15
    gestor:Atualizar()
    assert(gestor.Fase == "Disponivel")
    assert(gestor:Entrar(jogador))
    gestor:Vencer(gestor.Geracao, 20, "bau-unico")
    recompensaOcupada = true
    agora += 30
    gestor:Atualizar()
    local antes = limpezas
    assert(
        gestor.Fase == "Encerrando" and ocupado and preservado == nil,
        "Prazo aguarda coleta reservada"
    )
    assert(not gestor:IniciarInteracao(jogador, true) and not gestor:Entrar(outro))
    recompensaOcupada = false
    retornoPronto = false
    gestor:Atualizar()
    assert(limpezas == antes and gestor.Fase == "Encerrando", "Nao apaga arena antes do retorno")
    retornoPronto = true
    gestor:Atualizar()
    gestor:Atualizar()
    assert(
        expulsoes == 1 and limpezas == antes + 1 and gestor.Fase == "Recarga",
        "Expulsao e limpeza unicas"
    )
    agora += 20
    gestor:Atualizar()
    assert(gestor:Entrar(jogador))
    gestor:Vencer(gestor.Geracao, 15, "bau-unico")
    gestor:Encerrar("Desconexao")
    assert(preservado == nil and gestor.Fase == "Recarga")
    agora += 15
    gestor:Atualizar()
    assert(gestor:Entrar(jogador))
    assert(gestor:IniciarInteracao(jogador, true))
    agora += 2
    gestor:FinalizarInteracao(jogador)
    assert(
        gestor:ConcluirInteracao(jogador, true) and gestor.Fase == "Disponivel",
        "End antes de Triggered nao rejeita hold completo"
    )
    assert(gestor:Entrar(jogador))
    gestor:Vencer(gestor.Geracao, 15, "bau-unico")
    simularPreservacao = true
    local movimentosAntes = movimentos
    gestor:Encerrar("Saida")
    assert(
        movimentos == movimentosAntes + 2 and gestor.Fase == "Recarga",
        "Bau solto durante retorno e revalidado antes da limpeza"
    )
    agora += 15
    gestor:Atualizar()
    assert(gestor:Entrar(jogador))
    assert(
        gestor:Parar() and not gestor:Entrar(outro),
        "Parada encerra ocupacao e invalida entradas"
    )
    assert(
        retornos > 0
            and Configuracao.VelocidadeExpulsao == 80
            and Configuracao.ElevacaoExpulsao == 25
            and Configuracao.DuracaoRagdollExpulsao == 3
            and Configuracao.PrazoRecompensa == 30
    )
    -- Ping alto: End/Triggered chegam comprimidos; a entrada ainda exige 2 s no relogio do servidor.
    local relogioPendente = 0
    local depsPendente: any = {
        Agora = function()
            return relogioPendente
        end,
        ValidarInteracao = function()
            return true
        end,
        PodeEntrar = function()
            return true
        end,
        Vincular = function() end,
        Desvincular = function() end,
        Preparar = function()
            return {}
        end,
        Transferir = function()
            return true
        end,
        MoverBau = function()
            return true, false
        end,
        Retornar = function()
            return true
        end,
        Expulsar = function() end,
        Limpar = function() end,
        AtualizarEstado = function() end,
        InformarFalha = function() end,
    }
    local pendente: any = Gestor.novo(depsPendente)
    local jogadorPendente: any = { Character = {} }
    relogioPendente = 10
    assert(pendente:IniciarInteracao(jogadorPendente, false))
    relogioPendente = 11.3
    pendente:FinalizarInteracao(jogadorPendente)
    assert(
        pendente:ConcluirInteracao(jogadorPendente, false),
        "Triggered em t+1,3 (jitter 0,7 s) e aceito como pendente"
    )
    assert(pendente.Fase == "Disponivel", "Conclusao pendente nao entra antes dos 2 s do servidor")
    relogioPendente = 11.9
    pendente:Atualizar()
    assert(pendente.Fase == "Disponivel", "Atualizar em t+1,9 nao entra")
    relogioPendente = 12
    pendente:Atualizar()
    assert(pendente.Fase == "Combate", "Atualizar em t+2,0 completa a entrada")
    local rejeitado: any = Gestor.novo(depsPendente)
    local jogadorRejeitado: any = { Character = {} }
    relogioPendente = 20
    assert(rejeitado:IniciarInteracao(jogadorRejeitado, false))
    relogioPendente = 21.2
    assert(
        not rejeitado:ConcluirInteracao(jogadorRejeitado, false),
        "Triggered em t+1,2 (abaixo de 2 - 0,75 s) nao e aceito"
    )
    relogioPendente = 22
    rejeitado:Atualizar()
    assert(rejeitado.Fase == "Disponivel", "Interacao rejeitada nao e reativada pelo Atualizar")
    local limite: any = Gestor.novo(depsPendente)
    local jogadorLimite: any = { Character = {} }
    relogioPendente = 30
    assert(limite:IniciarInteracao(jogadorLimite, false))
    relogioPendente = 31.25
    assert(
        limite:ConcluirInteracao(jogadorLimite, false),
        "Limite exato de 2 - 0,75 s (1,25 s) e aceito como pendente"
    )
end

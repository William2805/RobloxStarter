--!strict

local Diagnostico = require(script.Parent.Parent.Services.Criaturas.DiagnosticoAprendizadoElemental)
local Painel = require(game.ReplicatedStorage.Client.UI.PainelAprendizadoElemental)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

return function()
    return Apoio.Executar({
        PublicadoSemPainelOuTransmissao = function()
            local transmissoes = 0
            local diagnostico = Diagnostico.Novo(false, function()
                return 0
            end, function()
                error("Não deve agendar")
            end, 0.5)
            assert(not diagnostico:Enviar({ Parent = true }, {
                FireClient = function()
                    transmissoes += 1
                end,
            }, {}))
            assert(transmissoes == 0)
            assert(not Painel.Iniciar({ EhStudio = false }))
        end,
        DuasAtualizacoesPorSegundo = function()
            local agora = 0
            local enviados = {}
            local agendados = {}
            local jogador = { Parent = true }
            local remoto = {
                FireClient = function(_, destinatario, evento, resumo)
                    assert(destinatario == jogador and evento == "DiagnosticoAprendizadoElemental")
                    table.insert(enviados, { Tempo = agora, Resumo = resumo })
                end,
            }
            local diagnostico = Diagnostico.Novo(true, function()
                return agora
            end, function(atraso, retorno)
                table.insert(agendados, { Atraso = atraso, Retorno = retorno })
            end, 0.5)
            assert(diagnostico:Enviar(jogador, remoto, {}))
            agora = 0.1
            assert(not diagnostico:Enviar(jogador, remoto, {}))
            assert(diagnostico:Enviar(jogador, remoto, { Encerrado = true }))
            assert(#enviados == 1 and #agendados == 1)
            Apoio.Proximo(agendados[1].Atraso, 0.4)
            agora = 0.5
            agendados[1].Retorno()
            assert(#enviados == 2 and enviados[2].Resumo.Encerrado)
        end,
        JogadorRemovidoNaoRecebeResumo = function()
            local jogador = { Parent = true }
            local enviarPendente = nil
            local enviados = 0
            local diagnostico = Diagnostico.Novo(true, function()
                return 0
            end, function(_, retorno)
                enviarPendente = retorno
            end, 0.5)
            local remoto = {
                FireClient = function()
                    enviados += 1
                end,
            }
            diagnostico:Enviar(jogador, remoto, {})
            diagnostico:Enviar(jogador, remoto, { Encerrado = true })
            jogador.Parent = false
            assert(enviarPendente)
            enviarPendente()
            assert(enviados == 1)
        end,
        ValorEsperadoSeparadoDeProbabilidade = function()
            local texto = Painel.FormatarResumo({
                Estado = "Perto:Misto:Alta",
                Padrao = "Misto",
                Estrategia = "Atacar",
                Etapa = 1,
                Acao = "Combo",
                Explorando = false,
                Exploracao = 0.1,
                Atualizacoes = 1,
                Recompensa = 0.5,
                Historico = {},
                Politica = {
                    { Estrategia = "Atacar", Valor = 2, Disponivel = true, Probabilidade = 0.9 },
                },
            })
            assert(texto:find("Q %+2%.000") and texto:find("P 90%.0%%"))
            assert(texto:find("não representa chance de vitória", 1, true))
        end,
    })
end

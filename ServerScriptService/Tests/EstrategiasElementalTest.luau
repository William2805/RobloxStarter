--!strict

local Criaturas = script.Parent.Parent.Services.Criaturas
local Estrategias = require(Criaturas.EstrategiasElemental)
local Aprendizado = require(Criaturas.AprendizadoElemental)
local Configuracao = require(Criaturas.ConfiguracaoAprendizadoElemental)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

local function preparar(passos: { string }): (any, any, any, any)
    local configuracao = table.clone(Configuracao)
    configuracao.Estrategias = { Teste = passos }
    local relogio = { Agora = 0 }
    local aprendiz = Aprendizado.Novo(configuracao, Apoio.CriarSorteio({ 0.99, 0 }))
    local estrategias = Estrategias.Novo(aprendiz, configuracao, function()
        return relogio.Agora
    end)
    local contexto = {
        Estado = "Inicial",
        Acoes = {
            Aproximar = true,
            Combo = true,
            Bloqueio = true,
            Reposicionar = true,
            DashCombo = true,
        },
    }
    return estrategias, aprendiz, relogio, contexto
end

return function()
    return Apoio.Executar({
        SequenciaEConclusaoUnica = function()
            local estrategias, aprendiz, relogio, contexto = preparar({ "Aproximar", "Combo" })
            local primeiro = estrategias:ObterPasso(contexto)
            assert(primeiro.Acao == "Aproximar" and primeiro.Iniciar)
            relogio.Agora = 0.59
            assert(not estrategias:ObterPasso(contexto).Iniciar)
            relogio.Agora = 0.6
            local segundo = estrategias:ObterPasso(contexto)
            assert(segundo.Acao == "Combo" and segundo.Iniciar)
            assert(estrategias:ObterPasso(contexto) == nil)
            estrategias:NotificarExecucao(segundo.Identificador + 1, "Concluida")
            assert(estrategias:ObterPasso(contexto) == nil)
            estrategias:NotificarExecucao(segundo.Identificador, "Concluida")
            assert(estrategias:ObterPasso(contexto).Acao == "Cancelar")
            estrategias:NotificarExecucao(segundo.Identificador, "Concluida")
            assert(aprendiz.Atualizacoes == 1)
        end,
        DashIncluiComboSemDuplicacao = function()
            local estrategias, aprendiz, _, contexto = preparar({ "DashCombo" })
            local passo = estrategias:ObterPasso(contexto)
            assert(passo.Acao == "DashCombo")
            assert(estrategias:ObterPasso(contexto) == nil)
            estrategias:NotificarExecucao(passo.Identificador, "Concluida")
            assert(estrategias:ObterPasso(contexto).Acao == "Cancelar")
            assert(aprendiz.Atualizacoes == 1)
        end,
        EtapaSeguinteInviavel = function()
            local estrategias, aprendiz, relogio, contexto = preparar({ "Aproximar", "Combo" })
            estrategias:ObterPasso(contexto)
            relogio.Agora = 0.6
            contexto.Acoes.Combo = false
            assert(estrategias:ObterPasso(contexto).Acao == "Cancelar")
            assert(aprendiz.Historico[1].Motivo == "EtapaInviavel")
        end,
        InterrupcaoECallbackAntigo = function()
            local estrategias, aprendiz, _, contexto = preparar({ "Combo" })
            local primeiro = estrategias:ObterPasso(contexto)
            estrategias:NotificarExecucao(primeiro.Identificador, "Cancelada")
            estrategias:ObterPasso(contexto)
            local segundo = estrategias:ObterPasso(contexto)
            estrategias:NotificarExecucao(primeiro.Identificador, "Concluida")
            assert(estrategias:ObterPasso(contexto) == nil)
            assert(segundo.Identificador ~= primeiro.Identificador and aprendiz.Atualizacoes == 1)
        end,
        LimiteDeOitoSegundos = function()
            local estrategias, aprendiz, relogio, contexto = preparar({ "Combo" })
            estrategias:ObterPasso(contexto)
            relogio.Agora = 8
            assert(estrategias:ObterPasso(contexto).Acao == "Cancelar")
            assert(aprendiz.Historico[1].Motivo == "LimiteTempo")
        end,
        RecompensaTemporal = function()
            local estrategias, aprendiz, relogio, contexto = preparar({ "Combo" })
            local passo = estrategias:ObterPasso(contexto)
            relogio.Agora = 0.6
            assert(estrategias:Recompensar(1, passo.Identificador))
            assert(not estrategias:Recompensar(100, passo.Identificador + 1))
            relogio.Agora = 1.2
            estrategias:Recompensar(1, passo.Identificador)
            estrategias:Finalizar(contexto, true, "Vitoria")
            local tempo = -0.01 * 0.6 * (0.95 ^ 2 - 1) / math.log(0.95)
            Apoio.Proximo(aprendiz.Historico[1].Recompensa, 0.95 + 0.95 ^ 2 + tempo)
            estrategias:Finalizar(contexto, true, "Vitoria")
            assert(aprendiz.Atualizacoes == 1)
        end,
        DescartarNaoEhDerrota = function()
            local estrategias, aprendiz, _, contexto = preparar({ "Combo" })
            estrategias:ObterPasso(contexto)
            estrategias:Recompensar(-1)
            estrategias:Limpar()
            assert(aprendiz.Atualizacoes == 0 and estrategias.Ativa == nil)
        end,
    })
end

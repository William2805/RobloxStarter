--!strict

local Criaturas = script.Parent.Parent.Services.Criaturas
local Aprendizado = require(Criaturas.AprendizadoElemental)
local Configuracao = require(Criaturas.ConfiguracaoAprendizadoElemental)
local ComportamentoAnterior = require(Criaturas.ComportamentoElemental)

-- Ambiente sintético: resultados controlados, sem personagem, animação ou física.
return function()
    local aprendiz = Aprendizado.Novo(Configuracao, Random.new(527))
    local disponiveis = { Atacar = true, Flanquear = true, Guardar = true, Reposicionar = true }
    local resultados = {}
    for fase = 1, 2 do
        local semente = 527 + fase
        aprendiz.Sorteio = Random.new(semente)
        local recompensas = if fase == 1
            then { Atacar = 1, Flanquear = -1, Guardar = -1, Reposicionar = -1 }
            else { Atacar = -1, Flanquear = 1, Guardar = -1, Reposicionar = -1 }
        for _ = 1, 160 do
            local decisao = aprendiz:Escolher("Perto:Misto:Alta", disponiveis)
            assert(decisao)
            aprendiz:Atualizar({
                EstadoInicial = "Perto:Misto:Alta",
                Estrategia = decisao.Estrategia,
                Recompensa = recompensas[decisao.Estrategia],
                Duracao = 0.6,
                EstadoFinal = "Perto:Misto:Alta",
                DisponiveisFinais = disponiveis,
                Terminal = false,
            })
        end
        -- Políticas com geradores independentes e a mesma semente de avaliação.
        aprendiz.Sorteio = Random.new(semente)
        local sorteioAnterior = Random.new(semente)
        local recompensaAprendida = 0
        local recompensaAnterior = 0
        local melhores = 0
        local conversao = {
            Combo = "Atacar",
            Dash = "Flanquear",
            Bloqueio = "Guardar",
            Reposicionar = "Reposicionar",
        }
        for _ = 1, 80 do
            local decisao = aprendiz:Escolher("Perto:Misto:Alta", disponiveis)
            assert(decisao)
            local anterior =
                ComportamentoAnterior.Decidir(0, 6, true, true, sorteioAnterior:NextNumber())
            recompensaAprendida += recompensas[decisao.Estrategia]
            recompensaAnterior += recompensas[conversao[anterior]]
            melhores += if recompensas[decisao.Estrategia] > 0 then 1 else 0
        end
        assert(melhores >= 65, "A preferência deve acompanhar a inversão das recompensas")
        assert(
            recompensaAprendida > recompensaAnterior,
            "Comparação no mesmo ambiente e recompensas"
        )
        table.insert(resultados, {
            Fase = fase,
            Semente = semente,
            EscolhasFavoraveis = melhores,
            Avaliacoes = 80,
            RetornoAprendido = recompensaAprendida,
            RetornoAnterior = recompensaAnterior,
        })
    end
    return { Total = 2, Resultados = resultados }
end

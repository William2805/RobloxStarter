--!strict

local Criaturas = script.Parent.Parent.Services.Criaturas
local Aprendizado = require(Criaturas.AprendizadoElemental)
local Configuracao = require(Criaturas.ConfiguracaoAprendizadoElemental)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

local function atualizar(
    aprendiz: any,
    estado: string,
    estrategia: string,
    recompensa: number,
    terminal: boolean?,
    disponiveis: any?,
    duracao: number?
)
    return aprendiz:Atualizar({
        EstadoInicial = estado,
        Estrategia = estrategia,
        Recompensa = recompensa,
        Duracao = duracao or 0.6,
        EstadoFinal = "Seguinte",
        DisponiveisFinais = disponiveis or {},
        Terminal = terminal ~= false,
    })
end

return function()
    return Apoio.Executar({
        InicioNeutro = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            for _, opcao in aprendiz:ObterPolitica("Estado", { Atacar = true, Guardar = true }) do
                assert(opcao.Valor == 0)
                Apoio.Proximo(opcao.Probabilidade, if opcao.Disponivel then 0.5 else 0)
            end
        end,
        AtualizacaoTerminal = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            atualizar(aprendiz, "Seguinte", "Atacar", 100)
            atualizar(aprendiz, "Inicial", "Atacar", 2, true, { Atacar = true })
            Apoio.Proximo(aprendiz:ObterValor("Inicial", "Atacar"), 0.6)
        end,
        DescontoPorDuracao = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            atualizar(aprendiz, "Seguinte", "Atacar", 2)
            atualizar(aprendiz, "Inicial", "Atacar", 0, false, { Atacar = true }, 1.2)
            Apoio.Proximo(aprendiz:ObterValor("Inicial", "Atacar"), 0.3 * 0.95 ^ 2 * 0.6)
        end,
        FuturoNegativoEMascara = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            atualizar(aprendiz, "Seguinte", "Atacar", -1)
            atualizar(aprendiz, "Seguinte", "Guardar", 100)
            atualizar(aprendiz, "Inicial", "Atacar", 0, false, { Atacar = true, Guardar = false })
            Apoio.Proximo(aprendiz:ObterValor("Inicial", "Atacar"), -0.3 * 0.95 * 0.3)
        end,
        ExploracaoUniforme = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0, 0.99 }))
            atualizar(aprendiz, "Estado", "Atacar", 10)
            local decisao = aprendiz:Escolher("Estado", { Atacar = true, Guardar = true })
            assert(decisao and decisao.Explorando and decisao.Estrategia == "Guardar")
        end,
        EmpateUniforme = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0.99 }))
            local decisao = aprendiz:Escolher("Estado", { Atacar = true, Guardar = true })
            assert(decisao and not decisao.Explorando and decisao.Estrategia == "Guardar")
        end,
        NenhumaOpcao = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            assert(aprendiz:Escolher("Estado", {}) == nil)
        end,
        ProbabilidadeNaoEhValorQ = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0.99, 0 }))
            atualizar(aprendiz, "Estado", "Atacar", 10)
            local soma = 0
            for _, opcao in aprendiz:ObterPolitica("Estado", { Atacar = true, Guardar = true }) do
                soma += opcao.Probabilidade
                if opcao.Estrategia == "Atacar" then
                    Apoio.Proximo(opcao.Probabilidade, 0.83)
                    assert(opcao.Valor == 3)
                end
            end
            Apoio.Proximo(soma, 1)
        end,
        HistoricoLimitadoEExploracaoMinima = function()
            local aprendiz = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            for _ = 1, 40 do
                atualizar(aprendiz, "Estado", "Atacar", 1)
            end
            local resumo = aprendiz:ObterResumo("Estado", { Atacar = true })
            assert(#resumo.Historico == 20 and resumo.Historico[1].Numero == 21)
            Apoio.Proximo(resumo.Exploracao, 0.1)
            resumo.Historico[1].Novo = 999
            assert(aprendiz.Historico[1].Novo ~= 999, "Resumo não altera a memória")
        end,
        EncontrosIsoladosELimpeza = function()
            local primeiro = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            local segundo = Aprendizado.Novo(Configuracao, Apoio.CriarSorteio({ 0 }))
            atualizar(primeiro, "Estado", "Atacar", 1)
            assert(segundo:ObterValor("Estado", "Atacar") == 0)
            primeiro:Limpar()
            assert(primeiro:ObterValor("Estado", "Atacar") == 0 and primeiro.Atualizacoes == 0)
        end,
    })
end

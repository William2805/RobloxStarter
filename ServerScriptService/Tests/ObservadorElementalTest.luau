--!strict

local Criaturas = script.Parent.Parent.Services.Criaturas
local Observador = require(Criaturas.ObservadorJogadorElemental)
local Configuracao = require(Criaturas.ConfiguracaoAprendizadoElemental)
local Apoio = require(script.Parent.ApoioAprendizadoElemental)

local function amostrar(observador: any, bloqueando: boolean, atacando: boolean)
    for indice = 0, 40 do
        observador:Registrar({
            Tempo = indice / 10,
            Distancia = 6,
            Bloqueando = bloqueando,
            Atacando = atacando,
        })
    end
end

return function()
    return Apoio.Executar({
        PercepcaoAtrasada = function()
            local observador = Observador.Novo(Configuracao)
            observador:Registrar({ Tempo = 1, Distancia = 6, Bloqueando = true, Atacando = false })
            assert(observador:Obter(1.19) == nil)
            local amostra, padrao = observador:Obter(1.20001)
            assert(amostra and amostra.Tempo == 1 and padrao == "Misto")
        end,
        BloqueioContinuo = function()
            local observador = Observador.Novo(Configuracao)
            amostrar(observador, true, false)
            local _, padrao, defesa = observador:Obter(4.20001)
            assert(padrao == "Defensivo" and defesa >= 3.9)
        end,
        AtaquesConfirmadosNoServidor = function()
            local observador = Observador.Novo(Configuracao)
            amostrar(observador, false, true)
            local _, padrao = observador:Obter(4.20001)
            assert(padrao == "Ofensivo")
        end,
        ParriesTambemRespeitamReacao = function()
            local observador = Observador.Novo(Configuracao)
            amostrar(observador, false, false)
            observador:RegistrarParry(3.9)
            observador:RegistrarParry(4)
            local _, antes = observador:Obter(4.1)
            assert(antes == "Misto")
            local _, depois = observador:Obter(4.20001)
            assert(depois == "Defensivo")
        end,
        PrioridadeDefensiva = function()
            local observador = Observador.Novo(Configuracao)
            amostrar(observador, true, true)
            local _, padrao = observador:Obter(4.20001)
            assert(padrao == "Defensivo")
        end,
        JanelaExpiraELimpeza = function()
            local observador = Observador.Novo(Configuracao)
            amostrar(observador, true, false)
            observador:Obter(4.20001)
            local _, padrao = observador:Obter(9)
            assert(padrao == "Misto" and #observador.Amostras == 0)
            observador:Limpar()
            assert(observador:Obter(9) == nil)
        end,
        DezoitoSituacoes = function()
            local observador = Observador.Novo(Configuracao)
            local estados = {}
            local quantidade = 0
            for _, distancia in { 8, 16, 17 } do
                for _, padrao in { "Defensivo", "Ofensivo", "Misto" } do
                    for _, vida in { 0.4, 0.41 } do
                        local estado = observador:ObterEstado(distancia, padrao, vida)
                        assert(not estados[estado])
                        estados[estado] = true
                        quantidade += 1
                    end
                end
            end
            assert(quantidade == 18)
        end,
    })
end

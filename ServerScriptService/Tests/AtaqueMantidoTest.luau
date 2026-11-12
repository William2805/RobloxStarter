--!strict

local Armazenamento = game:GetService("ReplicatedStorage")

local Repetidor = require(Armazenamento.Client.Controllers.RepetidorAtaques)
local Regras = require(Armazenamento.Shared.Combat.CombatRules)
local Configuracao = require(Armazenamento.Shared.Config.AnimacoesJogador)

return function()
    local ferramenta = Instance.new("Tool")
    local outra = Instance.new("Tool")
    local agora, ocupadoAte, expiraEm, etapa = 0, 0, 0, 0
    local valido = true
    local golpes: { number } = {}
    local mudancas: { boolean } = {}
    local rotinas: { thread } = {}
    local intencoes: { boolean } = {}
    local repetidor = Repetidor.novo({
        EstaValido = function()
            return valido
        end,
        TentarGolpe = function(_ferramenta, antecipar)
            table.insert(intencoes, antecipar == true)
            if agora < ocupadoAte then
                return false
            end
            etapa = Regras.obterProximaEtapaCombo(etapa, expiraEm, agora, 4)
            ocupadoAte = agora + Configuracao.Ataques[etapa].Recuperacao
            expiraEm = ocupadoAte + Configuracao.TempoReinicioCombo
            table.insert(golpes, etapa)
            return true
        end,
        AoMudar = function(mantido: boolean)
            table.insert(mudancas, mantido)
        end,
        Agendar = function(rotina: () -> ())
            local tarefa = coroutine.create(rotina)
            table.insert(rotinas, tarefa)
            assert(coroutine.resume(tarefa))
        end,
        Aguardar = function()
            coroutine.yield()
        end,
    })

    local function avancar()
        agora += 0.03
        for _, rotina in rotinas do
            if coroutine.status(rotina) ~= "dead" then
                local sucesso, erro = coroutine.resume(rotina)
                assert(sucesso, erro)
            end
        end
    end
    local sucesso, erro = pcall(function()
        repetidor:Iniciar(ferramenta)
        repetidor:Iniciar(ferramenta)
        assert(#rotinas == 1 and #golpes == 1, "Ativação duplicada criou duas rotinas")
        for _ = 1, 250 do
            if #golpes < 8 then
                avancar()
            end
        end
        assert(#golpes == 8)
        assert(intencoes[1], "A ativacao inicial aceita antecipacao")
        for indice = 2, #intencoes do
            assert(not intencoes[indice], "Repeticao nao enfileira golpe apos soltar")
        end
        for indice, golpe in golpes do
            assert(golpe == (indice - 1) % 4 + 1)
        end
        repetidor:Parar()
        local fimGolpe = ocupadoAte
        for _ = 1, 60 do
            avancar()
        end
        assert(
            #golpes == 8 and ocupadoAte == fimGolpe,
            "Soltar deve preservar o golpe e impedir o próximo"
        )
        for _ = 1, 4 do
            agora = ocupadoAte + 2
            valido = true
            repetidor:Iniciar(ferramenta)
            local antes = #golpes
            valido = false -- Desequipar, morrer, perder foco ou remover a Tool.
            avancar()
            assert(repetidor:ObterFerramenta() == nil)
            for _ = 1, 40 do
                avancar()
            end
            assert(#golpes == antes)
        end
        valido = true
        agora = ocupadoAte + 2
        repetidor:Iniciar(ferramenta)
        repetidor:Parar()
        repetidor:Iniciar(outra)
        avancar()
        assert(repetidor:ObterFerramenta() == outra, "Rotina antiga cancelou a ativação nova")
        repetidor:Parar()
        assert(mudancas[1] and mudancas[#mudancas] == false)
    end)
    repetidor:Parar()
    ferramenta:Destroy()
    outra:Destroy()
    assert(sucesso, erro)
end

--!strict

-- Reação leve do elemental: alterna Esquerda/Direita a cada golpe leve, não cancela o combo em
-- andamento e cai em Reacao_Golpe_Leve quando o clipe do lado não existe.
local Apoio = require(script.Parent.ApoioMovimentoElemental)

return function()
    local pasta = Apoio.PastaMundo("TesteReacaoLadoElemental")
    local sucesso, erro = pcall(function()
        local agora = 10
        local cerebro, registro, modelo = Apoio.CriarCerebro(pasta, function()
            return agora
        end)
        local impacto = { Basico = true, Direction = Vector3.zAxis }

        -- Alternância: cada golpe leve troca de lado, começando por Esquerda.
        cerebro:ReceberDano(5, impacto)
        cerebro:ReceberDano(5, impacto)
        cerebro:ReceberDano(5, impacto)
        assert(#registro.Reacoes == 3, "Três golpes leves geram três reações")
        assert(registro.Reacoes[1].Lado == "Esquerda", "Primeiro golpe leve reage pela Esquerda")
        assert(registro.Reacoes[2].Lado == "Direita", "Segundo golpe leve reage pela Direita")
        assert(registro.Reacoes[3].Lado == "Esquerda", "Terceiro golpe volta para a Esquerda")
        assert(registro.Reacoes[1].Forte == false, "Golpe leve não é reação forte")

        -- Golpe forte não alterna o lado; a leve seguinte troca em relação ao último leve.
        local ladoAntes = cerebro.LadoReacao
        cerebro:ReceberDano(5, { Basico = false, ReacaoForte = true, Direction = Vector3.zAxis })
        assert(cerebro.LadoReacao == ladoAntes, "Reação forte não muda o lado da próxima leve")
        assert(#registro.Reacoes == 4 and registro.Reacoes[4].Forte == true, "Forte é reação forte")
        cerebro:ReceberDano(5, impacto)
        assert(registro.Reacoes[5].Lado ~= ladoAntes, "Após o forte, a leve alterna normalmente")

        -- Durante o combo: reação só visual, sem cancelar o combo e sem stun.
        local reacoesAntes = #registro.Reacoes
        local cancelamentosAntes = registro.Cancelamentos
        local atordoadoAntes = cerebro.AtordoadoAte
        modelo:SetAttribute("ComboAtivo", true)
        cerebro:ReceberDano(5, impacto)
        assert(#registro.Sobrepostos == 1, "Golpe leve durante o combo é reação sobreposta")
        assert(registro.Sobrepostos[1] == "Esquerda" or registro.Sobrepostos[1] == "Direita")
        assert(#registro.Reacoes == reacoesAntes, "Durante o combo não há reação com stun")
        assert(registro.Cancelamentos == cancelamentosAntes, "Durante o combo não cancela o combo")
        assert(cerebro.AtordoadoAte == atordoadoAntes, "Durante o combo não atordoa")

        -- Golpe forte continua derrubando mesmo durante o combo (reação forte, não leve).
        cerebro:ReceberDano(5, { Basico = false, ReacaoForte = true, Direction = Vector3.zAxis })
        assert(#registro.Reacoes == reacoesAntes + 1 and registro.Reacoes[#registro.Reacoes].Forte)
        modelo:SetAttribute("ComboAtivo", false)

        -- Fallback real: sem clipe do lado no Animator, a reação usa Reacao_Golpe_Leve.
        local modeloExecutor = Apoio.Criatura(pasta, Vector3.new(60, 3, 60), false)
        local limites = Apoio.Caixa(pasta, Vector3.new(80, 30, 80), Vector3.new(60, 3, 60), false)
        local controle, registroExecutor = Apoio.Controle(modeloExecutor, limites)
        local executor = Apoio.Executor().Novo(controle)
        executor:ReagirGolpe(false, Vector3.zAxis, "Esquerda")
        assert(
            registroExecutor.Clipes[#registroExecutor.Clipes] == "Reacao_Golpe_Leve",
            "Sem asset do lado, a reação cai na leve"
        )
        assert(controle.Estado == "Atordoado", "Reação leve atordoa")
        assert(#registroExecutor.Planos == 1 and registroExecutor.Planos[1].Tipo == "Recuo", "Reação leve recua por plano")
        executor:Cancelar("Teste")

        executor:ReagirGolpeSobreposto("Direita")
        assert(
            registroExecutor.Sobreposicoes[1] == "Reacao_Golpe_Leve",
            "Reação sobreposta também cai na leve sem asset"
        )
    end)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

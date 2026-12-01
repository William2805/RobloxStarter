--!strict

-- Imunidade a stun por M1 comum (ImunidadeStunBasico, 0,5 s) no elemental. Regras:
-- - a janela abre só ao sair de stun FORTE (ExecutorAcoesCriatura:ReagirGolpe com forte = true)
--   ou de ragdoll (CerebroCriatura:Atualizar). Stun leve não abre janela;
-- - dentro da janela, M1 comum (Basico = true) só gera reação visual (ReagirGolpeSobreposto);
-- - Finalizador (4º M1) e habilidades continuam derrubando ou atordoando;
-- - Cancelar zera ReacaoForteAtiva; golpe com SemReacaoLeve vai para ReagirGolpeHabilidade, sem stun;
-- - SuspenderHabilidade mantém a guarda ou a reação em curso, nunca Idle.
-- O jogador usa o mesmo valor no CombatService; esse caminho é validado em RagdollJogadorPlayTest.
local Apoio = require(script.Parent.ApoioMovimentoElemental)
local ConfiguracaoImpactos = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoImpactos)

-- Executor real sobre um controle espião, com o modelo e a caixa de sala centrados em `x`.
local function criarExecutorReal(pasta: Instance, x: number): (any, any, any)
    local modelo = Apoio.Criatura(pasta, Vector3.new(x, 3, 80), false)
    local limites = Apoio.Caixa(pasta, Vector3.new(80, 30, 80), Vector3.new(x, 3, 80), false)
    local controle, registro = Apoio.Controle(modelo, limites)
    return Apoio.Executor().Novo(controle), controle, registro
end

return function()
    assert(ConfiguracaoImpactos.ImunidadeStunBasico == 0.5, "Imunidade a M1 comum é de 0,5 s")
    assert(ConfiguracaoImpactos.DuracaoRagdollJogador == 2.5, "Ragdoll de jogador é de 2,5 s")
    assert(ConfiguracaoImpactos.DuracaoRagdoll == 3, "Bonecos e monstros mantêm 3 s")

    local pasta = Apoio.PastaMundo("TesteImunidadeStunBasico")
    local sucesso, erro = pcall(function()
        -- Cerebro com relógio controlado.
        local agora = 10
        local cerebro, registro, modelo = Apoio.CriarCerebro(pasta, function()
            return agora
        end)

        -- A janela começa a partir do relógio e dura exatamente ImunidadeStunBasico.
        cerebro:IniciarImunidadeStunBasico()
        assert(math.abs(cerebro.ImuneStunBasicoAte - 10.5) < 1e-9, "Janela de 0,5 s a partir do relógio")
        assert(modelo:GetAttribute("ImuneStunBasicoAte") == cerebro.ImuneStunBasicoAte, "Atributo replicado")

        -- Dentro da janela: M1 comuns 1 a 3 só geram reação visual, alternando o lado.
        agora = 10.1
        local impactoBasico = { Basico = true, Direction = Vector3.zAxis }
        for _ = 1, 3 do
            cerebro:ReceberDano(4, impactoBasico)
        end
        assert(#registro.Sobrepostos == 3, "M1 comum dentro da janela é só visual")
        assert(#registro.Reacoes == 0, "M1 comum dentro da janela não atordoa")
        assert(registro.Sobrepostos[1] ~= registro.Sobrepostos[2], "A reação visual também alterna o lado")
        assert(cerebro.AtordoadoAte == 0, "Janela não altera o prazo de stun")
        assert(registro.Cancelamentos == 0, "M1 comum dentro da janela não cancela ação")

        -- Finalizador (4º M1) derruba mesmo dentro da janela.
        cerebro:ReceberDano(4, { Basico = false, ReacaoForte = true, Direction = Vector3.zAxis })
        assert(#registro.Reacoes == 1 and registro.Reacoes[1].Forte == true, "Finalizador derruba na janela")

        -- Habilidade (não é M1 comum) atordoa normalmente dentro da janela.
        cerebro:ReceberDano(4, { Basico = false, ReacaoForte = false, Direction = Vector3.zAxis })
        assert(#registro.Reacoes == 2 and registro.Reacoes[2].Forte == false, "Habilidade atordoa na janela")

        -- Padrão do projeto: impacto sem `Basico` conta como M1 comum (só habilidades enviam
        -- false), então dentro da janela gera só reação visual.
        cerebro:ReceberDano(4, { Direction = Vector3.zAxis })
        assert(#registro.Reacoes == 2, "Impacto sem Basico é M1 comum: sem stun na janela")
        assert(#registro.Sobrepostos == 4, "Impacto sem Basico gera reação visual na janela")

        -- Fronteira: no instante exato do fim da janela, M1 comum volta a atordoar.
        agora = 10.5
        cerebro:ReceberDano(4, impactoBasico)
        assert(#registro.Reacoes == 3, "Fora da janela (10,5 s) M1 comum volta a atordoar")
        assert(#registro.Sobrepostos == 4, "Após a janela não há mais reação visual")

        -- Durante o combo do próprio elemental: sem stun e sem cancelamento, mesmo fora da janela.
        agora = 11
        modelo:SetAttribute("ComboAtivo", true)
        cerebro:ReceberDano(4, impactoBasico)
        assert(#registro.Reacoes == 3 and #registro.Sobrepostos == 5, "Combo ativo: só reação visual")
        assert(registro.Cancelamentos == 0, "Combo ativo não cancela")
        modelo:SetAttribute("ComboAtivo", false)

        -- Golpe com SemReacaoLeve (habilidade): reação de habilidade, sem stun e sem cancelar.
        local habilidadesAntes = #registro.Habilidades
        local reacoesAntes = #registro.Reacoes
        local cancelamentosAntes = registro.Cancelamentos
        cerebro:ReceberDano(4, { Basico = false, SemReacaoLeve = true, Direction = Vector3.zAxis })
        assert(#registro.Habilidades == habilidadesAntes + 1, "SemReacaoLeve chama a reação de habilidade")
        assert(#registro.Reacoes == reacoesAntes, "SemReacaoLeve não atordoa")
        assert(registro.Cancelamentos == cancelamentosAntes, "SemReacaoLeve não cancela a ação")

        -- Entrada em ragdoll não abre janela; a saída abre exatamente 0,5 s (Cerebro:Atualizar).
        -- AtordoadoHabilidadeAte alto faz Atualizar devolver cedo, logo após o detector de ragdoll.
        agora = 20
        local ateAntesRagdoll = cerebro.ImuneStunBasicoAte
        modelo:SetAttribute("AtordoadoHabilidadeAte", 1e9)
        modelo:SetAttribute("Ragdoll", true)
        cerebro:Atualizar(agora)
        assert(cerebro.ImuneStunBasicoAte == ateAntesRagdoll, "Entrar em ragdoll não abre janela")
        agora = 20.5
        modelo:SetAttribute("Ragdoll", false)
        cerebro:Atualizar(agora)
        assert(math.abs(cerebro.ImuneStunBasicoAte - 21) < 1e-9, "Saída de ragdoll abre janela de 0,5 s")
        assert(modelo:GetAttribute("ImuneStunBasicoAte") == cerebro.ImuneStunBasicoAte, "Saída de ragdoll replicada")
        modelo:SetAttribute("AtordoadoHabilidadeAte", nil)

        -- Regressão (c): SuspenderHabilidade mantém a guarda ou a reação em curso, nunca Idle.
        local clipes: { string } = {}
        cerebro.Animador = {
            CurrentState = nil,
            ReproduzirClipe = function(_, nome: string)
                table.insert(clipes, nome)
            end,
        }
        cerebro:SuspenderHabilidade()
        assert(#clipes == 1 and clipes[1] == "Guarda_Combate", "Sem reação em curso, suspender põe Guarda_Combate")
        cerebro.Animador.CurrentState = "Reacao_Golpe_Leve"
        cerebro:SuspenderHabilidade()
        assert(#clipes == 1, "Reação em curso é preservada ao suspender")
        assert(not table.find(clipes, "Idle"), "Suspender nunca põe Idle")

        -- Stun leve com o executor real: a saída não abre janela de imunidade.
        local executorLeve, controleLeve, registroLeve = criarExecutorReal(pasta, 80)
        executorLeve:ReagirGolpe(false, Vector3.xAxis, "Direita")
        local restanteLeve = controleLeve.AtordoadoAte - os.clock()
        assert(
            restanteLeve > 0.5 and restanteLeve <= 1.05,
            "Stun leve dura o maior entre o clipe e DuracaoStun"
        )
        assert(
            Apoio.Esperar(function()
                return not executorLeve.Ativo
            end, restanteLeve + 3),
            "Stun leve terminou no prazo"
        )
        assert(controleLeve.Estado == "Observando", "Saída do stun leve volta a observar")
        assert(registroLeve.Imunidades == 0, "Stun leve não abre janela de imunidade")

        -- Stun forte com o executor real: a saída abre a janela uma única vez.
        local executorForte, controleForte, registroForte = criarExecutorReal(pasta, 120)
        executorForte:ReagirGolpe(true, Vector3.xAxis, nil)
        assert(controleForte.ReacaoForteAtiva == true, "Reação forte marca a flag")
        local restanteForte = controleForte.AtordoadoAte - os.clock()
        assert(
            Apoio.Esperar(function()
                return not executorForte.Ativo
            end, restanteForte + 3),
            "Stun forte terminou no prazo"
        )
        assert(registroForte.Imunidades == 1, "Saída do stun forte abre a janela de imunidade")
        assert(controleForte.ReacaoForteAtiva == false, "Saída do stun forte desliga a flag")
        task.wait(0.2)
        assert(registroForte.Imunidades == 1, "A janela de stun forte é aberta uma única vez")

        -- Regressão (a): reação forte interrompida por Cancelar zera a flag e o próximo golpe leve
        -- volta a atordoar (em vez de só estender um stun que não existe mais).
        local executorCancel, controleCancel = criarExecutorReal(pasta, 160)
        executorCancel:ReagirGolpe(true, Vector3.xAxis, nil)
        assert(controleCancel.ReacaoForteAtiva == true, "Reação forte ativa antes do cancelamento")
        executorCancel:Cancelar("Captura")
        assert(controleCancel.ReacaoForteAtiva == false, "Cancelar zera a reação forte interrompida")
        assert(not executorCancel.Ativo, "Cancelar encerra a ação")

        -- Liga a flag real ao Cerebro: uma nova ação em curso (Executor.Ativo) com a flag limpa
        -- deve tratar o próximo leve como stun novo, não como extensão do forte cancelado.
        cerebro.ReacaoForteAtiva = controleCancel.ReacaoForteAtiva
        cerebro.Executor.Ativo = true
        local reacoesAntesCancel = #registro.Reacoes
        -- Basico = false isola o caso do cancelamento da janela de imunidade a M1.
        cerebro:ReceberDano(4, { Basico = false, ReacaoForte = false, Direction = Vector3.zAxis })
        assert(
            #registro.Reacoes == reacoesAntesCancel + 1 and registro.Reacoes[#registro.Reacoes].Forte == false,
            "Após Cancelar, o próximo golpe leve volta a atordoar"
        )
        cerebro.Executor.Ativo = false
        cerebro.ReacaoForteAtiva = nil
    end)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

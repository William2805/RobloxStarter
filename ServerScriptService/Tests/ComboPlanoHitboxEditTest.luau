--!strict

-- A hitbox do combo M1 (Executor:ComboM) é ancorada na posição PLANEJADA do avanço, não na
-- posição real da raiz. Um dono da posse que segura o elemental não tira a hitbox do alcance.
local Mundo = game:GetService("Workspace")
local Apoio = require(script.Parent.ApoioMovimentoElemental)
local PlanoMovimento = require(game:GetService("ReplicatedStorage").Shared.Combat.PlanoMovimentoElemental)

return function()
    local pasta = Apoio.PastaMundo("TesteComboPlanoHitbox")
    local restaurar: (() -> ())? = nil
    local sucesso, erro = pcall(function()
        local modelo, raiz = Apoio.Criatura(pasta, Vector3.new(-3, 3, 0), true)
        local limites = Apoio.Caixa(pasta, Vector3.new(80, 30, 80), Vector3.new(0, 3, 0), false)
        local alvo = Apoio.Criatura(pasta, Vector3.new(2, 3, -6), true)
        local controle, registro = Apoio.Controle(modelo, limites)

        -- Posição planejada (origem do plano) diferente da posição real (raiz atrasada em X=-3).
        local origemPlanejada = Vector3.new(6, 3, 0)
        local identificadorPlano = 77
        controle.Movimento.Planejar = function(_, tipo: string, dados: any)
            local pontos = {}
            for indice = 0, math.max(1, math.ceil(dados.Duracao * 30)) do
                table.insert(pontos, origemPlanejada + Vector3.new(10 * indice / 30, 0, 0))
            end
            return {
                Identificador = identificadorPlano,
                Tipo = tipo,
                Instante = Mundo:GetServerTimeNow(),
                Duracao = dados.Duracao,
                Pontos = pontos,
                Olhar = nil,
            }
        end

        local captura, desfazer = Apoio.CapturarHitboxes(modelo)
        restaurar = desfazer
        local executor = Apoio.Executor().Novo(controle)
        executor:ComboM(alvo)
        assert(executor.Ativo, "Combo deve iniciar")

        -- O avanço começa em 16/30 s e nasce junto com a hitbox.
        assert(Apoio.Esperar(function()
            return #registro.Planos > 0
        end, 2), "O avanço deve gerar um plano")
        local plano = registro.Planos[1]
        assert(plano.Identificador == identificadorPlano, "O plano executado é o planejado")
        assert(captura.Aberta and captura.Configuracao, "A hitbox deve abrir junto com o avanço")

        -- A hitbox usa a posição planejada, mesmo com a raiz real a ~9 studs de distância.
        local agora = Mundo:GetServerTimeNow()
        local esperado = PlanoMovimento.PosicaoEsperada(plano, agora)
        assert((raiz.Position - esperado).Magnitude > 7, "Cenário deve separar posição real e planejada")
        local quadros = captura.Configuracao.ObterQuadros()
        assert(#quadros > 0, "A hitbox deve produzir quadros")
        local ultimo: CFrame = quadros[#quadros]
        assert(
            (ultimo.Position - esperado).Magnitude < 0.1,
            string.format(
                "Hitbox deve usar a posição planejada (%.2f, %.2f) e não a real (%.2f)",
                esperado.X,
                esperado.Z,
                raiz.Position.X
            )
        )

        -- Acerto no alvo resolve o dano do golpe.
        captura.AoAcertar(alvo)
        assert(registro.DanoAplicado == controle.Definicao.Damage, "Acerto deve resolver o dano do golpe")

        -- Fim da etapa (1 s): a hitbox fecha e o combo segue para a etapa seguinte.
        assert(Apoio.Esperar(function()
            return captura.Encerramentos >= 1
        end, 2), "Hitbox deve fechar no fim da etapa")
        assert(executor.Ativo, "Combo continua após a etapa")
        executor:Cancelar("Teste")
        assert(not executor.Ativo and not captura.Aberta, "Cancelamento encerra combo e hitbox")
    end)
    if restaurar then
        restaurar()
    end
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

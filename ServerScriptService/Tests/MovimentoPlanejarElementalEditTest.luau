--!strict

-- MovimentacaoCriatura:Planejar recorta o plano na arena e nas colisões, e trata dados inválidos.
local Apoio = require(script.Parent.ApoioMovimentoElemental)

return function()
    local pasta = Apoio.PastaMundo("TesteMovimentoPlanejarElemental")
    local sucesso, erro = pcall(function()
        -- Arena 40 x 40 centrada na origem: a folga do volume do elemental deixa ~18,4 studs úteis.
        local limites = Apoio.Caixa(pasta, Vector3.new(40, 30, 40), Vector3.new(0, 5, 0), false)
        local modelo, raiz = Apoio.Criatura(pasta, Vector3.new(0, 5, 0), true)
        local movimento: any = require(script.Parent.Parent.Services.Criaturas.MovimentacaoCriatura).Novo(modelo, limites)

        -- Dentro da arena: a folga de bordas é respeitada e o limite exato é fronteira.
        assert(movimento:Dentro(Vector3.new(17, 5, 0)), "Ponto interno deve estar dentro")
        assert(not movimento:Dentro(Vector3.new(19, 5, 0)), "Ponto próximo à borda não cabe no volume")
        assert(not movimento:Dentro(Vector3.new(0, 5, 19)), "Borda em Z também é limite")
        assert(movimento:PermiteEntre(Vector3.new(1, 5, 1), Vector3.new(1, 5, 1)), "Sem deslocamento é permitido")

        -- Recuo que cabe na arena: todas as 15 amostras são aceitas.
        local cabe = movimento:Planejar("Recuo", {
            Direcao = Vector3.xAxis,
            Duracao = 0.5,
            Distancia = 10,
        })
        assert(cabe.Tipo == "Recuo" and cabe.Duracao == 0.5)
        assert(#cabe.Pontos == 16, "Recuo dentro da arena não deve ser cortado")
        assert(math.abs(cabe.Pontos[#cabe.Pontos].X - 10) < 1e-3, "Recuo termina na distância pedida")

        -- Recuo que sai da arena: para na última posição válida, nunca fora da arena.
        raiz.CFrame = CFrame.new(0, 5, 0)
        local saiu = movimento:Planejar("Recuo", {
            Direcao = Vector3.xAxis,
            Duracao = 0.5,
            Distancia = 30,
        })
        assert(#saiu.Pontos < 16, "Recuo fora da arena deve ser cortado")
        for _, ponto in saiu.Pontos do
            assert(movimento:Dentro(ponto), "Nenhuma amostra pode ficar fora da arena")
        end

        -- Avanço em Z com orientação normalizada: Olhar aponta a frente, mesmo com Frente não unitário.
        local avanco = movimento:Planejar("Avanco", {
            Frente = Vector3.new(0, 0, 4),
            Distancia = 5,
            Duracao = 0.5,
        })
        assert(avanco.Olhar and avanco.Olhar.Z == 1, "Olhar deve ser a frente normalizada")
        assert(math.abs(avanco.Pontos[#avanco.Pontos].Z - 5) < 1e-3, "Avanço termina na distância pedida")
        assert(avanco.Identificador ~= nil and avanco.Identificador > 0)
        local outro = movimento:Planejar("Parar")
        assert(outro.Identificador == avanco.Identificador + 1, "Identificador cresce a cada plano")

        -- Colisão: parede entre o elemental e a distância pedida corta o plano antes dela.
        raiz.CFrame = CFrame.new(0, 5, 0)
        local parede = Apoio.Caixa(pasta, Vector3.new(2, 30, 60), Vector3.new(6, 5, 0), true)
        local bloqueado = movimento:Planejar("Recuo", {
            Direcao = Vector3.xAxis,
            Duracao = 0.5,
            Distancia = 10,
        })
        local ultimo = bloqueado.Pontos[#bloqueado.Pontos]
        assert(ultimo.X < 4.5, "Parede em X=5 deve impedir o avanço além da face")
        assert(ultimo.X > 1, "Plano deve avançar até encostar na parede")
        parede:Destroy()

        -- Dados inválidos: direção nula não gera deslocamento e fica só com a origem.
        local nulo = movimento:Planejar("Recuo", {
            Direcao = Vector3.zero,
            Duracao = 0.5,
            Distancia = 10,
        })
        assert(#nulo.Pontos == 1 and nulo.Pontos[1] == raiz.Position, "Direção nula não se move")
        local frenteNula = movimento:Planejar("Avanco", {
            Frente = Vector3.new(0, 3, 0),
            Distancia = 5,
            Duracao = 0.5,
        })
        assert(#frenteNula.Pontos == 1 and frenteNula.Olhar == nil, "Frente sem componente horizontal não avança")

        -- Parar: sem duração e sem movimento.
        local parar = movimento:Planejar("Parar")
        assert(parar.Duracao == 0 and #parar.Pontos == 1 and parar.Tipo == "Parar")

        -- Movimento não permitido fora da arena, mesmo com deslocamento curto.
        assert(not movimento:Permite(Vector3.xAxis * 100), "Deslocamento fora da arena é recusado")
    end)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

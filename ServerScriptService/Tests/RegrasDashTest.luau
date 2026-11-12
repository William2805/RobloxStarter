--!strict

local Armazenamento = game:GetService("ReplicatedStorage")

local Regras = require(Armazenamento.Shared.Combat.RegrasDash)

return function()
    assert(
        Regras.PermiteEvasivo("Direita")
            and Regras.PermiteEvasivo("Esquerda")
            and Regras.PermiteEvasivo("Tras")
    )
    assert(
        not Regras.PermiteEvasivo("Frente")
            and not Regras.PermiteEvasivo(nil)
            and not Regras.PermiteEvasivo({})
    )
    assert(
        Regras.PermiteAtaque("Direita")
            and Regras.PermiteAtaque("Esquerda")
            and Regras.PermiteAtaque("Tras"),
        "Os tres dashes curtos devem permitir ataque"
    )
    assert(
        not Regras.PermiteAtaque("Frente")
            and not Regras.PermiteAtaque(nil)
            and not Regras.PermiteAtaque({}),
        "Frontal e modalidades invalidas nao permitem ataque manual durante o dash"
    )
    for _, modalidade in { "Direita", "Esquerda", "Tras" } do
        assert(
            Regras.MantemDash(1, 1, modalidade, false, "Dodging"),
            "Dash deve iniciar normalmente"
        )
        assert(
            Regras.MantemDash(1, 2, modalidade, true, "Attacking"),
            "Golpe aceito nao deve cancelar deslocamento"
        )
        assert(
            Regras.MantemDash(1, 2, modalidade, true, "Dodging"),
            "Fim do golpe nao deve encurtar o dash restante"
        )
        assert(
            not Regras.MantemDash(1, 2, modalidade, false, "Attacking"),
            "Mudanca de geracao sem golpe aceito deve cancelar"
        )
    end
    assert(
        not Regras.MantemDash(1, 2, "Frente", true, "Attacking"),
        "Frontal nao admite cancelamento por ataque manual"
    )
    for _, acao in { "Idle", "Dodging", "Attacking" } do
        assert(
            Regras.PermiteEntradaAtaque(acao, true, true),
            "Dash curto previsto permite ataque antes da confirmacao"
        )
        assert(
            not Regras.PermiteEntradaAtaque(acao, true, false),
            "Frontal nao admite ataque manual"
        )
        assert(
            Regras.PermiteEntradaAtaque(acao, false, false),
            "Fim do dash libera a entrada sem interromper o golpe"
        )
    end
    for _, acao in { "Ragdoll", "Atordoado", "Bloqueando" } do
        assert(not Regras.PermiteEntradaAtaque(acao, true, true))
    end
    local distanciaNormalizada = 0
    for indice = 0, 99 do
        distanciaNormalizada += Regras.ObterMultiplicadorVelocidade(
            "Frente",
            (indice + 0.5) / 100,
            0.03
        ) / 100
    end
    assert(
        math.abs(distanciaNormalizada - 1) < 0.00001,
        "Reforco inicial nao deve ampliar o alcance total"
    )
    assert(
        Regras.ObterMultiplicadorVelocidade("Frente", 0, 0.03) > 1,
        "Saida frontal deve ser mais rapida"
    )
    assert(
        Regras.ObterMultiplicadorVelocidade("Tras", 0, 0.03) == 1,
        "Reforco nao deve alterar dashes curtos"
    )
    for _, valor in
        {
            "Frente",
            {},
            Vector3.zero,
            Vector3.yAxis,
            Vector3.new(0 / 0, 0, 1),
            Vector3.new(math.huge, 0, 0),
        }
    do
        assert(Regras.ObterDirecaoHorizontal(valor) == nil, "Entrada insegura aceita")
    end
    assert(not Regras.ModalidadeValida({}), "Modalidade deve ser uma direcao conhecida")
    assert(not Regras.ModalidadeValida("Diagonal"), "Modalidade desconhecida aceita")
    local frente = Vector3.new(0, 0, -1)
    assert(Regras.ObterModalidade(Vector3.zero, frente) == "Frente", "Parado deve avancar")
    assert(Regras.ObterModalidade(Vector3.xAxis, frente) == "Direita", "Direita invertida")
    assert(Regras.ObterModalidade(-Vector3.xAxis, frente) == "Esquerda", "Esquerda invertida")
    assert(Regras.ObterModalidade(-frente, frente) == "Tras", "Recuo invertido")
    for _, modalidade in { "Frente", "Tras", "Direita", "Esquerda" } do
        local direcao = Regras.ObterDirecao(frente, modalidade)
        assert(
            (Regras.ObterFrente(direcao, modalidade) - frente).Magnitude < 0.0001,
            "Orientacao do corpo nao corresponde a camera"
        )
    end
    local limitada = Regras.LimitarCurva(frente, Vector3.xAxis, math.rad(30))
    assert(math.abs(limitada.Magnitude - 1) < 0.0001, "Curva altera a velocidade")
    assert(
        math.abs(math.acos(frente:Dot(limitada)) - math.rad(30)) < 0.0001,
        "Mudanca de direcao excedeu o limite"
    )
    local curva = frente
    for _ = 1, 24 do
        local desejada = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(15)):VectorToWorldSpace(curva)
        curva = Regras.LimitarCurva(curva, desejada, math.rad(20))
    end
    assert((curva - frente).Magnitude < 0.0001, "Curva completa deve permitir um circulo")
end

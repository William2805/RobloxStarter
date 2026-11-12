--!strict

local Armazenamento = game:GetService("ReplicatedStorage")

local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)

local function obterAngulo(direcao: Vector3): number
    return math.atan2(-direcao.X, -direcao.Z)
end

local function girar(angulo: number): Vector3
    return CFrame.fromAxisAngle(Vector3.yAxis, math.rad(angulo))
        :VectorToWorldSpace(Vector3.new(0, 0, -1))
end

return function()
    local quadroColisao, volume = Regras.ObterVolumeColisao(CFrame.identity)
    assert(
        math.abs(quadroColisao.Position.Y + volume.Y / 2 - 1.75) < 0.0001,
        "Preservar altura superior da colisao"
    )
    assert(
        math.abs(quadroColisao.Position.Y - volume.Y / 2 + 1.25) < 0.0001,
        "Acomodar apenas a faixa inferior do piso"
    )
    assert(volume.X == 2.5 and volume.Z == 2.5, "Preservar largura de colisao contra paredes")
    assert(
        not Regras.ContatoBloqueiaDash(Vector3.yAxis, 45),
        "Pousar em piso nao e colisao lateral"
    )
    assert(
        not Regras.ContatoBloqueiaDash(
            Vector3.new(0, math.cos(math.rad(30)), math.sin(math.rad(30))),
            45
        )
    )
    assert(Regras.ContatoBloqueiaDash(Vector3.zAxis, 45), "Parede deve continuar bloqueando")
    assert(Regras.ContatoBloqueiaDash(-Vector3.yAxis, 45), "Teto deve continuar bloqueando")
    assert(
        Regras.ContatoBloqueiaDash(
            Vector3.new(0, math.cos(math.rad(60)), math.sin(math.rad(60))),
            45
        )
    )
    for _, angulo in { 45, 90, 180, -45, -90, -180 } do
        local anterior: Vector3? = nil
        for _, quadros in { 30, 60, 144 } do
            local direcao = girar(0)
            for _ = 1, quadros do
                local proxima = Regras.SuavizarDirecao(direcao, girar(angulo), 1 / quadros)
                local _, passo = CFrame.lookAt(Vector3.zero, direcao)
                    :ToObjectSpace(CFrame.lookAt(Vector3.zero, proxima))
                    :ToAxisAngle()
                assert(math.abs(passo) <= Configuracao.VelocidadeAngular / quadros + 0.001)
                assert(
                    math.abs(proxima.Magnitude - 1) < 0.00001,
                    "Curva nao pode aumentar velocidade"
                )
                direcao = proxima
            end
            assert(direcao:Dot(girar(angulo)) > 0.9999, "Mira deve ser alcancada")
            if anterior then
                assert((direcao - anterior).Magnitude < 0.001, "Resposta deve independer do FPS")
            end
            anterior = direcao
        end
    end
    for _, tempo in { 0.05, 0.1, 0.2 } do
        local referencia: Vector3? = nil
        for _, quadros in { 30, 60, 144 } do
            local direcao = girar(0)
            local decorrido = 0
            while decorrido < tempo do
                local intervalo = math.min(1 / quadros, tempo - decorrido)
                direcao = Regras.SuavizarDirecao(direcao, girar(180), intervalo)
                decorrido += intervalo
            end
            if referencia then
                assert(
                    (direcao - referencia).Magnitude < 0.0001,
                    "Transicao entre limite angular e suavizacao deve independer do FPS"
                )
            end
            referencia = direcao
        end
    end
    local inicial = girar(179)
    local resultado = Regras.SuavizarDirecao(inicial, girar(-179), 1 / 60)
    assert(
        math.abs(obterAngulo(resultado)) > math.rad(178),
        "Usar o caminho curto ao cruzar 180 graus"
    )
    local resposta = Regras.SuavizarDirecao(girar(0), girar(45), 0.1)
    assert(math.abs(math.abs(obterAngulo(resposta)) - math.rad(45 * 0.95)) < 0.0001)
    assert(
        Regras.ObterFrenteCamera(Vector3.yAxis, inicial) == inicial,
        "Camera vertical deve preservar frente"
    )
    assert(Regras.ObterFrenteCamera(nil, inicial) == inicial)
    assert(Regras.ObterFrenteCamera(Vector3.new(1, 2, 0), inicial) == Vector3.xAxis)
    assert(Regras.IdentificadorCorresponde(7, 7))
    for _, valor in { 6, 8, "7", {}, math.huge, 0 / 0 } do
        assert(not Regras.IdentificadorCorresponde(valor, 7), "Mensagem antiga ou invalida aceita")
    end
    assert(Regras.PosicaoValida(Vector3.new(1, 10, -100)))
    assert(not Regras.PosicaoValida(Vector3.new(math.huge, 0, 0)))
    assert(not Regras.PosicaoValida(Vector3.new(0 / 0, 0, 0)))
    for _, modalidade in { "Frente", "Direita", "Esquerda", "Tras" } do
        assert(
            Regras.ValidarDeslocamento(modalidade, 0.1, 0.1, 0, 0),
            "Obstaculo pode impedir todo o deslocamento"
        )
        assert(
            not Regras.ValidarDeslocamento(modalidade, 0.1, 0.01, 0, 1000),
            "Teleporte nao pode ser tratado como impulso"
        )
    end
end

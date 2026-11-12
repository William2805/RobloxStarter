--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)

local function obterAngulo(direcao: Vector3): number
	return math.atan2(-direcao.X, -direcao.Z)
end

local function girar(angulo: number): Vector3
	return CFrame.fromAxisAngle(Vector3.yAxis, math.rad(angulo)):VectorToWorldSpace(Vector3.new(0, 0, -1))
end

return function()
	for _, angulo in { 45, 90, 180, -45, -90, -180 } do
		local anterior: Vector3? = nil
		for _, quadros in { 30, 60, 144 } do
			local direcao = girar(0)
			for _ = 1, quadros do
				local proxima = Regras.SuavizarDirecao(direcao, girar(angulo), 1 / quadros)
				local _, passo = CFrame.lookAt(Vector3.zero, direcao):ToObjectSpace(CFrame.lookAt(Vector3.zero, proxima)):ToAxisAngle()
				assert(math.abs(passo) <= Configuracao.VelocidadeAngular / quadros + 0.001)
				assert(math.abs(proxima.Magnitude - 1) < 0.00001, "Curva nao pode aumentar velocidade")
				direcao = proxima
			end
			assert(direcao:Dot(girar(angulo)) > 0.9999, "Mira deve ser alcancada")
			if anterior then assert((direcao - anterior).Magnitude < 0.001, "Resposta deve independer do FPS") end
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
			if referencia then assert((direcao - referencia).Magnitude < 0.0001,
				"Transicao entre limite angular e suavizacao deve independer do FPS") end
			referencia = direcao
		end
	end
	local inicial = girar(179)
	local resultado = Regras.SuavizarDirecao(inicial, girar(-179), 1 / 60)
	assert(math.abs(obterAngulo(resultado)) > math.rad(178), "Usar o caminho curto ao cruzar 180 graus")
	local resposta = Regras.SuavizarDirecao(girar(0), girar(45), 0.1)
	assert(math.abs(math.abs(obterAngulo(resposta)) - math.rad(45 * 0.95)) < 0.0001)
	assert(Regras.ObterFrenteCamera(Vector3.yAxis, inicial) == inicial, "Camera vertical deve preservar frente")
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
		local distancia = Regras.ObterDistancia(modalidade)
		local duracao = Regras.ObterDuracao(modalidade)
		for _, quadros in { 30, 60, 144 } do
			local percorrido = 0
			local intervalo = 1 / quadros
			for indice = 0, math.ceil(duracao * quadros) - 1 do
				local passo = Regras.ObterPasso(modalidade, indice * intervalo, intervalo, percorrido)
				assert(Regras.ValidarDeslocamento(modalidade, (indice + 1) * intervalo, intervalo, percorrido, passo))
				percorrido += passo
			end
			assert(math.abs(percorrido - distancia) < 0.0001, "Alcance deve ser igual em todos os FPS")
		end
		assert(Regras.ObterPasso(modalidade, duracao, 0.1, 0) == 0, "Atraso nao pode prolongar movimento")
		assert(Regras.ObterPasso(modalidade, 0, 0, 0) == 0)
		assert(Regras.ObterPasso(modalidade, 0, 1, distancia) == 0)
		assert(not Regras.ValidarDeslocamento(modalidade, 0, 0.01, 0, distancia), "Teleporte inicial aceito")
		assert(not Regras.ValidarDeslocamento(modalidade, duracao, 0.1, distancia, 1), "Tolerancia nao aumenta alcance")
		assert(Regras.ValidarDeslocamento(modalidade, duracao, 0.1, distancia - 1, 1.02),
			"Pequeno arredondamento no ultimo passo nao pode causar recuo")
		assert(Regras.ValidarDeslocamento(modalidade, duracao + 0.2, 0.1, distancia, 0.01),
			"Acomodacao numerica apos a frenagem nao pode causar recuo")
		assert(not Regras.ValidarDeslocamento(modalidade, duracao, 0.1, distancia + 0.07, 0.02),
			"Margem numerica deve ser global, sem renovar a cada pacote")
		assert(not Regras.ValidarDeslocamento(modalidade, duracao + 0.2, 0.1, 0, 1), "Movimento tardio aceito")
		assert(Regras.ValidarDeslocamento(modalidade, 0.2, 0.15, 0, distancia * 0.1), "Replicacao em lote deve ser tolerada")
	end
	assert(Regras.ObterDuracaoTotal("Frente") == 1)
	assert(math.abs(Regras.ObterDuracao("Frente") + Configuracao.TempoAcerto - 19 / 24) < 0.00001)
end

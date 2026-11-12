--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)

return function()
	for _, valor in { "Frente", {}, Vector3.zero, Vector3.yAxis,
		Vector3.new(0 / 0, 0, 1), Vector3.new(math.huge, 0, 0) } do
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
		assert((Regras.ObterFrente(direcao, modalidade) - frente).Magnitude < 0.0001,
			"Orientacao do corpo nao corresponde a camera")
	end
	local limitada = Regras.LimitarCurva(frente, Vector3.xAxis, math.rad(30))
	assert(math.abs(limitada.Magnitude - 1) < 0.0001, "Curva altera a velocidade")
	assert(math.abs(math.acos(frente:Dot(limitada)) - math.rad(30)) < 0.0001,
		"Mudanca de direcao excedeu o limite")
	local curva = frente
	for _ = 1, 24 do
		local desejada = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(15)):VectorToWorldSpace(curva)
		curva = Regras.LimitarCurva(curva, desejada, math.rad(20))
	end
	assert((curva - frente).Magnitude < 0.0001, "Curva completa deve permitir um circulo")
end

--!strict

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)

return congelar({
	DistanciaCurta = 44,
	DuracaoCurta = 0.5,
	DistanciaFrontal = 60,
	-- Avanco de 14 quadros + ataque de 10 quadros: frontal completo em 1 segundo.
	DuracaoFrontal = 14 / 24,
	DuracaoAtaque = 10 / 24,
	TempoAcerto = 5 / 24,
	IntensidadeImpulsoFrontal = 0.03,
	RecargaCurta = 2,
	RecargaFrontal = 5,
	IntervaloDirecao = 0.05,
	VelocidadeAngular = math.rad(2160),
	RespostaDirecao = math.log(20) / 0.1,
	ToleranciaReplicacao = 0.15,
	-- Margem global para arredondamento e acomodacao fisica, sem renovar por pacote.
	MargemNumericaDeslocamento = 0.08,
	MargemColisao = 0.65,
	Animacoes = {
		Direita = "rbxassetid://89457868117101",
		Esquerda = "rbxassetid://121058621454727",
		Tras = "rbxassetid://99189497234614",
		Frente = "rbxassetid://118146024446328",
	},
})
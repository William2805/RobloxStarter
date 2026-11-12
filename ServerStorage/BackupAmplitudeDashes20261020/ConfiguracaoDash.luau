--!strict

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)

return congelar({
	DistanciaCurta = 20,
	DuracaoCurta = 0.5,
	DistanciaFrontal = 60,
	DuracaoFrontal = 26 / 24,
	DuracaoAtaque = 10 / 24,
	TempoAcerto = 5 / 24,
	IntensidadeImpulsoFrontal = 0.03,
	IntervaloRecarga = 0.85,
	IntervaloDirecao = 0.05,
	VelocidadeAngular = math.rad(1080),
	MargemColisao = 0.65,
	Animacoes = {
		Direita = "rbxassetid://125030189779725",
		Esquerda = "rbxassetid://138213016196695",
		Tras = "rbxassetid://73618946304779",
		Frente = "rbxassetid://88094400955103",
	},
})

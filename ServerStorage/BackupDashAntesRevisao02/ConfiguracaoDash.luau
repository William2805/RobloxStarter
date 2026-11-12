--!strict

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)

return congelar({
	DistanciaCurta = 20,
	DuracaoCurta = 0.5,
	DistanciaFrontal = 64,
	DuracaoFrontal = 1.25,
	DuracaoAtaque = 0.5,
	TempoAcerto = 0.25,
	IntervaloRecarga = 0.85,
	IntervaloDirecao = 0.05,
	VelocidadeAngular = math.rad(1080),
	MargemColisao = 0.65,
	Animacoes = {
		Direita = "rbxassetid://140581330607469",
		Esquerda = "rbxassetid://114920230391137",
		Tras = "rbxassetid://115118641953551",
		Frente = "rbxassetid://79914349783290",
	},
})

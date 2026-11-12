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
		Direita = "rbxassetid://123616074335991",
		Esquerda = "rbxassetid://139941294566158",
		Tras = "rbxassetid://84934458640846",
		Frente = "rbxassetid://79443194381959",
	},
})

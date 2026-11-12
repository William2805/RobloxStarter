--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

return congelarProfundamente({
	TipoRig = Enum.HumanoidRigType.R6,
	MarcadorAcerto = "hit",
	TempoReinicioCombo = 1.25,
	VelocidadeReferencia = 16,
	Ataques = {
		{ Nome = "atq_1", Id = "rbxassetid://135171227235036", Duracao = 11 / 24, TempoAcerto = 5 / 24 },
		{ Nome = "atq_2", Id = "rbxassetid://72149319758299", Duracao = 11 / 24, TempoAcerto = 5 / 24 },
		{ Nome = "atq_3", Id = "rbxassetid://71799970135520", Duracao = 12 / 24, TempoAcerto = 6 / 24 },
		{ Nome = "atq_4", Id = "rbxassetid://84901226530267", Duracao = 24 / 24, TempoAcerto = 12 / 24 },
	},
	Movimento = {
		idle = { Id = "rbxassetid://99777902379145", Duracao = 3 },
		idle_espada = { Id = "rbxassetid://107052064979161", Duracao = 3 },
		walk_espada = { Id = "rbxassetid://112999549429518", Duracao = 1 },
		guarda_espada = { Id = "rbxassetid://135675544853740", Duracao = 3 },
		walk = { Id = "rbxassetid://135100699120884", Duracao = 1 },
	},
})

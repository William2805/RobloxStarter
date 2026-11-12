--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

return congelarProfundamente({
	TipoRig = Enum.HumanoidRigType.R6,
	MarcadorAcerto = "hit",
	TempoReinicioCombo = 1.25,
	VelocidadeReferencia = 16,
	Ataques = {
		{ Nome = "atq_1", Id = "rbxassetid://133987021998407", Duracao = 11 / 24, TempoAcerto = 5 / 24 },
		{ Nome = "atq_2", Id = "rbxassetid://106191999275694", Duracao = 11 / 24, TempoAcerto = 5 / 24 },
		{ Nome = "atq_3", Id = "rbxassetid://118190310893367", Duracao = 12 / 24, TempoAcerto = 6 / 24 },
		{ Nome = "atq_4", Id = "rbxassetid://88878171783722", Duracao = 24 / 24, TempoAcerto = 12 / 24 },
	},
	Movimento = {
		corrida_livre = { Id = "rbxassetid://74760144510975", Duracao = 0.75 },
		corrida_espada = { Id = "rbxassetid://120580725357504", Duracao = 0.75 },
		corrida_bau = { Id = "rbxassetid://139413932804191", Duracao = 0.75 },
		repouso_bau = { Id = "rbxassetid://88593047994913", Duracao = 3 },
		caminhada_bau = { Id = "rbxassetid://131495365203306", Duracao = 32 / 24 },
		idle = { Id = "rbxassetid://99777902379145", Duracao = 3 },
		idle_espada = { Id = "rbxassetid://132902651115123", Duracao = 3 },
		walk_espada = { Id = "rbxassetid://112999549429518", Duracao = 1 },
		guarda_espada = { Id = "rbxassetid://75318389938809", Duracao = 3 },
		walk = { Id = "rbxassetid://135100699120884", Duracao = 1 },
	},
})
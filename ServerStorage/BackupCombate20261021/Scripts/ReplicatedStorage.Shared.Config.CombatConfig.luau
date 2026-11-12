--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
	BasicPostureDamage: number,
	ArcaneDamage: number,
	ArcanePostureDamage: number,
	ArcaneManaCost: number,
	ArcaneCooldown: number,
	ArcaneRange: number,
	ArcaneMinimumDot: number,
	MaxPosture: number,
	PostureRecoveryPerSecond: number,
	PostureRecoveryDelay: number,
	KnockdownSeconds: number,
	RecoverySlowSeconds: number,
	KnockbackHorizontal: number,
	KnockbackVertical: number,
	Dodge: { Distance: number, Duration: number, Cooldown: number, IFrameDelay: number, IFrameDuration: number },
}

local config: Configuracao = {
	BasicPostureDamage = 25,
	ArcaneDamage = 35,
	ArcanePostureDamage = 40,
	ArcaneManaCost = 25,
	ArcaneCooldown = 4,
	ArcaneRange = 12,
	ArcaneMinimumDot = 0.35,
	MaxPosture = 100,
	PostureRecoveryPerSecond = 15,
	PostureRecoveryDelay = 2,
	KnockdownSeconds = 3,
	RecoverySlowSeconds = 2,
	KnockbackHorizontal = 45,
	KnockbackVertical = 20,
	Dodge = {
		Distance = 20,
		Duration = 0.45,
		Cooldown = 0.85,
		IFrameDelay = 0.115,
		IFrameDuration = 0.22,
	},
}

return congelarProfundamente(config)

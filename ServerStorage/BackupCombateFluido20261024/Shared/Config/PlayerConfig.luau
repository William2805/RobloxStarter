--!strict

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
	MaxHealth: number,
	MaxMana: number,
	ManaRegenerationPerSecond: number,
	ManaRegenerationDelay: number,
	BaseWalkSpeed: number,
	MultiplicadorCorrida: number,
	CarrySpeedMultiplier: number,
	RecoverySlowMultiplier: number,
}

local config: Configuracao = {
	MaxHealth = 100,
	MaxMana = 100,
	ManaRegenerationPerSecond = 10,
	ManaRegenerationDelay = 2,
	BaseWalkSpeed = 16,
	MultiplicadorCorrida = 1.5,
	CarrySpeedMultiplier = 0.9,
	RecoverySlowMultiplier = 0.65,
}

return congelarProfundamente(config)
--!strict

local CombatMath = require(game:GetService("ReplicatedStorage").Shared.Combat.CombatMath)

-- Verifica saturação e quebra de postura, além dos limites de alcance e abertura do cone de ataque.
return function()
	local posture, broken = CombatMath.calcularProximaPostura(70, 40, 100)
	assert(posture == 100 and broken, "postura deveria quebrar")
	posture, broken = CombatMath.calcularProximaPostura(0, 25, 100)
	assert(posture == 25 and not broken, "postura básica incorreta")
	assert(
		CombatMath.estaDentroCone(
			Vector3.zero,
			Vector3.new(0, 0, -1),
			Vector3.new(0, 0, -5),
			8,
			0.5
		),
		"alvo frontal deveria estar no cone"
	)
	assert(
		not CombatMath.estaDentroCone(
			Vector3.zero,
			Vector3.new(0, 0, -1),
			Vector3.new(0, 0, 10),
			8,
			0.5
		),
		"alvo traseiro não deveria estar no cone"
	)
end

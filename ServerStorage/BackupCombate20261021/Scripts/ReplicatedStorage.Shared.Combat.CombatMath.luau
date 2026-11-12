--!strict

local CombatMath = {}

-- Soma dano não negativo à postura atual, limita o resultado ao máximo e informa se a postura foi quebrada.
function CombatMath.calcularProximaPostura(
	current: number,
	damage: number,
	maximum: number
): (number, boolean)
	local nextValue = math.clamp(current + math.max(damage, 0), 0, maximum)
	return nextValue, nextValue >= maximum
end

-- Verifica se o alvo está dentro do alcance e do ângulo frontal definido pelo produto escalar mínimo.
-- Pontos coincidentes são rejeitados para evitar normalizar um vetor sem direção.
function CombatMath.estaDentroCone(
	origin: Vector3,
	forward: Vector3,
	target: Vector3,
	range: number,
	minimumDot: number
): boolean
	local offset = target - origin
	if offset.Magnitude > range or offset.Magnitude == 0 then
		return false
	end
	return forward.Unit:Dot(offset.Unit) >= minimumDot
end

return table.freeze(CombatMath)

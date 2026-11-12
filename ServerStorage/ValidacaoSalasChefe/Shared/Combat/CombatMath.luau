local exigirOriginal = require
local function exigirModulo(modulo)
 local recipiente = game.ServerStorage:FindFirstChild("ValidacaoSalasChefe")
 if recipiente and typeof(modulo) == "Instance" then
  for _, par in {
   {game.ReplicatedStorage.Shared, recipiente.Shared},
   {game.ReplicatedStorage.Client, recipiente.Client},
   {game.ServerScriptService.Services, recipiente.Services},
  } do
   if modulo:IsDescendantOf(par[1]) then
    local nomes = {}
    local atual = modulo
    while atual ~= par[1] do table.insert(nomes,1,atual.Name); atual=atual.Parent end
    modulo=par[2]
    for _, nome in nomes do modulo=modulo[nome] end
    break
   end
  end
 end
 return exigirOriginal(modulo)
end
local require = exigirModulo
--!strict

local CombatMath = {}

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

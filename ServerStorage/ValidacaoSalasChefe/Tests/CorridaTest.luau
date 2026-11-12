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

local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasCorrida)

return function()
	assert(Regras.CalcularVelocidade(false, 1, false, false) == 16)
	assert(Regras.CalcularVelocidade(true, 1, false, false) == 24)
	for _, peso in { 0.95, 0.88, 0.78 } do
		assert(math.abs(Regras.CalcularVelocidade(true, peso, false, false) - 24 * peso) < 0.00001)
		assert(math.abs(Regras.CalcularVelocidade(true, peso, true, false) - 24 * peso * 0.65) < 0.00001)
	end
	assert(Regras.CalcularVelocidade(true, 0.78, true, true) == 0)
	assert(Regras.PodeCorrer(true, "Idle", false, false, true, false))
	assert(not Regras.PodeCorrer(false, "Idle", false, false, true, false))
	assert(not Regras.PodeCorrer(true, "Idle", true, false, true, false), "Combo mantido suspende a corrida entre golpes")
	for _, acao in { "Attacking", "Dodging", "Ragdoll" } do
		assert(not Regras.PodeCorrer(true, acao, false, false, true, false))
	end
	assert(not Regras.PodeCorrer(true, "Idle", false, true, true, false))
	assert(not Regras.PodeCorrer(true, "Idle", false, false, false, false))
	assert(not Regras.PodeCorrer(true, "Idle", false, false, true, true))
	assert(Regras.ObterAnimacao(false, false, true) == "corrida_livre")
	assert(Regras.ObterAnimacao(true, false, true) == "corrida_espada")
	assert(Regras.ObterAnimacao(false, true, true) == "corrida_bau")
	assert(Regras.ObterAnimacao(true, false, false) == "walk_espada")
	assert(Regras.ObterAnimacao(false, true, false) == "caminhada_bau")
end

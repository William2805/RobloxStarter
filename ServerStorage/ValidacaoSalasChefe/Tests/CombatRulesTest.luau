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

local CombatConfig = require(game:GetService("ReplicatedStorage").Shared.Config.CombatConfig)

local CombatRules = require(game:GetService("ReplicatedStorage").Shared.Combat.CombatRules)

-- Valida vetores recebidos, progressão e reset do combo, janelas temporais e bloqueios autoritativos da esquiva.
return function()
	assert(
		CombatConfig.Dodge.Distance == 20 and CombatConfig.Dodge.Duration == 0.45,
		"perfil de distancia do roll divergente"
	)
	assert(
		CombatConfig.Dodge.Cooldown == 0.85 and CombatConfig.Dodge.IFrameDuration == 0.22,
		"perfil defensivo do roll divergente"
	)
	assert(CombatRules.direcaoEhFinita(Vector3.new(1, 0, 0)), "direcao normal deveria ser valida")
	assert(not CombatRules.direcaoEhFinita(Vector3.zero), "direcao zero nao deveria ser valida")
	assert(not CombatRules.direcaoEhFinita(Vector3.new(0 / 0, 0, 0)), "NaN nao deveria ser valido")

	assert(CombatRules.obterProximaEtapaCombo(0, 0, 1, 3) == 1, "combo deve iniciar no golpe 1")
	assert(CombatRules.obterProximaEtapaCombo(1, 2, 1.5, 3) == 2, "combo deve avancar para golpe 2")
	assert(CombatRules.obterProximaEtapaCombo(2, 2, 1.5, 3) == 3, "combo deve avancar para golpe 3")
	assert(CombatRules.obterProximaEtapaCombo(3, 2, 1.5, 3) == 1, "combo completo deve reiniciar")
	assert(CombatRules.obterProximaEtapaCombo(2, 1, 1.5, 3) == 1, "combo expirado deve reiniciar")

	assert(not CombatRules.acaoDisponivel(2, 1.99), "acao nao pode ser cancelada antes do fim")
	assert(CombatRules.acaoDisponivel(2, 2), "acao deve liberar exatamente no fim")
	assert(CombatRules.estaInvulneravel(1.2, 1.1, 1.32), "centro do roll deve ter i-frames")
	assert(
		not CombatRules.estaInvulneravel(1.32, 1.1, 1.32),
		"fim da janela nao deve ser invulneravel"
	)

	assert(CombatRules.podeEsquivar(true, false, false, 1, 1, 2), "jogador livre deveria esquivar")
	assert(
		not CombatRules.podeEsquivar(true, false, true, 1, 1, 2),
		"carga vulneravel deve bloquear esquiva"
	)
	assert(
		not CombatRules.podeEsquivar(true, true, false, 1, 1, 2),
		"knockdown deve bloquear esquiva"
	)
	assert(
		not CombatRules.podeEsquivar(true, false, false, 3, 1, 2),
		"ataque deve bloquear esquiva"
	)
	assert(
		not CombatRules.podeEsquivar(true, false, false, 1, 3, 2),
		"cooldown deve bloquear esquiva"
	)
end

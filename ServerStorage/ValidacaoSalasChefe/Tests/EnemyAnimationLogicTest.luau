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

local ServerScriptService = game:GetService("ServerScriptService")

local Logic = require(ServerScriptService.Services.EnemyAnimationLogic)

-- Cria uma definição mínima e válida de animações que pode ser alterada isoladamente pelos cenários negativos do teste.
local function criarConjuntoAnimacoes()
	return {
		FolderName = "TestMonster",
		Idle = "Idle",
		Walk = "Walk",
		Attack = "Attack",
		Death = "Death",
		AttackHitTime = 0.3,
		DeathDuration = 1.1,
	}
end

-- Testa prioridade dos estados, disparo único de impacto e rejeição de definições ou catálogos incompletos.
return function()
	assert(Logic.SelecionarEstadoLocomocao(true, false, false) == "Idle", "parado deve usar Idle")
	assert(Logic.SelecionarEstadoLocomocao(true, false, true) == "Walk", "movimento deve usar Walk")
	assert(
		Logic.SelecionarEstadoLocomocao(true, true, true) == "Attack",
		"ataque deve ter prioridade"
	)
	assert(
		Logic.SelecionarEstadoLocomocao(false, true, true) == "Death",
		"morte deve ter prioridade máxima"
	)

	assert(not Logic.DeveDispararImpacto(true, true, 0.3, 0.3), "impacto não pode duplicar")
	assert(
		Logic.DeveDispararImpacto(false, true, 0, 0.3),
		"marcador Hit deve disparar imediatamente"
	)
	assert(
		not Logic.DeveDispararImpacto(false, false, 0.29, 0.3),
		"fallback não deve antecipar impacto"
	)
	assert(
		Logic.DeveDispararImpacto(false, false, 0.3, 0.3),
		"fallback deve disparar no tempo configurado"
	)

	local set = criarConjuntoAnimacoes()
	local valid, reason = Logic.ValidarDefinicao(set)
	assert(valid and reason == nil, "definição completa deveria ser válida")
	set.AttackHitTime = -1
	assert(not Logic.ValidarDefinicao(set), "tempo de impacto negativo deveria falhar")

	set = criarConjuntoAnimacoes()
	local monsters = Instance.new("Folder")
	local creature = Instance.new("Folder")
	creature.Name = set.FolderName
	creature.Parent = monsters
	for _, clipName in Logic.RequiredClips do
		local animation = Instance.new("Animation")
		animation.Name = (set :: any)[clipName]
		animation.Parent = creature
	end
	assert(Logic.ValidarCatalogo(monsters, set), "catálogo completo deveria ser válido")
	local attack = creature:FindFirstChild("Attack")
	assert(attack, "Attack de teste ausente")
	attack:Destroy()
	assert(not Logic.ValidarCatalogo(monsters, set), "catálogo sem Attack deveria falhar")
	monsters:Destroy()
end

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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local WeaponDefinitions = require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions)

-- Compara posição e orientação de dois CFrames para validar offsets de arma sem exigir igualdade binária.
local function referenciaisProximos(left: CFrame, right: CFrame): boolean
	local difference = left:ToObjectSpace(right)
	local _, angle = difference:ToAxisAngle()
	return difference.Position.Magnitude < 1e-5 and math.abs(angle) < 1e-5
end

-- Valida unicidade, atributos, modelos, lookup, offsets e regras específicas do combo das armas cadastradas.
return function()
	local seenIds: { [string]: boolean } = {}
	local seenLevels: { [number]: boolean } = {}
	local content = ServerStorage:FindFirstChild("Content")
	local props = if content then content:FindFirstChild("Props") else nil
	local equipment = if props then props:FindFirstChild("Equipment") else nil

	for _, definition in WeaponDefinitions.ObterTodos() do
		assert(definition.GripInset >= 0, `{definition.Id}: GripInset must not be negative`)
		assert(not seenIds[definition.Id], `ID de arma duplicado: {definition.Id}`)
		assert(not seenLevels[definition.Level], `nível de arma duplicado: {definition.Level}`)
		assert(
			definition.Damage > 0 and definition.Cooldown > 0 and definition.Range > 0,
			`{definition.Id}: atributos inválidos`
		)
		if definition.Combo then
			assert(#definition.Combo.Hits == 4, `{definition.Id}: combo precisa ter quatro golpes`)
			assert(definition.Combo.ResetSeconds > 0, `{definition.Id}: janela de reset invalida`)
			for _, hit in definition.Combo.Hits do
				assert(
					hit.Damage > 0
						and hit.Duration > 0
						and hit.HitTime >= 0
						and hit.HitTime < hit.Duration,
					`{definition.Id}: golpe de combo invalido`
				)
			end
		end
		assert(definition.TemplateName ~= "", `{definition.Id}: template ausente`)
		assert(
			WeaponDefinitions.ObterPorId(definition.Id) == definition,
			`{definition.Id}: lookup por ID inconsistente`
		)
		assert(
			WeaponDefinitions.ObterPorNivel(definition.Level) == definition,
			`{definition.Id}: lookup por nível inconsistente`
		)
		if equipment then
			assert(
				equipment:FindFirstChild(definition.TemplateName),
				`{definition.Id}: modelo ausente em ServerStorage.Content.Props.Equipment`
			)
		end
		seenIds[definition.Id] = true
		seenLevels[definition.Level] = true
	end

	local starter = WeaponDefinitions.ObterPorId("StarterSword")
	local upgraded = WeaponDefinitions.ObterPorId("UpgradedSword")
	local starterCombo = if starter then starter.Combo else nil
	assert(
		starterCombo
			and starterCombo.Hits[1].Damage == 20
			and starterCombo.Hits[2].Damage == 20
			and starterCombo.Hits[3].Damage == 20
			and starterCombo.Hits[4].Damage == 32,
		"Espada Inicial precisa usar dano 20/20/20/32"
	)
	assert(
		starterCombo.Hits[1].Knockback == 0
			and starterCombo.Hits[2].Knockback == 0
			and starterCombo.Hits[3].Knockback == 0
			and starterCombo.Hits[4].Knockback > 0,
		"somente o finisher deve aplicar knockback"
	)
	assert(
		starter and referenciaisProximos(starter.VisualOffset, CFrame.Angles(math.rad(90), 0, 0)),
		"Espada Inicial precisa usar +90° em X"
	)
	assert(
		upgraded
			and upgraded.FlipGripLongAxis
			and referenciaisProximos(upgraded.VisualOffset, CFrame.identity),
		"Espada Aprimorada precisa inverter o eixo longitudinal pelo Grip"
	)
	assert(
		upgraded.GripAtOppositeLongAxisEnd and upgraded.GripInset > 0,
		"Espada Aprimorada precisa posicionar o cabo, e não a ponta, no Handle"
	)
	assert(
		WeaponDefinitions.ObterPorNivel(999) == nil,
		"nível desconhecido não pode selecionar uma arma"
	)
end

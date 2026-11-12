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

local Types = require(script.Parent.Parent.Types)
local AnimacoesJogador = require(script.Parent.Parent.Config.AnimacoesJogador)

-- Torna imutável a configuração visual recebida para impedir alterações acidentais nas definições compartilhadas.
local function congelarEfeito(
	definition: Types.WeaponEffectDefinition
): Types.WeaponEffectDefinition
	return table.freeze(definition)
end

-- Mantém o dano e o tempo de acerto autoritativos alinhados aos quatro clipes.
local function criarCombo(danoBasico: number, danoFinal: number): Types.WeaponComboDefinition
	local golpes: { Types.WeaponComboHitDefinition } = {}
	for indice, animacao in AnimacoesJogador.Ataques do
		local finalizador = indice == #AnimacoesJogador.Ataques
		table.insert(golpes, table.freeze({
			Damage = if finalizador then danoFinal else danoBasico,
			Duration = animacao.Recuperacao,
			HitTime = animacao.TempoAcerto,
			Knockback = if finalizador then 65 else 0,
		}))
	end
	return table.freeze({
		ResetSeconds = AnimacoesJogador.TempoReinicioCombo,
		Hits = table.freeze(golpes),
	})
end

local StarterSword: Types.WeaponDefinition = table.freeze({
	Id = "StarterSword",
	Level = 1,
	DisplayName = "Espada Inicial",
	TemplateName = "StarterSword",
	ToolTip = "Combo de 4 golpes; o golpe final causa mais dano e empurra",
	Damage = 20,
	Cooldown = 0.7,
	Range = 8,
	Combo = criarCombo(20, 32),
	VisualOffset = CFrame.Angles(0, math.rad(90), 0),
	FlipGripLongAxis = false,
	GripAtOppositeLongAxisEnd = false,
	GripInset = 0,
	Effects = congelarEfeito({
		AccentColor = Color3.fromRGB(185, 195, 210),
		MaterialOverride = nil,
		HighlightFillTransparency = 0.92,
		HighlightOutlineTransparency = 0.45,
		TrailEnabled = false,
		TrailLifetime = 0.1,
		ParticleRate = 0,
		LightBrightness = 0,
		LightRange = 0,
	}),
})

local UpgradedSword: Types.WeaponDefinition = table.freeze({
	Id = "UpgradedSword",
	Level = 2,
	DisplayName = "Espada Aprimorada",
	TemplateName = "UpgradedSword",
	ToolTip = "Equipe para atacar",
	Damage = 28,
	Cooldown = 0.7,
	Range = 8,
	Combo = criarCombo(28, 45),
	VisualOffset = CFrame.identity,
	FlipGripLongAxis = true,
	GripAtOppositeLongAxisEnd = true,
	GripInset = 0.35,
	Effects = congelarEfeito({
		AccentColor = Color3.fromRGB(84, 188, 255),
		MaterialOverride = Enum.Material.Neon,
		HighlightFillTransparency = 0.82,
		HighlightOutlineTransparency = 0.15,
		TrailEnabled = false,
		TrailLifetime = 0.16,
		ParticleRate = 8,
		LightBrightness = 1.5,
		LightRange = 10,
	}),
})

local byId: { [string]: Types.WeaponDefinition } = {
	[StarterSword.Id] = StarterSword,
	[UpgradedSword.Id] = UpgradedSword,
}
local byLevel: { [number]: Types.WeaponDefinition } = {
	[StarterSword.Level] = StarterSword,
	[UpgradedSword.Level] = UpgradedSword,
}
local all = table.freeze({ StarterSword, UpgradedSword })

local WeaponDefinitions = {}

-- Retorna a definição imutável registrada para o identificador exato da arma.
function WeaponDefinitions.ObterPorId(id: string): Types.WeaponDefinition?
	return byId[id]
end

-- Normaliza o nível para inteiro e retorna a definição de arma correspondente, se cadastrada.
function WeaponDefinitions.ObterPorNivel(level: number): Types.WeaponDefinition?
	return byLevel[math.floor(level)]
end

-- Disponibiliza a lista imutável de todas as armas na ordem definida pelo catálogo.
function WeaponDefinitions.ObterTodos(): { Types.WeaponDefinition }
	return all
end

return table.freeze(WeaponDefinitions)

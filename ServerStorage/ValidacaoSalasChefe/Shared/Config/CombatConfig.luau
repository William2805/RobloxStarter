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

local congelarProfundamente = require(script.Parent.Parent.Utils.DeepFreeze)

export type Configuracao = {
	ArcaneDamage: number,
	ArcaneManaCost: number,
	ArcaneCooldown: number,
	ArcaneRange: number,
	ArcaneMinimumDot: number,
	Dodge: { Distance: number, Duration: number, Cooldown: number, IFrameDelay: number, IFrameDuration: number },
}

local config: Configuracao = {
	ArcaneDamage = 35,
	ArcaneManaCost = 25,
	ArcaneCooldown = 4,
	ArcaneRange = 12,
	ArcaneMinimumDot = 0.35,
	Dodge = {
		Distance = 20,
		Duration = 0.45,
		Cooldown = 0.85,
		IFrameDelay = 0.115,
		IFrameDuration = 0.22,
	},
}

return congelarProfundamente(config)

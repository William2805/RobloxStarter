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

local Configuracao = require(script.Parent.Parent.Config.PlayerConfig)
local RegrasCorrida = {}

function RegrasCorrida.PodeCorrer(solicitada: boolean, acao: string, ataqueMantido: boolean,
	derrubado: boolean, vivo: boolean, sentado: boolean): boolean
	return solicitada and acao == "Idle" and not ataqueMantido and not derrubado and vivo and not sentado
end

function RegrasCorrida.CalcularVelocidade(correndo: boolean, multiplicadorPeso: number,
	recuperando: boolean, derrubado: boolean): number
	if derrubado then return 0 end
	return Configuracao.BaseWalkSpeed * (if correndo then Configuracao.MultiplicadorCorrida else 1)
		* multiplicadorPeso * (if recuperando then Configuracao.RecoverySlowMultiplier else 1)
end

function RegrasCorrida.ObterAnimacao(equipada: boolean, carregandoBau: boolean, correndo: boolean): string
	if carregandoBau then return if correndo then "corrida_bau" else "caminhada_bau" end
	if equipada then return if correndo then "corrida_espada" else "walk_espada" end
	return if correndo then "corrida_livre" else "walk"
end

return table.freeze(RegrasCorrida)
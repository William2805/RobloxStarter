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

local Cache = require(game:GetService("ReplicatedStorage").Shared.Utils.CacheAnimacoes)

return function()
	local carregamentos, descartes = 0, 0
	local aoDestruir: (() -> ())? = nil
	local animador: any = {
		Destroying = {Once = function(_evento: any, retorno: () -> ()) aoDestruir = retorno end},
		LoadAnimation = function(_animador: any, _animacao: Animation)
			carregamentos += 1
			return {Destroy = function() descartes += 1 end}
		end,
	}
	local primeira = Cache.Obter(animador, "rbxassetid://1", "Teste")
	assert(Cache.Obter(animador, "rbxassetid://1", "Teste") == primeira)
	assert(carregamentos == 1, "Reequipar deve reutilizar a trilha")
	Cache.Obter(animador, "rbxassetid://2", "Outra")
	assert(aoDestruir)
	local retorno = aoDestruir :: () -> ()
	retorno()
	assert(descartes == 2, "Destruir o Animator deve liberar todas as trilhas")
	Cache.Liberar(animador)
	assert(descartes == 2, "Limpeza deve ser idempotente")
	assert(Cache.Obter(animador, "rbxassetid://1", "NovoPersonagem") ~= primeira)
	Cache.Liberar(animador)
end

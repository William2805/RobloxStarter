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

local Apoio = require(script.Parent.ApoioTesouros)

return function()
	Apoio.Executar(function(contexto)
		local dados = require(contexto.Servicos.DataService)
		assert(dados:Carregar(contexto.Jogador))
		local perfil = dados:ObterPerfil(contexto.Jogador)
		local carga = { InstanceId = "commit", Kind = "Treasure", RewardId = "CommonRelic", Tier = 0, Rarity = "Common", IncomePerSecond = 100, AcquiredAt = 100 }
		assert(dados:AdicionarCargaSegura(contexto.Jogador, carga))
		local origem = perfil.SecuredCargo
		assert(not dados:DepositarCargaNoPedestal(contexto.Jogador, 1.5, carga.InstanceId) and perfil.SecuredCargo == origem)
		local replicar = contexto.Jogador.SetAttribute
		contexto.Jogador.SetAttribute = function() error("falha de replicação simulada") end
		assert(dados:DepositarCargaNoPedestal(contexto.Jogador, 1, carga.InstanceId), "falha visual desfez commit")
		assert(#perfil.SecuredCargo == 0 and perfil.Pedestals["1"].InstanceId == carga.InstanceId)
		assert(dados:RetirarCargaDoPedestal(contexto.Jogador, 1, carga.InstanceId))
		assert(#perfil.SecuredCargo == 1 and not perfil.Pedestals["1"])
		assert(not dados:RetirarCargaDoPedestal(contexto.Jogador, 1, carga.InstanceId), "retirada repetida aceita")
		contexto.Jogador.SetAttribute = replicar
		-- Libera somente o perfil de memória desta cópia do serviço.
		dados:Liberar(contexto.Jogador)
	end)
end

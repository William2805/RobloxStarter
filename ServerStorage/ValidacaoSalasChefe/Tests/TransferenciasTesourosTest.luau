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

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local ProfileSchema = require(Shared.Data.ProfileSchema)
local Transferencias = require(Shared.Data.TransferenciasTesouros)
local TreasureEconomy = require(Shared.Loot.TreasureEconomy)

return function()
	local perfil = ProfileSchema.criarPadrao(100)
	local carga: Types.SecuredCargoRecord = { InstanceId = "transferencia", Kind = "Chest", RewardId = "CommonRelic", Tier = 1, Rarity = "Common", IncomePerSecond = 100, AcquiredAt = 100 }
	table.insert(perfil.SecuredCargo, carga)
	local cargas, pedestais = perfil.SecuredCargo, perfil.Pedestals
	for _, indice in { 0, -1, 1.5, math.huge, 0/0, perfil.PedestalCapacity + 1 } do
		assert(not Transferencias.PrepararDeposito(perfil, indice, carga.InstanceId, 100), "slot inválido aceito")
	end
	assert(not Transferencias.PrepararDeposito(perfil, 1, "ausente", 100))
	assert(perfil.SecuredCargo == cargas and perfil.Pedestals == pedestais and #cargas == 1, "rejeição alterou perfil")
	local preparado = assert(Transferencias.PrepararDeposito(perfil, 1, carga.InstanceId, 100))
	assert(#preparado.Cargas == 0 and preparado.Pedestais["1"].InstanceId == carga.InstanceId)
	assert(#cargas == 1 and not pedestais["1"], "preparação alterou origem")
	assert(preparado.Pedestais["1"].OpenCompleteAt == 100 + TreasureEconomy.calcularSegundosAbertura(carga.RewardId, carga.IncomePerSecond))
	perfil.SecuredCargo, perfil.Pedestals = preparado.Cargas, preparado.Pedestais
	assert(not Transferencias.PrepararRetirada(perfil, 1, carga.InstanceId, 100), "baú em abertura retirado")
	assert(not Transferencias.PrepararDeposito(perfil, 1, "outro", 100), "slot ocupado aceito")
	perfil.Pedestals["1"].State = "Displayed"
	assert(not Transferencias.PrepararRetirada(perfil, 1, "outro-guid", 100), "GUID substituído aceito")
	local retirado = assert(Transferencias.PrepararRetirada(perfil, 1, carga.InstanceId, 100))
	assert(retirado.Cargas[1].Kind == "Treasure" and retirado.Cargas[1].IncomePerSecond == carga.IncomePerSecond and not retirado.Pedestais["1"])
	assert(perfil.Pedestals["1"], "retirada preparada alterou origem")
	for indice = 1, 100 do
		local copia = table.clone(carga)
		copia.InstanceId = `cheio-{indice}`
		table.insert(perfil.SecuredCargo, copia)
	end
	assert(not Transferencias.PrepararRetirada(perfil, 1, carga.InstanceId, 100), "inventário cheio aceito")
	assert(#perfil.SecuredCargo == 100 and perfil.Pedestals["1"], "rejeição perdeu tesouro")
	perfil.SecuredCargo = { table.clone(carga), table.clone(carga) }
	perfil.Pedestals = {}
	assert(not Transferencias.PrepararDeposito(perfil, 1, carga.InstanceId, 100), "GUID duplicado aceito")
	perfil.SecuredCargo = { table.clone(carga) }
	perfil.Pedestals["2"] = preparado.Pedestais["1"]
	assert(not Transferencias.PrepararDeposito(perfil, 1, carga.InstanceId, 100), "GUID em outro pedestal aceito")
	perfil.Pedestals = {}
	perfil.SecuredCargo[1].RewardId = "inexistente"
	assert(not Transferencias.PrepararDeposito(perfil, 1, carga.InstanceId, 100), "recompensa desconhecida aceita")
end

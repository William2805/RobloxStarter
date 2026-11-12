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

local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local ProfileSchema = require(script.Parent.ProfileSchema)
local TreasureDefinitions = require(Shared.Definitions.TreasureDefinitions)
local TreasureEconomy = require(Shared.Loot.TreasureEconomy)

local TransferenciasTesouros = {}
export type Colecoes = {
	Cargas: { Types.SecuredCargoRecord },
	Pedestais: { [string]: Types.TreasureRecord },
}

local function indiceValido(perfil: Types.PlayerProfileV4, indice: number): boolean
	return indice == indice and indice % 1 == 0 and indice >= 1 and indice <= perfil.PedestalCapacity
end

local function prepararColecoes(perfil: Types.PlayerProfileV4): (Types.PlayerProfileV4, Colecoes)
	local candidato = table.clone(perfil)
	candidato.SecuredCargo = table.clone(perfil.SecuredCargo)
	candidato.Pedestals = table.clone(perfil.Pedestals)
	return candidato, { Cargas = candidato.SecuredCargo, Pedestais = candidato.Pedestals }
end

-- Prepara a transferência sem alterar nenhuma coleção ou registro do perfil recebido.
function TransferenciasTesouros.PrepararDeposito(
	perfil: Types.PlayerProfileV4,
	indice: number,
	identificador: string,
	agora: number
): (Colecoes?, string?)
	if not indiceValido(perfil, indice) then return nil, "slot inválido" end
	local chave = tostring(indice)
	if perfil.Pedestals[chave] then return nil, "pedestal ocupado" end
	local posicao: number? = nil
	local carga: Types.SecuredCargoRecord? = nil
	for atual, registro in perfil.SecuredCargo do
		if registro.InstanceId == identificador then
			if carga then return nil, "GUID duplicado" end
			posicao, carga = atual, registro
		end
	end
	if not carga or not posicao then return nil, "carga ausente" end
	if carga.InstanceId == "" or not TreasureDefinitions.ObterPorId(carga.RewardId) then
		return nil, "recompensa inválida"
	end
	if carga.Kind ~= "Chest" and carga.Kind ~= "Treasure" then return nil, "tipo inválido" end
	local renda = TreasureEconomy.sanitizarRenda(carga.RewardId, carga.IncomePerSecond)
	local abrindo = carga.Kind == "Chest"
	local registro: Types.TreasureRecord = {
		InstanceId = carga.InstanceId,
		DefinitionId = carga.RewardId,
		IncomePerSecond = renda,
		State = if abrindo then "Opening" else "Displayed",
		OpenCompleteAt = if abrindo then agora + TreasureEconomy.calcularSegundosAbertura(carga.RewardId, renda) else 0,
	}
	local candidato, colecoes = prepararColecoes(perfil)
	table.remove(colecoes.Cargas, posicao)
	if not ProfileSchema.podePosicionar(candidato, indice, registro) then return nil, "transferência inválida" end
	colecoes.Pedestais[chave] = registro
	return colecoes, nil
end

function TransferenciasTesouros.PrepararRetirada(
	perfil: Types.PlayerProfileV4,
	indice: number,
	identificadorEsperado: string,
	agora: number
): (Colecoes?, string?)
	if not indiceValido(perfil, indice) then return nil, "slot inválido" end
	local chave = tostring(indice)
	local registro = perfil.Pedestals[chave]
	if not registro or registro.InstanceId ~= identificadorEsperado then return nil, "item substituído ou ausente" end
	if registro.State ~= "Displayed" then return nil, "baú ainda abrindo" end
	local recompensa = TreasureDefinitions.ObterPorId(registro.DefinitionId)
	if not recompensa then return nil, "recompensa inválida" end
	local carga: Types.SecuredCargoRecord = {
		InstanceId = registro.InstanceId,
		Kind = "Treasure",
		RewardId = registro.DefinitionId,
		Tier = 0,
		Rarity = recompensa.Rarity,
		IncomePerSecond = TreasureEconomy.sanitizarRenda(registro.DefinitionId, registro.IncomePerSecond),
		AcquiredAt = agora,
	}
	local candidato, colecoes = prepararColecoes(perfil)
	colecoes.Pedestais[chave] = nil
	if not ProfileSchema.podeAdicionarCargaSegura(candidato, carga) then
		return nil, "inventário cheio ou GUID duplicado"
	end
	table.insert(colecoes.Cargas, carga)
	return colecoes, nil
end

return table.freeze(TransferenciasTesouros)

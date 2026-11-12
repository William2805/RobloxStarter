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

-- Congela tabelas aninhadas sem modificar instâncias, preservando referências e ciclos.
local function congelarProfundamente<T>(valor: T): T
	local visitadas: { [any]: boolean } = {}
	local function visitar(atual: any)
		if type(atual) ~= "table" or visitadas[atual] then
			return
		end
		visitadas[atual] = true
		for chave, filho in atual do
			visitar(chave)
			visitar(filho)
		end
		if not table.isfrozen(atual) then
			table.freeze(atual)
		end
	end
	visitar(valor)
	return valor
end

return congelarProfundamente

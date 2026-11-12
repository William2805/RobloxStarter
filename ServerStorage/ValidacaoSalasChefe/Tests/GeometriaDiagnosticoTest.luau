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

local Armazenamento = game:GetService("ReplicatedStorage")
local Geometria = require(Armazenamento.Shared.Combat.GeometriaDiagnostico)
local Matematica = require(Armazenamento.Shared.Combat.CombatMath)

return function()
	for _, direcao in {Vector3.zAxis, Vector3.xAxis, -Vector3.yAxis} do
		for _, minimo in {-1, -0.2, -0.1, -0.05, 0.15, 0.8} do
			local origem = Vector3.new(3, 8, -4)
			local alcance = 6
			local quadro, tamanho = Geometria.ObterCaixa(origem, direcao, alcance, minimo)
			local base = Geometria.ObterQuadro(origem, direcao)
			for indice = 0, 12 do
				local angulo = math.acos(minimo) * indice / 12
				for giro = 0, 7 do
					local ponto = Geometria.ObterPonto(base, alcance, angulo, giro * math.pi / 4)
					local localizacao = quadro:PointToObjectSpace(ponto)
					assert(math.abs(localizacao.X) <= tamanho.X / 2 + 0.0001)
					assert(math.abs(localizacao.Y) <= tamanho.Y / 2 + 0.0001)
					assert(math.abs(localizacao.Z) <= tamanho.Z / 2 + 0.0001)
					assert(Matematica.estaDentroCone(origem, direcao, origem + (ponto - origem) * 0.999, alcance, minimo - 0.0001))
				end
			end
		end
	end
end

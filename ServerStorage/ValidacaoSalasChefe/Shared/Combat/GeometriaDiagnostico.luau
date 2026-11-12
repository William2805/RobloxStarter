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

local Geometria = {}

function Geometria.ObterQuadro(origem: Vector3, direcao: Vector3): CFrame
	local frente = direcao.Unit
	local cima = if math.abs(frente:Dot(Vector3.yAxis)) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(origem, origem + frente, cima)
end

-- Limites do setor esferico usado por estaDentroCone, inclusive angulos maiores que 90 graus.
function Geometria.ObterCaixa(origem: Vector3, direcao: Vector3, alcance: number, minimo: number): (CFrame, Vector3)
	local limite = math.clamp(minimo, -1, 1)
	local inicio = math.min(0, alcance * limite)
	local raio = if limite <= 0 then alcance else alcance * math.sqrt(1 - limite * limite)
	local quadro = Geometria.ObterQuadro(origem, direcao)
	return quadro * CFrame.new(0, 0, -(inicio + alcance) / 2), Vector3.new(2 * raio, 2 * raio, alcance - inicio)
end

function Geometria.ObterPonto(quadro: CFrame, alcance: number, angulo: number, giro: number): Vector3
	return quadro:PointToWorldSpace(Vector3.new(
		alcance * math.sin(angulo) * math.cos(giro),
		alcance * math.sin(angulo) * math.sin(giro),
		-alcance * math.cos(angulo)
	))
end

return Geometria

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
local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoAtaques)
local Regras = {}

function Regras.ObterAngulo(anterior: CFrame, atual: CFrame): number
 local frenteAnterior, frenteAtual = anterior.LookVector, atual.LookVector
 return math.atan2(frenteAnterior:Cross(frenteAtual).Y, math.clamp(frenteAnterior:Dot(frenteAtual), -1, 1))
end

function Regras.ObterSubdivisoes(anterior: CFrame, atual: CFrame, intervalo: number): number
 local distancia = (atual.Position - anterior.Position).Magnitude
 local angulo = math.abs(Regras.ObterAngulo(anterior, atual))
 local quantidade = math.max(1, math.ceil(distancia / Configuracao.PassoVarredura), math.ceil(angulo / Configuracao.PassoAngularVarredura))
 if intervalo < 0 or intervalo > Configuracao.IntervaloMaximoVarredura
  or quantidade > Configuracao.MaximoSubdivisoesVarredura then return 0 end
 return quantidade
end

function Regras.InterpolarRaiz(anterior: CFrame, atual: CFrame, progresso: number): CFrame
 local posicao = anterior.Position:Lerp(atual.Position, progresso)
 local frente = CFrame.fromAxisAngle(Vector3.yAxis, Regras.ObterAngulo(anterior, atual) * progresso):VectorToWorldSpace(anterior.LookVector)
 return CFrame.lookAt(posicao, posicao + frente)
end

return Regras

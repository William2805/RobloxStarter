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
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasVarredura)
return function()
 local inicio = CFrame.identity
 assert(Regras.ObterSubdivisoes(inicio, CFrame.new(2,0,0), 1/60) == 4)
 assert(Regras.ObterSubdivisoes(inicio, CFrame.new(100,0,0), 1/60) == 0, "Teleporte nao forma corredor")
 assert(Regras.ObterSubdivisoes(inicio, CFrame.new(2,0,0), .151) == 0)
 for _, graus in {90, 180, -90, -180} do
  local destino = CFrame.new(3,0,0) * CFrame.Angles(0, math.rad(graus), 0)
  local quantidade = Regras.ObterSubdivisoes(inicio, destino, .1)
  assert(quantidade > 0 and quantidade <= 64)
  local anterior = inicio
  for indice = 1, quantidade do
   local atual = Regras.InterpolarRaiz(inicio, destino, indice/quantidade)
   assert((atual.Position-anterior.Position).Magnitude <= .5001)
   assert(math.abs(Regras.ObterAngulo(anterior,atual)) <= math.rad(5.001))
   anterior = atual
  end
  assert(anterior.LookVector:Dot(destino.LookVector) > .9999)
 end
 for _, quadros in {30, 60, 144} do
  local anterior = inicio
  local anguloTotal = 0
  local tempo = 0
  while tempo < .3 do
   local intervalo = math.min(1/quadros, .3-tempo)
   tempo += intervalo
   local atual = CFrame.Angles(0, math.pi*2*tempo/.3, 0)
   local quantidade = Regras.ObterSubdivisoes(anterior,atual,intervalo)
   assert(quantidade > 0)
   anguloTotal += math.abs(Regras.ObterAngulo(anterior,atual))
   anterior = atual
  end
  assert(math.abs(anguloTotal-math.pi*2) < .0001, "Volta completa nao tem teto acumulado")
 end
end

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
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
return function()
 for _, inicial in {"Frente", "Direita", "Esquerda", "Tras"} do
  local prazos = {Curto=0, Frontal=0}
  Regras.RegistrarUso(prazos, inicial, 10)
  local grupo = Regras.ObterGrupoRecarga(inicial)
  local recarga = if grupo == "Frontal" then 5 else 2
  for _, modalidade in {"Frente", "Direita", "Esquerda", "Tras"} do
   if Regras.ObterGrupoRecarga(modalidade) == grupo then
    assert(not Regras.RecargaDisponivel(prazos, modalidade, 10 + recarga - .001))
    assert(Regras.RecargaDisponivel(prazos, modalidade, 10 + recarga))
   else
    assert(Regras.RecargaDisponivel(prazos, modalidade, 10), "Grupo independente nao pode ser consumido")
   end
  end
 end
 local prazos = {Curto=0, Frontal=0}
 Regras.RegistrarUso(prazos, "Frente", 10)
 Regras.RegistrarUso(prazos, "Tras", 11)
 assert(prazos.Frontal == 15 and prazos.Curto == 13)
 assert(Regras.ObterVelocidade("Direita",0.1)==55)
 assert(Regras.ObterVelocidade("Esquerda",0.1)==55)
 assert(Regras.ObterVelocidade("Frente",0.1)==75)
 assert(Regras.ObterVelocidade("Frente",0.5)==0)
 assert(Regras.ObterVelocidade("Tras",0.1)==80)
 assert(Regras.ObterVelocidade("Tras",0.3)==0)
 assert(Regras.ObterVelocidade("Tras",0.61)==0)
 assert(Regras.ObterVelocidade("Tras",0.86)==0)
 assert(Regras.ObterDistancia("Frente")>18 and Regras.ObterDistancia("Frente")<22)
 assert(Regras.ObterDistancia("Direita")>14 and Regras.ObterDistancia("Direita")<17)
 assert(Regras.ObterDistancia("Tras")==20)
 assert(Regras.ObterDuracao("Direita")==0.35)
 assert(math.abs(Regras.ObterDuracao("Tras")-0.25)<0.00001)
 assert(math.abs(Regras.ObterDuracaoTotal("Frente")-(0.4+10/24))<0.00001)
end

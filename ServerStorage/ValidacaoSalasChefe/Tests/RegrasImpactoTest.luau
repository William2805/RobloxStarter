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
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasImpacto)
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoImpactos)
local RegrasDash = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
return function()
 local frente = Vector3.new(0, 0, -1)
 for _, angulo in { -87.5, 87.5, 0 } do
  local origem = CFrame.Angles(0, math.rad(angulo), 0).LookVector * 4
  assert(Regras.Bloqueia(frente, Vector3.zero, origem))
 end
 for _, angulo in { -87.51, 87.51, 180 } do
  local origem = CFrame.Angles(0, math.rad(angulo), 0).LookVector * 4
  assert(not Regras.Bloqueia(frente, Vector3.zero, origem))
 end
 assert(Regras.Bloqueia(frente, Vector3.zero, Vector3.new(0, 100, -4)), "Abertura horizontal")
 assert(Regras.ObterVariante(3, true, true, true, true) == "Normal")
 assert(Regras.ObterVariante(4, false, false, false, true) == "Normal")
 assert(Regras.ObterVariante(4, true, true, false, true) == "Uppercut")
 assert(Regras.ObterVariante(4, true, true, false, false) == "Normal", "Uppercut nao pode comecar no ar")
 assert(Regras.ObterVariante(4, false, true, true, false) == "Downslam")
 assert(not Regras.PodeAtingir(true, false, false))
 assert(Regras.PodeAtingir(true, true, false))
 assert(not Regras.PodeAtingir(true, true, true))
 local normal = Regras.ObterImpulso("Normal", frente)
 assert(normal.Z == -RegrasDash.ObterVelocidade("Direita", 0) and normal.Y == 0, "M4 usa impulso lateral sem elevacao")
 local distancia = 0
 local intervalo = 1 / 10000
 for tempo = intervalo / 2, RegrasDash.ObterDuracao("Direita"), intervalo do
  distancia += RegrasDash.ObterVelocidade("Direita", tempo) * intervalo
 end
 assert(math.abs(distancia-RegrasDash.ObterDistancia("Direita")) < .001, "Perfil normal percorre a distancia lateral")
 for _, gravidade in {98.1,196.2,300} do
  local impulso = Regras.ObterImpulso("Uppercut",Vector3.new(3,7,-2),gravidade)
  assert(impulso.X == 0 and impulso.Z == 0, "Uppercut exclusivamente vertical")
  local velocidade = impulso.Y
  assert(math.abs(velocidade*velocidade/(2*gravidade)-12)<0.001,"Uppercut precisa compensar a gravidade")
 end
 assert(Regras.ObterImpulso("Downslam", frente).Y == -110)
 assert(Configuracao.DuracaoStun > 0 and Configuracao.DuracaoRagdoll == 3)
end

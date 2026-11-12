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
local Regras = require(game.ReplicatedStorage.Shared.Combat.RegrasDash)
return function()
 for _, modalidade in {"Direita", "Esquerda", "Frente"} do
  local duracao = Regras.ObterDuracaoImpulso(modalidade)
  local anterior = math.huge
  for indice = 0, 100 do
   local velocidade = Regras.ObterVelocidade(modalidade, duracao * indice / 100)
   assert(velocidade >= 0 and velocidade <= anterior + .0001, "Perfil nao acelera novamente durante a parada")
   anterior = velocidade
  end
  assert(Regras.ObterVelocidade(modalidade, duracao) == 0)
  assert(Regras.ObterVelocidade(modalidade, -1) == 0)
  for _, quadros in {30, 60, 144} do
   local tempo, distancia = 0, 0
   while tempo < duracao do
    local intervalo = math.min(1 / quadros, duracao - tempo)
    distancia += Regras.ObterVelocidade(modalidade, tempo + intervalo / 2) * intervalo
    tempo += intervalo
   end
   assert(math.abs(distancia - Regras.ObterDistancia(modalidade)) < .12, "Alcance independente da frequencia de atualizacao")
  end
 end
 for _, inicio in {0.1, 0.18, 0.25, 0.3} do
  local velocidade = Regras.ObterVelocidade("Frente", inicio)
  assert(Regras.ObterFatorFrenagem(0, .16) == 1 and Regras.ObterFatorFrenagem(.16, .16) == 0)
  for _, quadros in {30, 60, 144} do
   local tempo, distancia, anterior = 0, 0, velocidade
   while tempo < .16 do
    local intervalo = math.min(1 / quadros, .16 - tempo)
    local atual = velocidade * Regras.ObterFatorFrenagem(tempo, .16)
    assert(atual >= 0 and atual <= anterior + .0001)
    distancia += velocidade * Regras.ObterFatorFrenagem(tempo + intervalo / 2, .16) * intervalo
    anterior = atual; tempo += intervalo
   end
   assert(math.abs(distancia - velocidade * .08) < .01, "Deslize varia menos de 0,01 stud entre FPS")
  end
 end
 for _, limite in {.18, .28, .3, .46} do
  assert(math.abs(Regras.ObterVelocidade("Frente", limite - .000001) - Regras.ObterVelocidade("Frente", limite)) < .01, "Transicoes continuas")
 end
 assert(Regras.ObterVelocidade("Frente", .4) > 0, "Frenagem atravessa inicio do golpe sem reiniciar")
 assert(Regras.ObterDistancia("Direita") > 14 and Regras.ObterDistancia("Direita") < 17)
 assert(Regras.ObterDistancia("Esquerda") == Regras.ObterDistancia("Direita"))
 assert(Regras.ObterDistancia("Frente") > 18 and Regras.ObterDistancia("Frente") < 22)
 assert(Regras.ObterVelocidade("Frente", .1) == 75)
 assert(math.abs(Regras.ObterVelocidade("Frente", .29) - 22) < .001)
 assert(Regras.ObterVelocidade("Tras", .1) == 80, "Recuo conserva perfil anterior")
end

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
local congelar = require(script.Parent.Parent.Utils.DeepFreeze)
return congelar({
 Pasta = "EfeitosCombateKit",
 DistanciaMaxima = 150,
 ValidadeEvento = 1,
 IntervaloCorrida = 0.1,
 ExibirEfeitosCorrida = false,
 DuracaoMaximaSom = 8,
 DuracaoMaximaParticulas = 10,
 Volume = 0.55,
 DeslocamentoCorrida = Vector3.new(0,-2.4,0),
 AfastamentoCorrida = 0.65,
 Corte = "Corte",
 Bloqueio = "Bloqueio",
 Dash = "Dash",
 Corrida = "Corrida",
 Sons = {Golpe="Golpe", Acerto="Acerto", AcertoForte="AcertoForte", Bloqueio="Bloqueio", Dash="Dash"},
})

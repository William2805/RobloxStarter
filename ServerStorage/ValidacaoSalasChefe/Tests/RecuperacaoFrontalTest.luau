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
local Regras=require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
local Configuracao=require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)
return function()
 assert(Configuracao.TempoAcerto==0.4 and Configuracao.JanelaAcertoFrontal==0.12)
 assert(Configuracao.RecuperacaoErroFrontal==0.5)
 assert(Regras.ObterVelocidade("Frente",0.51)==0,"A janela do golpe nao prolonga o impulso")
 assert(Regras.ValidarDeslocamento("Frente",0.4,0.1,0,0),"Parede nao deve exigir completar o percurso")
 assert(Regras.ValidarDeslocamento("Frente",0.4,0.1,20,0),"Parar apos mover tambem e valido")
 assert(not Regras.ValidarDeslocamento("Frente",0.1,0.01,0,100),"Velocidade impossivel deve ser rejeitada")
end

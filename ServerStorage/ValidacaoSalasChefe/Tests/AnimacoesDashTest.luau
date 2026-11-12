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
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
return function()
 local fontes = game.ServerStorage.AnimacoesFonte.CombateFluidoR6
 local catalogo = Armazenamento.Shared.Animations.Player.CombateFluidoR6
 for modalidade, nome in {Direita="Dash_Direita",Esquerda="Dash_Esquerda",Tras="Dash_Tras",Frente="Dash_Avanco"} do
  local sequencia = fontes[nome]
  assert(catalogo[nome].AnimationId == Configuracao.Animacoes[modalidade])
  local fim = 0
  assert(not sequencia.Loop)
  assert(sequencia.Priority == (if modalidade=="Frente" then Enum.AnimationPriority.Action2 else Enum.AnimationPriority.Action))
  for _, quadro in sequencia:GetKeyframes() do
   fim=math.max(fim,quadro.Time)
   local raiz=quadro:FindFirstChild("HumanoidRootPart") :: Pose
   assert(raiz and raiz.Weight==0,"A animacao nao pode deslocar a raiz fisica")
   for _, marcador in quadro:GetMarkers() do assert(marcador.Name~="hit","Avanco nao causa dano") end
  end
  assert(math.abs(fim-(if modalidade=="Frente" then Configuracao.DuracaoAnimacaoFrontal else Configuracao.DuracaoAnimacaoCurta))<.00001)
 end
 local sequencia=fontes.Dash_Golpe
 assert(catalogo.Dash_Golpe.AnimationId==Configuracao.AnimacaoGolpeFrontal)
 local acertos,continuacoes=0,0
 for _, quadro in sequencia:GetKeyframes() do
  for _, marcador in quadro:GetMarkers() do
   if marcador.Name=="hit" then acertos+=1;assert(math.abs(quadro.Time-Configuracao.MarcadorGolpe)<.00001) end
   if marcador.Name=="continuar" then continuacoes+=1;assert(math.abs(quadro.Time-Configuracao.MarcadorContinuacao)<.00001) end
  end
 end
 assert(acertos==1 and continuacoes==1,"Frontal tem um acerto proprio e uma abertura de combo")
 assert(Configuracao.MarcadorGolpe<Configuracao.MarcadorContinuacao and Configuracao.MarcadorContinuacao<10/24)
end

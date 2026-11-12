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
return function()
 local modulo=Instance.new("ModuleScript")
 modulo.Name="TesteEntradaAtaquesServidor"
 local fonte=game.ServerStorage.ValidacaoSalasChefe.Client.Animators.AnimadorAtaques.Source
 fonte=fonte:gsub('local Preparador = [^\n]+','local Preparador = ambiente.Preparador')
 fonte=fonte:gsub('local MiraAtaque = [^\n]+','local MiraAtaque = ambiente.Mira')
 fonte=fonte:gsub('local Mundo = [^\n]+','local Mundo = ambiente.Mundo')
 fonte=fonte:gsub('os.clock%(%)','ambiente.Tempo')
 modulo.Source="return function(ambiente)\n"..fonte.."\nend"
 modulo.Parent=game.ServerStorage
 local animador: any=nil
 local sucesso,erro=pcall(function()
  local pronto=false
  local ambiente: any={Tempo=10,Preparador={EstaPronto=function()return pronto end}}
  ambiente.Mira={Iniciar=function()end,Parar=function()end}
  ambiente.Mundo={GetServerTimeNow=function()return ambiente.Tempo end}
  animador=require(modulo)(ambiente)
  local humanoide: any={Health=100}
  local personagem: any={Parent=true,FindFirstChildOfClass=function()return humanoide end}
  assert(not animador.Reproduzir(personagem,nil,1))
  pronto=true
  assert(animador.Reproduzir(personagem,nil,1),"Cliente registra a intencao sem carregar ou tocar trilhas")
  assert(animador.EstaOcupado())
  ambiente.Tempo=10.1
  animador.Confirmar(1,"Normal",10,nil,1)
  assert(math.abs(animador.ObterTempoRestante()-0.35)<0.00001,"Prazo usa o mesmo inicio do servidor")
  ambiente.Tempo=10.46
  assert(not animador.EstaOcupado())
  assert(animador.Reproduzir(personagem,nil,2))
  animador.Rejeitar(1)
  assert(animador.EstaOcupado(),"Resposta antiga nao cancela a intencao atual")
  animador.Rejeitar(2)
  assert(not animador.EstaOcupado())
  ambiente.Tempo=20
  assert(animador.Reproduzir(personagem,nil,3))
  animador.Confirmar(4,"Normal",20,nil,3,personagem,7)
  ambiente.Tempo=20.5
  animador.Recuperar(7,personagem,21,3)
  assert(math.abs(animador.ObterTempoRestante()-.5)<.00001)
  animador.Recuperar(6,personagem,30,3)
  animador.Recuperar(7,{},30,3)
  animador.Recuperar(7,personagem,30,2)
  assert(math.abs(animador.ObterTempoRestante()-.5)<.00001, "Pacotes antigos nao mudam a recuperacao")
  animador.Interromper(personagem,8)
  animador.Recuperar(7,personagem,30,3)
  assert(not animador.EstaOcupado(), "Pacote posterior a interrupcao nao prende o cliente")
 end)
 if animador then animador.AoAcertar:Destroy() end
 modulo:Destroy()
 assert(sucesso,erro)
end

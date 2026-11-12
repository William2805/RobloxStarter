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
local Apoio = require(script.Parent.ApoioTesouros)
return function()
 Apoio.Executar(function(contexto)
  local cargas=contexto.Cargas
  local jogador=contexto.Jogador
  cargas:Inicializar(contexto.Dados,contexto.Inventario,{},contexto.Notificacao,contexto.Interacao,contexto.Relogio)
  local bau=cargas:CriarBau("CommonRelic",1,Vector3.zero,nil)
  local identificador=bau:GetAttribute("CargoInstanceId")
  assert(cargas:ReposicionarCarga(identificador,Vector3.new(5,0,0)))
  assert(bau:GetAttribute("CargoInstanceId")==identificador and math.abs(bau:GetPivot().Position.X-5)<.01)
  assert(cargas:TentarColetar(jogador,identificador))
  local antes=cargas:ObterCargaTransportada(jogador)
  assert(antes and cargas:ReposicionarCarga(identificador,Vector3.new(50,0,0),jogador))
  assert(cargas:ObterCargaTransportada(jogador).InstanceId==identificador,"Saida voluntaria mantem carga")
  assert(cargas:ReposicionarCarga(identificador,Vector3.zero))
  assert(not cargas:ObterCargaTransportada(jogador),"Expulsao solta baú carregado")
  local quantidade=0
  for _,objeto in workspace.RUM_DroppedTreasures:GetChildren() do
   if objeto:GetAttribute("CargoInstanceId")==identificador then quantidade+=1 end
  end
  assert(quantidade==1,"Reposicionamento nao duplica baú")
  contexto.Avancar(1)
  local entregar=contexto.Inventario.EntregarCargaVulneravel
  contexto.Inventario.EntregarCargaVulneravel=function(...)
   assert(not cargas:ReposicionarCarga(identificador,Vector3.new(50,0,0)),"Coleta reservada bloqueia transporte")
   return entregar(...)
  end
  assert(cargas:TentarColetar(jogador,identificador))
  local depois=cargas:ObterCargaTransportada(jogador)
  assert(depois and depois.InstanceId==antes.InstanceId and depois.RewardId==antes.RewardId
   and depois.IncomePerSecond==antes.IncomePerSecond,"Identidade e renda preservadas")
  assert(#contexto.Perfil.SecuredCargo==0,"Retornar nao extrai recompensa automaticamente")
  assert(cargas:ReposicionarCarga("ausente",Vector3.zero),"Carga removida nao e recriada")
 end)
end

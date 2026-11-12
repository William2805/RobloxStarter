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
local Configuracao=require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)
local Cache=require(game:GetService("ReplicatedStorage").Shared.Utils.CacheAnimacoes)
local AnimadorEstadosCombate={}
local geracoes: {[Model]: {[string]: number}}=setmetatable({},{__mode="k"}) :: any
local registros: {[Model]: {[string]:AnimationTrack}}=setmetatable({},{__mode="k"}) :: any
function AnimadorEstadosCombate.Preparar(personagem: Model)
 local humanoide=personagem:FindFirstChildOfClass("Humanoid")
 local animador=humanoide and humanoide:FindFirstChildOfClass("Animator")
 if not animador then return end
 for nome,definicao in Configuracao.EstadosCombate do
  local sucesso,erro=pcall(function() Cache.Obter(animador,definicao.Id,nome) end)
  if not sucesso then warn("[RUM] Estado nao preparado: "..nome..": "..tostring(erro)) end
 end
end
function AnimadorEstadosCombate.Parar(personagem: Model,nome: string?)
 local trilhas=registros[personagem]
 if not trilhas then return end
 for identificador,trilha in trilhas do
  if not nome or identificador==nome then trilha:Stop(0.05);trilhas[identificador]=nil end
 end
end
function AnimadorEstadosCombate.Reproduzir(personagem: Model,nome: string,duracao: number?)
 local definicao=Configuracao.EstadosCombate[nome]
 local humanoide=personagem:FindFirstChildOfClass("Humanoid")
 local animador=if humanoide then humanoide:FindFirstChildOfClass("Animator") else nil
 if not definicao or not animador then return end
 AnimadorEstadosCombate.Parar(personagem,nome)
 geracoes[personagem]=geracoes[personagem] or {}
 geracoes[personagem][nome]=(geracoes[personagem][nome] or 0)+1
 local geracao=geracoes[personagem][nome]
 local sucesso,trilha=pcall(function()return Cache.Obter(animador,definicao.Id,nome)end)
 if not sucesso then warn("[RUM] Estado nao carregado: "..nome);return end
 trilha.Priority=if nome=="ReacaoBloqueio" then Enum.AnimationPriority.Action4 else Enum.AnimationPriority.Action3
 trilha.Looped=nome=="Bloqueio"
 registros[personagem]=registros[personagem] or {};registros[personagem][nome]=trilha
 trilha:Play(0.05)
 if duracao then task.delay(duracao,function()
  if registros[personagem] and registros[personagem][nome]==trilha and geracoes[personagem][nome]==geracao then AnimadorEstadosCombate.Parar(personagem,nome) end
 end) end
end
return AnimadorEstadosCombate

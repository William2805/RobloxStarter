--!strict
local Configuracao=require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Config.AnimacoesJogador)
local AnimadorEstadosCombate={}
local registros: {[Model]: {[string]:AnimationTrack}}=setmetatable({},{__mode="k"}) :: any
function AnimadorEstadosCombate.Parar(personagem: Model,nome: string?)
 local trilhas=registros[personagem]
 if not trilhas then return end
 for identificador,trilha in trilhas do
  if not nome or identificador==nome then trilha:Stop(0.05);trilha:Destroy();trilhas[identificador]=nil end
 end
end
function AnimadorEstadosCombate.Reproduzir(personagem: Model,nome: string,duracao: number?)
 local definicao=Configuracao.EstadosCombate[nome]
 local humanoide=personagem:FindFirstChildOfClass("Humanoid")
 local animador=if humanoide then humanoide:FindFirstChildOfClass("Animator") else nil
 if not definicao or not animador then return end
 AnimadorEstadosCombate.Parar(personagem,nome)
 local animacao=Instance.new("Animation");animacao.AnimationId=definicao.Id;animacao.Name=nome
 local sucesso,trilha=pcall(function()return animador:LoadAnimation(animacao)end);animacao:Destroy()
 if not sucesso then warn("[RUM] Estado nao carregado: "..nome);return end
 trilha.Priority=if nome=="ReacaoBloqueio" then Enum.AnimationPriority.Action4 else Enum.AnimationPriority.Action3
 trilha.Looped=nome=="Bloqueio"
 registros[personagem]=registros[personagem] or {};registros[personagem][nome]=trilha
 trilha:Play(0.05)
 if duracao then task.delay(duracao,function()
  if registros[personagem] and registros[personagem][nome]==trilha then AnimadorEstadosCombate.Parar(personagem,nome) end
 end) end
end
return AnimadorEstadosCombate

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
 local pasta = Instance.new("Folder"); pasta.Parent = game.ServerStorage
 local sucesso, erro = pcall(function()
  local fonte = game.ServerStorage.ValidacaoSalasChefe.Services.ServicoMiraAtaque.Source:gsub('os.clock%(%)', 'ambiente.Tempo')
  local modulo = Instance.new("ModuleScript"); modulo.Source="return function(ambiente)\n"..fonte.."\nend"; modulo.Parent=pasta
  local ambiente = {Tempo=0}
  local servico = require(modulo)(ambiente)
  local personagem = Instance.new("Model"); personagem.Parent=pasta
  local raiz = Instance.new("Part"); raiz.Name="HumanoidRootPart"; raiz.Parent=personagem
  local jogador: any = {Character=personagem}
  local valido = true
  local frente = servico.Iniciar(jogador,personagem,1,-Vector3.zAxis,.5,function() return valido end)
  for _, valor in {Vector3.zero, Vector3.yAxis, Vector3.new(math.huge,0,1), Vector3.new(0/0,0,1)} do
   servico.AjustarDirecao(jogador,valor,1)
  end
  servico.AjustarDirecao(jogador,Vector3.xAxis,0)
  ambiente.Tempo=.02
  assert(frente():Dot(-Vector3.zAxis) > .9999, "Direcoes invalidas e geracoes antigas sao ignoradas")
  servico.AjustarDirecao(jogador,Vector3.xAxis,1)
  ambiente.Tempo=.03
  local primeira = frente()
  assert(primeira.X > 0 and primeira.X < .999, "Direcao muda com suavizacao")
  servico.AjustarDirecao(jogador,-Vector3.xAxis,1)
  ambiente.Tempo=.06
  assert(frente().X > primeira.X, "Pacote rapido nao inverte a mira")
  ambiente.Tempo=.08; servico.AjustarDirecao(jogador,-Vector3.xAxis,1)
  ambiente.Tempo=.15; assert(frente().X < primeira.X)
  local anterior = frente()
  valido=false; servico.AjustarDirecao(jogador,Vector3.zAxis,1)
  ambiente.Tempo=.2; assert(frente() == anterior, "Cancelamento congela registro antigo")
  valido=true
  local nova = servico.Iniciar(jogador,personagem,2,-Vector3.zAxis,.3,function() return valido end)
  servico.Parar(jogador,1)
  servico.AjustarDirecao(jogador,Vector3.xAxis,2)
  ambiente.Tempo=.3; assert(nova().X > 0, "Limpeza antiga nao encerra outro golpe")
  jogador.Character=nil
  local antesTroca=nova(); servico.AjustarDirecao(jogador,Vector3.zAxis,2)
  ambiente.Tempo=.4; assert(nova()==antesTroca)
  jogador.Character=personagem
  local expirada=servico.Iniciar(jogador,personagem,3,-Vector3.zAxis,.1,function() return true end)
  ambiente.Tempo=.51; servico.AjustarDirecao(jogador,Vector3.xAxis,3)
  assert(expirada():Dot(-Vector3.zAxis)>.999)
  servico.PararTodos()
 end)
 pasta:Destroy(); assert(sucesso,erro)
end

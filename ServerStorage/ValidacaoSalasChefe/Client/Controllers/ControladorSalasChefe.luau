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
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Colecao = game:GetService("CollectionService")
local Ciclo = game:GetService("RunService")
local Animacoes = game:GetService("TweenService")
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoSalasChefe)
local Controlador = {}
local iniciado=false
local camadas: {[BasePart]: CFrame} = {}
local conexoes: {RBXScriptConnection} = {}
local painel: ScreenGui?
local contagem: TextLabel?
local cortina: Frame?
local prazo=0
local transicao: string?=nil
local versao=0

local function observar(porta: Instance)
 for _,objeto in porta:GetChildren() do
  if objeto:IsA("BasePart") and objeto:GetAttribute("IndiceNevoa") then camadas[objeto]=objeto.CFrame end
 end
end

local function revelar()
 if cortina then Animacoes:Create(cortina,TweenInfo.new(Configuracao.DuracaoTransicao),{BackgroundTransparency=1}):Play() end
end

function Controlador.Iniciar()
 if iniciado then return end
 iniciado=true
 local jogador=Jogadores.LocalPlayer
 local remoto=Armazenamento:WaitForChild("Remotes"):WaitForChild("EstadoSalaChefe") :: RemoteEvent
 local tela=Instance.new("ScreenGui")
 tela.Name="SalasChefe"
 tela.ResetOnSpawn=false
 tela.IgnoreGuiInset=true
 tela.DisplayOrder=100
 tela.Parent=jogador:WaitForChild("PlayerGui")
 painel=tela
 local texto=Instance.new("TextLabel")
 texto.Name="PrazoSaida"
 texto.AnchorPoint=Vector2.new(.5,0)
 texto.Position=UDim2.fromScale(.5,.12)
 texto.Size=UDim2.fromOffset(540,45)
 texto.BackgroundColor3=Color3.fromRGB(15,17,20)
 texto.BackgroundTransparency=.2
 texto.TextColor3=Color3.fromRGB(245,225,190)
 texto.Font=Enum.Font.GothamBold
 texto.TextSize=20
 texto.TextWrapped=true
 texto.Visible=false
 texto.Parent=tela
 contagem=texto
 local fundo=Instance.new("Frame")
 fundo.Name="TransicaoNevoa"
 fundo.Size=UDim2.fromScale(1,1)
 fundo.BackgroundColor3=Color3.fromRGB(175,180,185)
 fundo.BackgroundTransparency=1
 fundo.BorderSizePixel=0
 fundo.Parent=tela
 cortina=fundo
 for _,porta in Colecao:GetTagged("PortaNevoaChefe") do observar(porta) end
 table.insert(conexoes,Colecao:GetInstanceAddedSignal("PortaNevoaChefe"):Connect(observar))
 table.insert(conexoes,remoto.OnClientEvent:Connect(function(acao: string,identificador: string,valor: any,limite: any)
  if acao=="Preparar" then
   transicao=identificador
   versao+=1
   local atual=versao
   Animacoes:Create(fundo,TweenInfo.new(Configuracao.DuracaoTransicao),{BackgroundTransparency=0}):Play()
   task.spawn(function()
    local sucesso=pcall(function()
     if workspace.StreamingEnabled then jogador:RequestStreamAroundAsync(valor,Configuracao.LimiteCarregamento) end
    end)
    local fim=os.clock()+Configuracao.LimiteCarregamento
    local parametros=RaycastParams.new()
    parametros.RespectCanCollide=true
    parametros.FilterType=Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances=if jogador.Character then {jogador.Character} else {}
    while sucesso and iniciado and atual==versao and transicao==identificador and os.clock()<fim do
     local piso=workspace:Raycast(valor+Vector3.new(0,2,0),Vector3.new(0,-10,0),parametros)
     if piso and piso.Normal.Y>.5 then
      task.wait(Configuracao.DuracaoTransicao)
      if atual==versao and transicao==identificador then remoto:FireServer("Pronto",identificador) end
      return
     end
     task.wait(.05)
    end
    if atual==versao then revelar() end
   end)
  elseif acao=="Concluir" or acao=="Cancelar" then
   if transicao==identificador then transicao=nil;versao+=1;revelar() end
  elseif acao=="Retornar" then
   Animacoes:Create(fundo,TweenInfo.new(Configuracao.DuracaoTransicao),{BackgroundTransparency=0}):Play()
   task.delay(Configuracao.DuracaoTransicao*2,revelar)
  elseif acao=="Estado" then
   prazo=if valor=="Recompensa" then limite else 0
   texto.Visible=prazo>0
  elseif acao=="Limpar" then prazo=0;texto.Visible=false;transicao=nil;versao+=1;revelar() end
 end))
 table.insert(conexoes,jogador.CharacterRemoving:Connect(function()
  prazo=0;texto.Visible=false;transicao=nil;versao+=1;revelar()
 end))
 table.insert(conexoes,Ciclo.RenderStepped:Connect(function()
  local agora=workspace:GetServerTimeNow()
  for camada,origem in camadas do
   if not camada:IsDescendantOf(workspace) then camadas[camada]=nil;continue end
   local fase=agora*2*math.pi/Configuracao.PeriodoNevoa+(camada:GetAttribute("IndiceNevoa") :: number)*2
   camada.CFrame=origem*CFrame.new(math.sin(fase)*.35,math.cos(fase)*.45,0)*CFrame.Angles(0,0,math.sin(fase)*.025)
  end
  if prazo>0 then texto.Text=string.format("Pegue o baú e saia: %ds",math.max(0,math.ceil(prazo-agora))) end
 end))
end

function Controlador.Parar()
 iniciado=false
 versao+=1
 for _,conexao in conexoes do conexao:Disconnect() end
 table.clear(conexoes)
 for camada,origem in camadas do if camada.Parent then camada.CFrame=origem end end
 table.clear(camadas)
 if painel then painel:Destroy() end
 painel=nil;contagem=nil;cortina=nil;prazo=0;transicao=nil
end

return Controlador

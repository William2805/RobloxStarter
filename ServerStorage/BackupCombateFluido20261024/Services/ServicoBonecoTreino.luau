--!strict
local Mundo = game:GetService("Workspace")
local Armazenamento = game:GetService("ServerStorage")
local Ciclo = game:GetService("RunService")
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)
local Servico = {}
local ativo = false
local geracao = 0
local combate: any = nil
local modeloAtual: Model? = nil
local conexoes: { RBXScriptConnection } = {}
local pastaAtual: Instance? = nil
local opcoesAtuais: any = nil

local function obterPasta(): Instance
 if opcoesAtuais and opcoesAtuais.Pasta then return opcoesAtuais.Pasta end
 local pasta = Mundo:FindFirstChild("RUM_BonecosTreino")
 if not pasta then pasta = Instance.new("Folder"); pasta.Name = "RUM_BonecosTreino"; pasta.Parent = Mundo end
 return pasta
end

local function prepararModelo(): Model
 local origem = if opcoesAtuais and opcoesAtuais.Modelo then opcoesAtuais.Modelo else game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
 assert(origem and origem:IsA("Model"), "StarterCharacter R6 ausente")
 local modelo = origem:Clone()
 modelo.Name = "BonecoTreino"
 for _, objeto in modelo:GetDescendants() do
  -- Remove somente scripts/Tools da copia: impede regeneracao e controles de jogador.
  if objeto:IsA("LuaSourceContainer") or objeto:IsA("Tool") then objeto:Destroy()
  elseif objeto:IsA("BasePart") then objeto.Anchored = false end
 end
 local humanoide = modelo:FindFirstChildOfClass("Humanoid")
 local raiz = modelo:FindFirstChild("HumanoidRootPart")
 assert(humanoide and raiz and raiz:IsA("BasePart") and humanoide.RigType == Enum.HumanoidRigType.R6, "Rig R6 incompleto")
 modelo.PrimaryPart = raiz
 humanoide.DisplayName = "Dummy de Combate"
 humanoide.MaxHealth = 1000; humanoide.Health = 1000
 humanoide.BreakJointsOnDeath = false
 humanoide.AutoRotate = true; humanoide.PlatformStand = false
 humanoide.WalkSpeed = 16
 humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
 humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
 humanoide.HealthDisplayDistance = 80; humanoide.NameDisplayDistance = 80
 if not humanoide:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = humanoide end
 modelo:SetAttribute("BonecoTreino", true)
 modelo:SetAttribute("Ragdoll", false); modelo:SetAttribute("Atordoado", false); modelo:SetAttribute("Bloqueando", false)
 return modelo
end

local function obterQuadro(modelo: Model): CFrame
 if opcoesAtuais and opcoesAtuais.ObterQuadro then return opcoesAtuais.ObterQuadro(modelo) end
 local parametros = RaycastParams.new()
 parametros.FilterType = Enum.RaycastFilterType.Include
 parametros.FilterDescendantsInstances = { Mundo.RUM_MVP.SurfaceGround }
 parametros.RespectCanCollide = true
 local piso = Mundo:Raycast(Vector3.new(-55, 300, -65), Vector3.new(0, -1500, 0), parametros)
 assert(piso, "Piso do dummy nao encontrado")
 local raiz = modelo.PrimaryPart :: BasePart
 local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
 local perna = modelo:FindFirstChild("Left Leg") :: BasePart
 local posicao = piso.Position + Vector3.new(0, raiz.Size.Y / 2 + perna.Size.Y + humanoide.HipHeight, 0)
 return CFrame.lookAt(posicao, posicao + Vector3.new(-27, 0, -25))
end

local function limparModelo()
 for _, conexao in conexoes do conexao:Disconnect() end
 table.clear(conexoes)
 local modelo = modeloAtual
 modeloAtual = nil
 if modelo then
  if combate then combate:LiberarBonecoTreino(modelo) end
  modelo:Destroy()
 end
end

local function criarModelo(): Model
 local modelo = prepararModelo()
 modelo:PivotTo(obterQuadro(modelo))
 modelo.Parent = pastaAtual
 modeloAtual = modelo
 return modelo
end

function Servico.Criar(): Model?
 if not ativo then return nil end
 limparModelo()
 local modelo = criarModelo()
 local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
 local raiz = modelo.PrimaryPart :: BasePart
 local geracaoAtual = geracao
 combate:RegistrarBonecoTreino(modelo)
 if raiz:IsDescendantOf(Mundo) and raiz:CanSetNetworkOwnership() then raiz:SetNetworkOwner(nil) end
 local repouso: AnimationTrack? = nil
 local function atualizarRepouso()
  if not Ciclo:IsRunning() or not modelo:IsDescendantOf(Mundo) or modeloAtual ~= modelo or humanoide.Health <= 0 then return end
  if modelo:GetAttribute("Ragdoll") or modelo:GetAttribute("Atordoado") or modelo:GetAttribute("Bloqueando") then
   if repouso then repouso:Stop(.05) end
   return
  end
  if not repouso then
   local animacao = Instance.new("Animation"); animacao.AnimationId = Configuracao.Movimento.idle.Id
   repouso = (humanoide:FindFirstChildOfClass("Animator") :: Animator):LoadAnimation(animacao)
   animacao:Destroy()
   repouso.Priority = Enum.AnimationPriority.Idle; repouso.Looped = true
  end
  if not repouso.IsPlaying then repouso:Play(.1) end
 end
 for _, atributo in { "Ragdoll", "Atordoado", "Bloqueando" } do
  table.insert(conexoes, modelo:GetAttributeChangedSignal(atributo):Connect(atualizarRepouso))
 end
 local morreu = false
 local function registrarMorte()
  if morreu or not ativo or modeloAtual ~= modelo or geracao ~= geracaoAtual then return end
  morreu = true
  combate:LiberarBonecoTreino(modelo)
  task.delay(3, function()
   if ativo and geracao == geracaoAtual and modeloAtual == modelo then Servico.Criar() end
  end)
 end
 table.insert(conexoes, humanoide.Died:Connect(registrarMorte))
 table.insert(conexoes, humanoide.HealthChanged:Connect(function(vida)
  if vida <= 0 then registrarMorte() end
 end))
 atualizarRepouso()
 return modelo
end

function Servico.Inicializar(servicoCombate: any, opcoes: any?)
 Servico.Parar()
 combate = servicoCombate; opcoesAtuais = opcoes
 pastaAtual = obterPasta()
 -- Substitui apenas a previa persistente deste boneco; nunca objetos de outros sistemas.
 for _, objeto in pastaAtual:GetChildren() do
  if objeto:IsA("Model") and objeto.Name == "BonecoTreino" and objeto:GetAttribute("BonecoTreino") == true then objeto:Destroy() end
 end
 ativo = true
 Servico.Criar()
end

function Servico.ObterModelo(): Model?
 return modeloAtual
end

function Servico.Parar()
 ativo = false; geracao += 1
 limparModelo()
 combate = nil; opcoesAtuais = nil; pastaAtual = nil
end

function Servico.PrepararEmEdicao(): Model
 assert(not Ciclo:IsRunning(), "Somente Edit")
 Servico.Parar()
 pastaAtual = obterPasta()
 for _, objeto in pastaAtual:GetChildren() do
  if objeto:IsA("Model") and objeto.Name == "BonecoTreino" and objeto:GetAttribute("BonecoTreino") then objeto:Destroy() end
 end
 return criarModelo()
end

return Servico

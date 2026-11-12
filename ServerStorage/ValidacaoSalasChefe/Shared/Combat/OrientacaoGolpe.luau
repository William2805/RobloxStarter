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
local Ciclo = game:GetService("RunService")
local Orientacao = {}
type Registro = { Humanoide: Humanoid, RotacaoAnterior: boolean, Conexao: RBXScriptConnection?, Apoio: Attachment, Alinhamento: AlignOrientation }
local registros: { [Model]: Registro } = setmetatable({}, { __mode = "k" }) :: any

function Orientacao.Parar(personagem: Model)
 local registro = registros[personagem]
 if not registro then return end
 registros[personagem] = nil
 personagem:SetAttribute("OrientacaoGolpeAtiva",false)
 personagem:SetAttribute("RotacaoAutomaticaAnteriorGolpe", nil)
 if registro.Conexao then registro.Conexao:Disconnect() end
 registro.Alinhamento:Destroy()
 registro.Apoio:Destroy()
 if registro.Humanoide.Parent and registro.Humanoide.Health > 0 and not personagem:GetAttribute("Ragdoll") then
  registro.Humanoide.AutoRotate = registro.RotacaoAnterior
 end
end

function Orientacao.ObterFrente(direcao: Vector3, alternativa: Vector3): Vector3
 local frente = Vector3.new(direcao.X, 0, direcao.Z)
 if frente.Magnitude < .001 then frente = Vector3.new(alternativa.X, 0, alternativa.Z) end
 return if frente.Magnitude > .001 then frente.Unit else Vector3.new(0, 0, -1)
end

function Orientacao.Iniciar(personagem: Model, direcao: Vector3, duracao: number)
 Orientacao.Parar(personagem)
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 local raiz = personagem:FindFirstChild("HumanoidRootPart")
 if not humanoide or humanoide.Health <= 0 or not raiz or not raiz:IsA("BasePart") or duracao <= 0 then return end
 local frente = Orientacao.ObterFrente(direcao, raiz.CFrame.LookVector)
 local apoio = Instance.new("Attachment")
 apoio.Name = "ApoioOrientacaoGolpe"
 apoio.Parent = raiz
 local alinhamento = Instance.new("AlignOrientation")
 alinhamento.Name = "OrientacaoGolpe"
 alinhamento.Mode = Enum.OrientationAlignmentMode.OneAttachment
 alinhamento.Attachment0 = apoio
 alinhamento.CFrame = CFrame.lookAt(Vector3.zero, frente)
 alinhamento.MaxTorque = 80000
 alinhamento.MaxAngularVelocity = 30
 alinhamento.Responsiveness = 80
 alinhamento.Parent = raiz
 local registro: Registro = { Humanoide = humanoide, RotacaoAnterior = humanoide.AutoRotate, Conexao = nil, Apoio = apoio, Alinhamento = alinhamento }
 registros[personagem] = registro
 personagem:SetAttribute("OrientacaoGolpeAtiva",true)
 personagem:SetAttribute("RotacaoAutomaticaAnteriorGolpe", registro.RotacaoAnterior)
 humanoide.AutoRotate = false
 registro.Conexao = Ciclo.PreSimulation:Connect(function()
  if not personagem.Parent or not raiz.Parent or humanoide.Health <= 0
   or personagem:GetAttribute("Ragdoll") or personagem:GetAttribute("Atordoado") then
   Orientacao.Parar(personagem)
   return
  end
 end)
 task.delay(duracao, function()
  if registros[personagem] == registro then Orientacao.Parar(personagem) end
 end)
end

return Orientacao

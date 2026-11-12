--!strict
local Ciclo = game:GetService("RunService")
local Orientacao = {}
type Registro = { Humanoide: Humanoid, RotacaoAnterior: boolean, Conexao: RBXScriptConnection? }
local registros: { [Model]: Registro } = setmetatable({}, { __mode = "k" }) :: any

function Orientacao.Parar(personagem: Model)
 local registro = registros[personagem]
 if not registro then return end
 registros[personagem] = nil
 if registro.Conexao then registro.Conexao:Disconnect() end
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
 local registro: Registro = { Humanoide = humanoide, RotacaoAnterior = humanoide.AutoRotate, Conexao = nil }
 registros[personagem] = registro
 humanoide.AutoRotate = false
 raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + frente)
 registro.Conexao = Ciclo.PreSimulation:Connect(function()
  if not personagem.Parent or not raiz.Parent or humanoide.Health <= 0
   or personagem:GetAttribute("Ragdoll") or personagem:GetAttribute("Atordoado") then
   Orientacao.Parar(personagem)
   return
  end
  raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + frente)
 end)
 task.delay(duracao, function()
  if registros[personagem] == registro then Orientacao.Parar(personagem) end
 end)
end

return Orientacao

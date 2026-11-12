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
local Impulso = require(script.Parent.Parent.Utils.ImpulsoHorizontal)
local Desaceleracao = {}
local registros: {[Model]: () -> ()} = {}

function Desaceleracao.Parar(personagem: Model)
 local limpar = registros[personagem]
 if limpar then limpar() end
end

function Desaceleracao.ObterFator(tempo: number, duracao: number): number
 local progresso = math.clamp(tempo / math.max(duracao, 0.001), 0, 1)
 return (1 - progresso) ^ 2
end

-- Apenas o dono da simulacao inicia a transicao. Nao reposiciona nem muda a direcao.
function Desaceleracao.Iniciar(personagem: Model, duracao: number?)
 if registros[personagem] then return end
 local raiz = personagem:FindFirstChild("HumanoidRootPart")
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 if not raiz or not raiz:IsA("BasePart") or not humanoide then return end
 local velocidade = raiz.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
 if velocidade.Magnitude < 0.1 then return end
 local impulso, apoio = Impulso.Criar(raiz, velocidade, "DesaceleracaoCombate", 80000)
 local parametros = RaycastParams.new()
 parametros.FilterType = Enum.RaycastFilterType.Exclude
 parametros.FilterDescendantsInstances = {personagem}
 parametros.RespectCanCollide = true
 local decorrido = 0
 local conexao: RBXScriptConnection? = nil
 local function limpar()
  registros[personagem] = nil
  if conexao then conexao:Disconnect() end
  impulso:Destroy(); apoio:Destroy()
 end
 registros[personagem] = limpar
 conexao = Ciclo.PreSimulation:Connect(function(intervalo)
  decorrido += intervalo
  if not personagem.Parent or not raiz.Parent or humanoide.Health <= 0 or humanoide.PlatformStand
   or personagem:GetAttribute("Ragdoll")
   or decorrido >= (duracao or 0.24) or raiz:FindFirstChild("ImpulsoDash") then limpar(); return end
  local desejada = velocidade * Desaceleracao.ObterFator(decorrido, duracao or 0.24)
  local contato = workspace:Blockcast(raiz.CFrame, Vector3.new(2, 2, 2), desejada * intervalo + velocidade.Unit * 0.15, parametros)
  if contato and contato.Normal.Y < 0.5 then limpar(); return end
  impulso.PlaneVelocity = Vector2.new(desejada.X, desejada.Z)
 end)
end

return Desaceleracao

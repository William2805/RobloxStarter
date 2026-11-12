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
local Servico = require(script.Parent.Parent.Services.ServicoRagdoll)
return function()
 local personagem = Instance.new("Model")
 local humanoide = Instance.new("Humanoid")
 humanoide.Parent = personagem
 local torso = Instance.new("Part")
 torso.Name = "Torso"; torso.Parent = personagem
 local cabeca = Instance.new("Part")
 cabeca.Name = "Head"; cabeca.CanCollide = false; cabeca.Parent = personagem
 local pescoco = Instance.new("Motor6D")
 pescoco.Name = "Neck"; pescoco.Part0 = torso; pescoco.Part1 = cabeca; pescoco.Parent = torso
 local ferramenta = Instance.new("Tool"); ferramenta.Parent = personagem
 local cabo = Instance.new("Part"); cabo.Name = "Handle"; cabo.Parent = ferramenta
 local apoio = Instance.new("Motor6D"); apoio.Name = "RightGrip"; apoio.Part0 = torso; apoio.Part1 = cabo; apoio.Parent = torso
 local chamadas = 0
 local sucesso, erro = pcall(function()
  assert(Servico.Ativar(personagem, 0.1, function() chamadas += 1 end))
  assert(not pescoco.Enabled and apoio.Enabled and humanoide.PlatformStand)
  assert(personagem:GetAttribute("Ragdoll") and cabeca.CanCollide)
  task.wait(0.04)
  Servico.Ativar(personagem, 0.2, function() chamadas += 1 end)
  task.wait(0.1)
  assert(personagem:GetAttribute("Ragdoll") and chamadas == 0, "Callback antigo nao recupera renovacao")
  task.wait(0.15)
  assert(not personagem:GetAttribute("Ragdoll") and chamadas == 1)
  assert(pescoco.Enabled and apoio.Enabled and not cabeca.CanCollide)
  assert(not humanoide.PlatformStand and humanoide.RequiresNeck)
  assert(not personagem:FindFirstChild("ArticulacoesRagdoll"))
  Servico.Ativar(personagem, 0.05)
  humanoide.Health = 0
  task.wait(0.1)
  assert(humanoide.Health == 0, "Recuperacao nunca revive")
 end)
 Servico.Restaurar(personagem); personagem:Destroy()
 assert(sucesso, erro)
end

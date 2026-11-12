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
local Orientacao = require(game:GetService("ReplicatedStorage").Shared.Combat.OrientacaoGolpe)
return function()
 local modelo = Instance.new("Model")
 local humanoide = Instance.new("Humanoid"); humanoide.Parent = modelo
 local raiz = Instance.new("Part"); raiz.Name = "HumanoidRootPart"; raiz.Parent = modelo
 modelo.Parent = game.ServerStorage
 local sucesso, erro = pcall(function()
  assert(Orientacao.ObterFrente(Vector3.yAxis, Vector3.xAxis) == Vector3.xAxis)
  Orientacao.Iniciar(modelo, Vector3.xAxis, .05)
  local alinhamento = raiz:FindFirstChild("OrientacaoGolpe") :: AlignOrientation
  assert(alinhamento and alinhamento.CFrame.LookVector:Dot(Vector3.xAxis) > .999 and not humanoide.AutoRotate)
  assert(raiz.Position == Vector3.zero, "Orientacao nao altera posicao")
  Orientacao.Iniciar(modelo, Vector3.zAxis, .15)
  task.wait(.08)
  assert(not humanoide.AutoRotate, "Timer antigo nao termina outra orientacao")
  task.wait(.1)
  assert(humanoide.AutoRotate)
  Orientacao.Iniciar(modelo, Vector3.xAxis, 1)
  Orientacao.Parar(modelo)
  assert(humanoide.AutoRotate)
 end)
 Orientacao.Parar(modelo); modelo:Destroy()
 assert(sucesso, erro)
end

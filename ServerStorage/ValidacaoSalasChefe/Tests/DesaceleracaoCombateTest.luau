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
 local desaceleracao = require(game.ReplicatedStorage.Shared.Combat.DesaceleracaoCombate)
 assert(desaceleracao.ObterFator(0, .24) == 1)
 local anterior = 1
 for indice = 1, 30 do
  local fator = desaceleracao.ObterFator(indice / 100, .24)
  assert(fator >= 0 and fator <= anterior, "Recuperacao nunca acrescenta velocidade")
  anterior = fator
 end
 assert(anterior == 0)
 local personagem = Instance.new("Model")
 local raiz = Instance.new("Part"); raiz.Name = "HumanoidRootPart"; raiz.Parent = personagem
 local humanoide = Instance.new("Humanoid"); humanoide.Parent = personagem
 personagem.Parent = game.ServerStorage
 local sucesso, erro = pcall(function()
  raiz.AssemblyLinearVelocity = Vector3.new(30, -12, 0)
  desaceleracao.Iniciar(personagem)
  local impulso = raiz:FindFirstChild("DesaceleracaoCombate") :: LinearVelocity
  assert(impulso and impulso.PlaneVelocity == Vector2.new(30, 0))
  desaceleracao.Iniciar(personagem)
  assert(raiz:FindFirstChild("DesaceleracaoCombate") == impulso, "Transicao nao reinicia ao receber confirmacao")
  assert(raiz.AssemblyLinearVelocity == Vector3.new(30, -12, 0), "Inicio preserva inercia e queda")
  desaceleracao.Parar(personagem)
  assert(not raiz:FindFirstChild("DesaceleracaoCombate") and not raiz:FindFirstChild("ApoioDesaceleracaoCombate"))
 end)
 desaceleracao.Parar(personagem); personagem:Destroy()
 assert(sucesso, erro)
end

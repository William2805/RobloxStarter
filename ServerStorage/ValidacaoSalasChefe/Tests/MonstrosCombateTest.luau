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
local Definicoes = require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)
return function()
 local privados = game.ServerStorage.Content.Props.Creatures
 local catalogo = game.ReplicatedStorage.Shared.Animations.Monsters
 local fontes = game.ServerStorage.AnimacoesFonte.MonstrosCombate20261021
 for nome, quantidade in { StoneBrute = 15, CaveGuardian = 17, CaveCrawler = 22 } do
  local modelo = privados[nome]
  local raiz = modelo:FindFirstChild("HumanoidRootPart")
  local humanoide = modelo:FindFirstChildOfClass("Humanoid")
  assert(raiz and humanoide and modelo.PrimaryPart == raiz)
  local ossos = {}
  local total = 0
  for _, objeto in modelo:GetDescendants() do
   if objeto:IsA("Bone") then ossos[objeto.Name] = true; total += 1 end
  end
  assert(total == quantidade, nome .. ": esqueleto importado divergente")
  for _, reacao in { "ReacaoLeve", "ReacaoForte" } do
   assert(catalogo[nome][reacao].AnimationId:match("^rbxassetid://%d+$"))
   local sequencia = fontes[nome .. "_" .. reacao]
   for _, quadro in sequencia:GetKeyframes() do
    for _, pose in quadro:GetDescendants() do
     if pose:IsA("Pose") and pose.Weight > 0 then assert(ossos[pose.Name], nome .. ": pose sem osso") end
    end
   end
  end
 end
 for nome, esperado in { StoneBrute = 33 / 30, CaveGuardian = 26 / 30 } do
  local definicao = assert(Definicoes.ObterPorId(nome))
  assert(definicao.Animations.AttackHitTime == esperado)
  local sequencia = fontes[nome .. "_Attack1"]
  local total = 0
  for _, quadro in sequencia:GetKeyframes() do
   for _, objeto in quadro:GetChildren() do
    if objeto:IsA("KeyframeMarker") and objeto.Name == "Hit" then
     assert(math.abs(quadro.Time - esperado) < .00001); total += 1
    end
   end
  end
  assert(total == 1 and catalogo[nome].Attack.AnimationId == catalogo[nome].Attack1.AnimationId)
 end
 assert(catalogo.CaveGuardian.Idle.AnimationId == catalogo.CaveGuardian.CombatIdle.AnimationId)
 assert(Definicoes.ObterPorId("StoneBrute").MaxHealth == 80 and Definicoes.ObterPorId("StoneBrute").Damage == 10)
 assert(Definicoes.ObterPorId("CaveGuardian").MaxHealth == 140 and Definicoes.ObterPorId("CaveGuardian").Damage == 15)
 assert(game.ServerStorage.BackupCombate20261021.Modelos:FindFirstChild("StoneBrute"))
 assert(game.ServerStorage.BackupCombate20261021.Modelos:FindFirstChild("CaveGuardian"))
end

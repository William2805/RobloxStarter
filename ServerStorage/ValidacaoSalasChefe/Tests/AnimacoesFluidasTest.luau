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
 local fontes=game.ServerStorage.AnimacoesFonte.CombateFluidoR6
 local avanco=fontes.Dash_Avanco:GetKeyframes()
 local golpe=fontes.Dash_Golpe:GetKeyframes()
 table.sort(avanco,function(a,b) return a.Time<b.Time end)
 table.sort(golpe,function(a,b) return a.Time<b.Time end)
 for _,pose in avanco[#avanco]:GetDescendants() do
  if pose:IsA("Pose") then
   local proxima=golpe[1]:FindFirstChild(pose.Name,true) :: Pose
   assert(proxima,"Frontal deve manter os mesmos canais entre fases")
   local diferenca=pose.CFrame:ToObjectSpace(proxima.CFrame)
   local _,angulo=diferenca:ToAxisAngle()
   assert(diferenca.Position.Magnitude<.001 and math.abs(angulo)<.001,"Frontal nao deve saltar de pose no contato")
  end
 end
 for _,nome in {"walk","walk_espada","corrida_livre","corrida_espada"} do
  local sequencia=fontes[nome]
  assert(sequencia.Loop and sequencia.Priority==Enum.AnimationPriority.Movement)
 end
 local costas=fontes.Dash_Tras:GetKeyframes()
 local raizRig=game.StarterPlayer.StarterCharacter.HumanoidRootPart.RootJoint
 for _,quadro in costas do
  local torso=quadro:FindFirstChild("Torso",true) :: Pose
  local mundo=raizRig.C0*torso.CFrame*raizRig.C1:Inverse()
  assert(mundo.UpVector:Dot(Vector3.yAxis)>.9,"Backdash nao deve rolar")
  assert(mundo.LookVector:Dot(Vector3.new(0,0,-1))>.9,"Backdash deve continuar olhando para frente")
 end
end

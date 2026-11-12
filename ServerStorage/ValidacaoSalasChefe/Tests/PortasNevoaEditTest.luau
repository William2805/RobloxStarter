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
local Porta = require(script.Parent.Parent.Services.PortaNevoaChefe)
return function()
 local pasta=Instance.new("Folder");pasta.Parent=game.ServerStorage
 local sucesso,erro=pcall(function()
  local modelo=game.ServerStorage.Content.Props.Cave.NevoaChefe
  assert(modelo:IsA("MeshPart") and modelo.MeshId=="rbxassetid://6566064408")
  assert(#modelo:GetChildren()==0,"Template externo nao deve conter scripts")
  local quadro=CFrame.new(40,-70,-300)*CFrame.Angles(0,math.pi/2,0)
  local portal,prompt,barreira=Porta.Criar(pasta,quadro,modelo)
  assert(barreira.Anchored and barreira.CanCollide and prompt.HoldDuration==2 and prompt.MaxActivationDistance==10)
  assert((barreira.Position-(quadro*Vector3.new(0,7,0))).Magnitude<.01)
  local camadas=0
  for _,objeto in portal:GetChildren() do
   if objeto:IsA("MeshPart") then
    camadas+=1
    assert(not objeto.CanCollide and not objeto.CanTouch and not objeto.CanQuery and objeto.Anchored)
    assert(objeto.MeshId==modelo.MeshId and objeto:GetAttribute("IndiceNevoa"))
   end
  end
  assert(camadas==3 and game:GetService("CollectionService"):HasTag(portal,"PortaNevoaChefe"))
 end)
 pasta:Destroy();assert(sucesso,erro)
end

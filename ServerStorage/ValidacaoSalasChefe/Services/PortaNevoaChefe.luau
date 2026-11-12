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
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoSalasChefe)
local Colecao = game:GetService("CollectionService")
local Porta = {}

function Porta.Criar(pai: Instance, quadro: CFrame, modeloNevoa: MeshPart): (Model, ProximityPrompt, BasePart)
 local modelo=Instance.new("Model")
 modelo.Name="PortaNevoaChefe"
 local barreira=Instance.new("Part")
 barreira.Name="Barreira"
 barreira.Size=Configuracao.TamanhoPorta
 barreira.CFrame=quadro*CFrame.new(0,7,0)
 barreira.Anchored=true
 barreira.Color=Color3.fromRGB(185,188,192)
 barreira.Transparency=.45
 barreira.CanQuery=false
 barreira.CanTouch=false
 barreira.CastShadow=false
 barreira.Parent=modelo
 local apoio=Instance.new("Attachment")
 apoio.Name="InteracaoNevoa"
 apoio.Position=Vector3.new(0,-3,2)
 apoio.Parent=barreira
 local prompt=Instance.new("ProximityPrompt")
 prompt.Name="InteragirNevoa"
 prompt.ActionText="Entrar"
 prompt.ObjectText="Sala do chefe"
 prompt.HoldDuration=Configuracao.DuracaoInteracao
 prompt.MaxActivationDistance=Configuracao.AlcanceInteracao
 prompt.RequiresLineOfSight=false
 prompt.Parent=apoio
 for indice=1,3 do
  local camada=modeloNevoa:Clone()
  camada.Name="CamadaNevoa"..indice
  camada.Size=Vector3.new(14,14,1.2)
  camada.CFrame=barreira.CFrame*CFrame.new(0,0,(indice-2)*.65)
  camada.Anchored=true
  camada.CanCollide=false
  camada.CanTouch=false
  camada.CanQuery=false
  camada.CastShadow=false
  camada.Transparency=.65
  camada.Color=Color3.fromRGB(210,214,218)
  camada:SetAttribute("IndiceNevoa",indice)
  camada.Parent=modelo
 end
 modelo.PrimaryPart=barreira
 modelo.Parent=pai
 Colecao:AddTag(modelo,"PortaNevoaChefe")
 return modelo,prompt,barreira
end

return Porta

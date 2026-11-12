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
local jogadores=game:GetService("Players")
local etiquetas=game:GetService("CollectionService")
local execucao=game:GetService("RunService")
local ControladorVentoExterior={}
local iniciado=false

function ControladorVentoExterior.Iniciar()
	if iniciado then return end
	iniciado=true
	local emissores: {[ParticleEmitter]: boolean}={}
	local function registrar(objeto: Instance)
		if objeto:IsA("ParticleEmitter") then emissores[objeto]=true end
	end
	for _,objeto in etiquetas:GetTagged("VentoExterior") do registrar(objeto) end
	etiquetas:GetInstanceAddedSignal("VentoExterior"):Connect(registrar)
	etiquetas:GetInstanceRemovedSignal("VentoExterior"):Connect(function(objeto)
		emissores[objeto :: ParticleEmitter]=nil
	end)
	local acumulado=0
	execucao.Heartbeat:Connect(function(intervalo)
		acumulado+=intervalo
		if acumulado<.15 then return end
		acumulado=0
		local personagem=jogadores.LocalPlayer.Character
		local raiz=personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		local mundo=workspace:FindFirstChild("RUM_MVP")
		local exterior=mundo and mundo:FindFirstChild("ExteriorPaisagismo")
		local vento=exterior and exterior:FindFirstChild("VentoSuperficie")
		local origem=vento and vento:GetAttribute("OrigemSuperficie")
		local camera=workspace.CurrentCamera
		local posicao=if raiz then raiz.Position elseif camera then camera.CFrame.Position else nil
		local naSuperficie=false
		if typeof(origem)=="CFrame" and posicao then
			local ponto=origem:PointToObjectSpace(posicao)
			naSuperficie=ponto.Y>-.5 and ponto.Z> -125 and ponto.Z<214 and math.abs(ponto.X)<200
		end
		for emissor in emissores do
			if emissor.Enabled~=naSuperficie then
				emissor.Enabled=naSuperficie
				if not naSuperficie then emissor:Clear() end
			end
		end
	end)
end

return ControladorVentoExterior


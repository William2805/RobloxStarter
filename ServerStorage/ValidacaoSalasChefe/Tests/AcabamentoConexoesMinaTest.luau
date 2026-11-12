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
-- Regressao das frestas triangulares e do piso coplanar mostrado na revisao visual.
return function()
	local caverna = workspace.RUM_MVP.CaveSector
	local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
	local parametros = RaycastParams.new()
	parametros.FilterType = Enum.RaycastFilterType.Include
	parametros.FilterDescendantsInstances = { caverna }
	parametros.RespectCanCollide = true
	for _, inicio in { Vector3.new(0,-12,-304), Vector3.new(66,-24,-366), Vector3.new(66,-12,-330) } do
		for z = -2, 2, .5 do
			for _, altura in { .5, 2, 4, 8, 14 } do
				for _, lado in { -1, 1 } do
					local ponto = origem * (inicio + Vector3.new(0, altura, z))
					local parede = workspace:Raycast(ponto, origem.RightVector * lado * 16, parametros)
					assert(parede, `Fresta na transicao da escada: {inicio}, {z}, {altura}, {lado}`)
				end
			end
		end
	end
	for _, sala in caverna.RedeExploracao:GetChildren() do
		if sala:IsA("Model") and sala:FindFirstChild("PisoCircular") then
			local piso = sala.PisoCircular :: BasePart
			for _, boca in sala:GetChildren() do
				if boca:IsA("BasePart") and boca.Name == "PisoDaBoca" then
					local topoPiso = piso.Position.Y + piso.Size.X / 2
					local topoBoca = boca.Position.Y + boca.Size.Y / 2
					assert(topoBoca - topoPiso >= .02, "Piso da boca coplanar com a camara")
					assert(topoBoca - topoPiso < .11, "Desnivel excessivo na boca")
				end
			end
		end
	end
	local paredes = {}
	for _, peca in caverna.MinaAbandonada:GetDescendants() do
		if peca:IsA("BasePart") and peca.Name == "ParedeCorredor" then
			local chave = tostring(peca.CFrame) .. tostring(peca.Size)
			assert(not paredes[chave], "Parede identica duplicada")
			paredes[chave] = true
		end
	end
	if game:GetService("RunService"):IsRunning() then
		assert(not workspace:FindFirstChild("PreviaSalasMina"), "Previa coexistindo com salas reais")
	else
		local previa = workspace:FindFirstChild("PreviaSalasMina")
		assert(previa and #previa:GetChildren() == 5, "Arenas sem previa no editor")
	end
end


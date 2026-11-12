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
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Controller = {}
local started = false

-- Inicia uma única vez o acompanhamento local das runas reativas e sua atualização visual por proximidade.
-- Luz, partículas e cor são interpoladas no cliente, sem comunicar posição ou efeitos ao servidor.
function Controller.Iniciar()
	if started then
		return
	end
	started = true
	local entries: { [BasePart]: any } = {}
	-- Registra uma runa e suas peças decorativas, preservando a cor original usada na interpolação de brilho.
	local function adicionar(instance: Instance)
		if not instance:IsA("BasePart") or entries[instance] then
			return
		end
		local strokes = { instance }
		for _, child in instance:GetDescendants() do
			if child:IsA("BasePart") then
				table.insert(strokes, child)
			end
		end
		entries[instance] = {
			amount = 0,
			color = instance.Color,
			strokes = strokes,
			light = instance:FindFirstChildOfClass("PointLight"),
			particles = instance:FindFirstChildOfClass("ParticleEmitter"),
		}
	end
	for _, instance in CollectionService:GetTagged("ReactiveCaveRune") do
		adicionar(instance)
	end
	CollectionService:GetInstanceAddedSignal("ReactiveCaveRune"):Connect(adicionar)
	CollectionService:GetInstanceRemovedSignal("ReactiveCaveRune"):Connect(function(instance)
		entries[instance :: BasePart] = nil
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		local smoothing = 1 - math.exp(-elapsed * 4)
		elapsed = 0
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		for anchor, entry in entries do
			local distance = if root
					and root:IsA("BasePart")
					and anchor:IsDescendantOf(workspace)
				then (root.Position - anchor.Position).Magnitude
				else math.huge
			local radius = tonumber(anchor:GetAttribute("ReactionRadius")) or 26
			local target = math.clamp(1 - distance / math.max(radius, 1), 0, 1)
			entry.amount += (target - entry.amount) * smoothing
			local amount = entry.amount
			local idle = tonumber(anchor:GetAttribute("IdleBrightness")) or 0.35
			local active = tonumber(anchor:GetAttribute("ActiveBrightness")) or 1.8
			if entry.light then
				entry.light.Brightness = idle + (active - idle) * amount
			end
			if entry.particles then
				entry.particles.Rate = if distance < radius then 3 * amount else 0
				entry.particles.LightEmission = 0.4 + 0.5 * amount
			end
			for _, stroke in entry.strokes do
				stroke.Color = entry.color:Lerp(Color3.new(1, 1, 1), amount * 0.32)
			end
		end
	end)
end

return Controller

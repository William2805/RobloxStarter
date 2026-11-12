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

local Players = game:GetService("Players")
local AparenciaPersonagem = {}
local coresPadrao: { [string]: Color3 } = {
	HeadColor = Color3.fromRGB(234, 184, 146),
	LeftArmColor = Color3.fromRGB(234, 184, 146),
	RightArmColor = Color3.fromRGB(234, 184, 146),
	TorsoColor = Color3.fromRGB(83, 112, 143),
	LeftLegColor = Color3.fromRGB(49, 57, 75),
	RightLegColor = Color3.fromRGB(49, 57, 75),
}

function AparenciaPersonagem.CriarDescricaoPadrao(): HumanoidDescription
	local descricao = Instance.new("HumanoidDescription")
	for propriedade, cor in coresPadrao do
		(descricao :: any)[propriedade] = cor
	end
	return descricao
end

function AparenciaPersonagem.CorrigirCoresBase(modelo: Model): boolean
	local nomes = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
	for _, nome in nomes do
		local parte = modelo:FindFirstChild(nome)
		if not parte or not parte:IsA("BasePart") or parte.Color ~= Color3.new(0, 0, 0) then
			return false
		end
	end
	local cores = modelo:FindFirstChildOfClass("BodyColors")
	if not cores then
		cores = Instance.new("BodyColors")
		cores.Parent = modelo
	end
	for propriedade, cor in coresPadrao do
		(cores :: any)[propriedade .. "3"] = cor
	end
	for _, nome in nomes do
		local parte = modelo:FindFirstChild(nome) :: BasePart
		local propriedade = string.gsub(nome, " ", "") .. "Color"
		parte.Color = coresPadrao[propriedade]
	end
	return true
end

-- A aparência pertence ao jogador; somente as peças do corpo são mantidas
-- no formato clássico para preservar o rig R6 e a proporção das animações.
function AparenciaPersonagem.Aplicar(jogador: Player, personagem: Model): boolean
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoide or humanoide.RigType ~= Enum.HumanoidRigType.R6 then
		return false
	end
	AparenciaPersonagem.CorrigirCoresBase(personagem)
	local sucesso, descricao = pcall(function()
		return Players:GetHumanoidDescriptionFromUserIdAsync(jogador.UserId)
	end)
	if not sucesso then
		warn("[RUM] Não foi possível carregar a aparência de " .. jogador.Name)
		return false
	end
	if jogador.Character ~= personagem or not personagem.Parent or humanoide.Health <= 0 then
		descricao:Destroy()
		return false
	end
	descricao.Head = 0
	descricao.Torso = 0
	descricao.LeftArm = 0
	descricao.RightArm = 0
	descricao.LeftLeg = 0
	descricao.RightLeg = 0
	local aplicada = pcall(function()
		humanoide:ApplyDescriptionAsync(descricao)
	end)
	descricao:Destroy()
	if aplicada then
		personagem:SetAttribute("AparenciaCarregada", true)
	end
	return aplicada
end

return AparenciaPersonagem

--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SwordAttackAnimator = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local DodgeAnimator = require(script.Parent.Parent.Animators.DodgeAnimator)
local AnimadorMovimento = require(script.Parent.Parent.Animators.AnimadorMovimento)
local WeaponDefinitions = require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestAttack = remotes:WaitForChild("RequestAttack") :: RemoteEvent

type NotificationHandler = (payload: { [string]: any }) -> ()
type ToolConnections = {
	Activated: RBXScriptConnection,
	Destroying: RBXScriptConnection,
	Desequipada: RBXScriptConnection,
}

local WeaponController = {}

local started = false
local connections: { RBXScriptConnection } = {}
local connectedTools: { [Tool]: ToolConnections } = {}

-- Usa o LookVector da câmera atual como direção pretendida do ataque, com uma direção frontal segura como fallback.
local function obterDirecaoMira(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
end

-- Resolve a definição da Tool pelo WeaponId e recorre ao nível gravado para manter compatibilidade com ferramentas antigas.
local function obterDefinicao(tool: Tool): any
	local weaponId = tool:GetAttribute("WeaponId")
	local definition = if type(weaponId) == "string"
		then WeaponDefinitions.ObterPorId(weaponId)
		else nil
	if not definition then
		definition =
			WeaponDefinitions.ObterPorNivel(tonumber(tool:GetAttribute("WeaponLevel")) or 1)
	end
	return definition
end

-- Desconecta os sinais de ativação e destruição associados à Tool e remove seu registro local.
local function desconectarFerramenta(tool: Tool)
	local toolConnections = connectedTools[tool]
	if toolConnections then
		toolConnections.Activated:Disconnect()
		toolConnections.Destroying:Disconnect()
		toolConnections.Desequipada:Disconnect()
		connectedTools[tool] = nil
	end
end

-- Observa uma Tool de arma uma única vez e transforma sua ativação em animação local seguida de pedido de ataque ao servidor.
-- O pedido só é enviado se a arma estiver equipada e nenhuma ação ou esquiva visual estiver bloqueando o jogador.
local function conectarFerramenta(instance: Instance)
	if
		not instance:IsA("Tool")
		or instance:GetAttribute("ItemType") ~= "Weapon"
		or connectedTools[instance]
	then
		return
	end
	local tool = instance
	local activated = tool.Activated:Connect(function()
		local player = Players.LocalPlayer
		if
			tool.Parent == player.Character
			and player:GetAttribute("CombatAction") == "Idle"
			and not DodgeAnimator.EstaOcupado()
		then
			local definition = obterDefinicao(tool)
			if definition and SwordAttackAnimator.Reproduzir(player.Character, definition) then
				requestAttack:FireServer(obterDirecaoMira())
			end
		end
	end)
	local destroying: RBXScriptConnection
	destroying = tool.Destroying:Connect(function()
		desconectarFerramenta(tool)
	end)
	local desequipada = tool.Unequipped:Connect(function()
		SwordAttackAnimator.Parar()
	end)
	connectedTools[tool] = { Activated = activated, Destroying = destroying, Desequipada = desequipada }
end

-- Reinicia a animação de ataque e passa a observar as armas já equipadas ou adicionadas ao novo personagem.
local function observarPersonagem(character: Model)
	SwordAttackAnimator.Parar()
	task.spawn(AnimadorMovimento.Iniciar, character)
	for _, child in character:GetChildren() do
		conectarFerramenta(child)
	end
	table.insert(connections, character.ChildAdded:Connect(conectarFerramenta))
end

-- Conecta Backpack e respawns do jogador para detectar todas as Tools de arma que podem iniciar ataques.
function WeaponController.Iniciar(_notificationHandler: NotificationHandler)
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local backpack = player:WaitForChild("Backpack")
	for _, child in backpack:GetChildren() do
		conectarFerramenta(child)
	end
	table.insert(connections, backpack.ChildAdded:Connect(conectarFerramenta))
	table.insert(connections, player.CharacterAdded:Connect(observarPersonagem))
	if player.Character then
		observarPersonagem(player.Character)
	end
end

-- Desconecta observadores globais e de Tools e restaura qualquer pose de ataque ainda aplicada ao personagem.
function WeaponController.Parar()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local tools: { Tool } = {}
	for tool in connectedTools do
		table.insert(tools, tool)
	end
	for _, tool in tools do
		desconectarFerramenta(tool)
	end
	SwordAttackAnimator.Parar()
	AnimadorMovimento.Parar()
end

return WeaponController

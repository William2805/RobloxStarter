--!strict

local CombatConfig = require(game:GetService("ReplicatedStorage").Shared.Config.CombatConfig)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DodgeAnimator = require(script.Parent.Parent.Animators.DodgeAnimator)
local SwordAttackAnimator = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local requestAbility =
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent

local DodgeController = {}
local ACTION_NAME = "RUM_Dodge"
local DODGE = CombatConfig.Dodge

local started = false
local lastDodgeAt = -math.huge

-- Usa a direção de movimento do Humanoid e, quando parado, a frente do personagem; o resultado sempre é horizontal e normalizado.
local function obterDirecaoEsquiva(humanoid: Humanoid, root: BasePart): Vector3
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = root.CFrame.LookVector
	end
	local horizontal = Vector3.new(direction.X, 0, direction.Z)
	return if horizontal.Magnitude >= 0.1 then horizontal.Unit else Vector3.new(0, 0, -1)
end

-- Faz a previsão local das condições de esquiva para resposta visual imediata, sem substituir a validação do servidor.
-- Retorna os componentes do personagem necessários quando ele está vivo, ocioso, sem carga e fora do cooldown local.
local function podeEsquivar(player: Player): (boolean, Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootInstance = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local root = if rootInstance and rootInstance:IsA("BasePart") then rootInstance else nil
	if not character or not humanoid or humanoid.Health <= 0 or not root then
		return false, character, humanoid, root
	end
	if
		player:GetAttribute("Downed")
		or player:GetAttribute("CarryingVulnerableCargo")
		or player:GetAttribute("CombatAction") ~= "Idle"
		or SwordAttackAnimator.EstaOcupado()
		or os.clock() - lastDodgeAt < DODGE.Cooldown
	then
		return false, character, humanoid, root
	end
	return true, character, humanoid, root
end

-- Consome o início da ação de entrada, toca a animação prevista e solicita ao servidor uma esquiva na direção calculada.
local function processarAcaoEsquiva(
	_name: string,
	inputState: Enum.UserInputState
): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local player = Players.LocalPlayer
	local allowed, character, humanoid, root = podeEsquivar(player)
	if allowed and character and humanoid and root then
		lastDodgeAt = os.clock()
		local direction = obterDirecaoEsquiva(humanoid, root)
		DodgeAnimator.Reproduzir(character, DODGE.Duration)
		requestAbility:FireServer("Dodge", direction)
	end
	return Enum.ContextActionResult.Sink
end

-- Vincula a esquiva ao Q, ButtonB e botão de toque, configurando título e posição do controle móvel.
function DodgeController.Iniciar()
	if started then
		return
	end
	started = true
	ContextActionService:BindAction(
		ACTION_NAME,
		processarAcaoEsquiva,
		true,
		Enum.KeyCode.Q,
		Enum.KeyCode.ButtonB
	)
	ContextActionService:SetTitle(ACTION_NAME, "ESQUIVA")
	ContextActionService:SetPosition(ACTION_NAME, UDim2.new(1, -270, 1, -105))
end

-- Remove o vínculo de entrada, cancela a animação ativa e reinicia o cooldown apenas mantido para previsão local.
function DodgeController.Parar()
	if not started then
		return
	end
	started = false
	ContextActionService:UnbindAction(ACTION_NAME)
	DodgeAnimator.Parar()
	lastDodgeAt = -math.huge
end

return DodgeController

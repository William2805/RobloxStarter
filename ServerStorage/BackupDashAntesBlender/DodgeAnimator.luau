--!strict

local RunService = game:GetService("RunService")

local DodgeAnimator = {}
local SOURCE_ANIMATION_ID = "rbxassetid://6692601621"

local activeTrack: AnimationTrack? = nil
local fallbackConnection: RBXScriptConnection? = nil
local fallbackJoint: Motor6D? = nil

-- Desconecta a rotação procedural de fallback e restaura a transformação original da articulação do torso.
local function pararAnimacaoAlternativa()
	if fallbackConnection then
		fallbackConnection:Disconnect()
		fallbackConnection = nil
	end
	if fallbackJoint and fallbackJoint.Parent then
		fallbackJoint.Transform = CFrame.identity
	end
	fallbackJoint = nil
end

-- Encerra e descarta tanto a AnimationTrack importada quanto qualquer fallback procedural em andamento.
function DodgeAnimator.Parar()
	pararAnimacaoAlternativa()
	if activeTrack then
		activeTrack:Stop(0.05)
		activeTrack:Destroy()
		activeTrack = nil
	end
end

-- Informa se alguma das duas estratégias visuais de esquiva ainda está ativa no cliente.
function DodgeAnimator.EstaOcupado(): boolean
	return activeTrack ~= nil or fallbackConnection ~= nil
end

-- Simula uma cambalhota R15 girando o Root Motor6D a cada PreSimulation durante a duração da esquiva.
-- Esse caminho é usado quando o asset de animação não carrega ou não possui duração reproduzível.
local function reproduzirAnimacaoAlternativa(character: Model, duration: number)
	local lowerTorso = character:FindFirstChild("LowerTorso")
	local rootJoint = if lowerTorso then lowerTorso:FindFirstChild("Root") else nil
	if not rootJoint then
		local raiz = character:FindFirstChild("HumanoidRootPart")
		rootJoint = if raiz then raiz:FindFirstChild("RootJoint") else nil
	end
	if not rootJoint or not rootJoint:IsA("Motor6D") then
		return
	end
	fallbackJoint = rootJoint
	local startedAt = os.clock()
	fallbackConnection = RunService.PreSimulation:Connect(function()
		local elapsed = os.clock() - startedAt
		if elapsed >= duration or not character.Parent then
			pararAnimacaoAlternativa()
			return
		end
		local progress = math.clamp(elapsed / duration, 0, 1)
		local orientacao = rootJoint.C0.Rotation
		rootJoint.Transform = orientacao:Inverse()
			* CFrame.Angles(-math.pi * 2 * progress, 0, 0)
			* orientacao
	end)
end

-- Tenta reproduzir e ajustar ao tempo da esquiva a animação importada; usa o movimento procedural como fallback.
-- Personagens ausentes, mortos ou removidos são ignorados sem deixar trilhas ou conexões ativas.
function DodgeAnimator.Reproduzir(character: Model?, duration: number)
	DodgeAnimator.Parar()
	if not character or not character.Parent then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		reproduzirAnimacaoAlternativa(character, duration)
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = SOURCE_ANIMATION_ID
	local success, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	animation:Destroy()
	if success and track then
		activeTrack = track
		track.Priority = Enum.AnimationPriority.Action4
		local played = pcall(function()
			track:Play(0.05)
			if track.Length > 0 then
				track:AdjustSpeed(track.Length / duration)
			end
		end)
		if played then
			task.delay(0.1, function()
				if activeTrack == track and track.Length <= 0 then
					DodgeAnimator.Parar()
					reproduzirAnimacaoAlternativa(character, math.max(0.1, duration - 0.1))
				end
			end)
			task.delay(duration, function()
				if activeTrack == track then
					DodgeAnimator.Parar()
				end
			end)
			return
		end
		track:Destroy()
		activeTrack = nil
	end
	reproduzirAnimacaoAlternativa(character, duration)
end

return DodgeAnimator

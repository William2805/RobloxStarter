--!strict

local Configuracao = require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Config.ConfiguracaoDash)
local AnimadorDash = {}

-- O servidor inicia uma unica trilha e o Animator a replica para todos os clientes.
-- Nao existe fallback procedural: as poses sao os clipes exportados do Blender.
function AnimadorDash.Iniciar(personagem: Model, modalidade: string): AnimationTrack?
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	local animador = if humanoide then humanoide:FindFirstChildOfClass("Animator") else nil
	if not humanoide or humanoide.RigType ~= Enum.HumanoidRigType.R6 or not animador then
		return nil
	end
	local identificador = (Configuracao.Animacoes :: { [string]: string })[modalidade]
	if not identificador then return nil end
	local animacao = Instance.new("Animation")
	animacao.Name = "Dash_" .. modalidade
	animacao.AnimationId = identificador
	local sucesso, resultado = pcall(function()
		return animador:LoadAnimation(animacao)
	end)
	animacao:Destroy()
	if not sucesso then
		warn("[Dash] Falha ao carregar animacao: " .. tostring(resultado))
		return nil
	end
	local trilha = resultado :: AnimationTrack
	trilha.Priority = if modalidade == "Frente" then Enum.AnimationPriority.Action4 else Enum.AnimationPriority.Action
	trilha.Looped = false
	local iniciou, erro = pcall(function()
		trilha:Play(0.03, 1, 1)
	end)
	if not iniciou then
		trilha:Destroy()
		warn("[Dash] Falha ao iniciar animacao: " .. tostring(erro))
		return nil
	end
	return trilha
end

function AnimadorDash.Parar(trilha: AnimationTrack)
	trilha:Stop(0.06)
	task.delay(0.08, function()
		trilha:Destroy()
	end)
end

return AnimadorDash

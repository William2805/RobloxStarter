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

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnemyAnimationLogic = require(script.Parent.EnemyAnimationLogic)

type AnimationSet = EnemyAnimationLogic.AnimationSet
type AnimationState = EnemyAnimationLogic.AnimationState

local EnemyAnimator = {}
EnemyAnimator.__index = EnemyAnimator

type Self = {
	Model: Model,
	Humanoid: Humanoid,
	Tracks: { [string]: AnimationTrack },
	CurrentState: AnimationState?,
	AttackGeneration: number,
	AttackLockedUntil: number,
	Destroyed: boolean,
}

local PRIORITIES: { [string]: Enum.AnimationPriority } = {
	Idle = Enum.AnimationPriority.Idle,
	Walk = Enum.AnimationPriority.Movement,
	Attack = Enum.AnimationPriority.Action,
	Death = Enum.AnimationPriority.Action4,
}

-- Localiza o catálogo compartilhado de animações de monstros usado para resolver as sequências configuradas.
local function obterPastaMonstros(): Folder?
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local animations = if shared then shared:FindFirstChild("Animations") else nil
	local monsters = if animations then animations:FindFirstChild("Monsters") else nil
	return if monsters and monsters:IsA("Folder") then monsters else nil
end

-- Interrompe com transição a AnimationTrack somente se ela ainda estiver sendo reproduzida.
local function pararTrilhaAnimacao(track: AnimationTrack, fadeTime: number)
	if track.IsPlaying then
		track:Stop(fadeTime)
	end
end

-- Constrói um controlador para o modelo, valida seu catálogo e carrega no Animator as trilhas de cada estado.
function EnemyAnimator.novo(model: Model, humanoid: Humanoid, animationSet: AnimationSet): Self
	local self: Self = setmetatable({
		Model = model,
		Humanoid = humanoid,
		Tracks = {},
		CurrentState = nil,
		AttackGeneration = 0,
		AttackLockedUntil = 0,
		Destroyed = false,
	}, EnemyAnimator) :: any

	local monstersFolder = obterPastaMonstros()
	if not monstersFolder then
		warn(
			"[RUM] ReplicatedStorage.Shared.Animations.Monsters ausente; inimigos continuarão sem animação"
		)
		return self
	end
	local valid, reason = EnemyAnimationLogic.ValidarCatalogo(monstersFolder, animationSet)
	if not valid then
		warn(`[RUM] catálogo de animação inválido para {animationSet.FolderName}: {reason}`)
		return self
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local folder = monstersFolder:FindFirstChild(animationSet.FolderName) :: Folder
	for _, clipName in EnemyAnimationLogic.RequiredClips do
		local assetName = (animationSet :: any)[clipName] :: string
		local animation = folder:FindFirstChild(assetName) :: Animation
		if animation.AnimationId ~= "" then
			local success, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if success and track then
				track.Priority = PRIORITIES[clipName]
				track.Looped = clipName == "Idle" or clipName == "Walk"
				self.Tracks[clipName] = track
			else
				warn(`[RUM] falha ao carregar {animationSet.FolderName}/{assetName}`)
			end
		end
	end
	return self
end

-- Troca o estado locomotor atual com crossfade, evitando reiniciar uma trilha que já está ativa.
function EnemyAnimator:_reproduzirEstado(state: AnimationState, fadeTime: number)
	if self.Destroyed or self.CurrentState == state then
		return
	end
	if
		state ~= "Death"
		and self.CurrentState == "Attack"
		and os.clock() < self.AttackLockedUntil
	then
		return
	end
	self.CurrentState = state
	for name, track in self.Tracks do
		if name ~= state then
			pararTrilhaAnimacao(track, fadeTime)
		end
	end
	local track = self.Tracks[state]
	if track and not track.IsPlaying then
		track:Play(fadeTime)
	end
end

-- Transiciona o inimigo para a animação contínua de repouso.
function EnemyAnimator:ReproduzirParado()
	self:_reproduzirEstado("Idle", 0.16)
end

-- Transiciona o inimigo para a animação contínua de deslocamento.
function EnemyAnimator:ReproduzirCaminhada()
	self:_reproduzirEstado("Walk", 0.12)
end

-- Reproduz um ataque isolado e dispara o callback de impacto no marcador da animação ou no tempo de fallback informado.
function EnemyAnimator:ReproduzirAtaque(hitTime: number, onImpact: () -> ())
	if self.Destroyed then
		return
	end
	self.AttackGeneration += 1
	local generation = self.AttackGeneration
	local trilhaAtaque = self.Tracks.Attack
	self.AttackLockedUntil = os.clock()
		+ math.max(hitTime + 0.25, 0.4, if trilhaAtaque then trilhaAtaque.Length else 0)
	local startedAt = os.clock()
	local fired = false
	local markerConnection: RBXScriptConnection? = nil
	-- Centraliza o impacto para que marcador e temporizador concorrentes nunca apliquem o mesmo golpe duas vezes.
	local function dispararUmaVez(markerReached: boolean)
		if fired or self.Destroyed or generation ~= self.AttackGeneration then
			return
		end
		if
			not EnemyAnimationLogic.DeveDispararImpacto(
				fired,
				markerReached,
				os.clock() - startedAt,
				hitTime
			)
		then
			return
		end
		fired = true
		if markerConnection then
			markerConnection:Disconnect()
			markerConnection = nil
		end
		onImpact()
	end
	self.CurrentState = "Attack"
	for name, otherTrack in self.Tracks do
		if name ~= "Attack" then
			pararTrilhaAnimacao(otherTrack, 0.08)
		end
	end
	local track = self.Tracks.Attack
	if track then
		markerConnection = track:GetMarkerReachedSignal("Hit"):Connect(function()
			dispararUmaVez(true)
		end)
		track:Play(0.08)
	end
	task.delay(math.max(0, hitTime), function()
		dispararUmaVez(false)
	end)
end

-- Interrompe os demais estados e executa a animação de morte sem repetição.
function EnemyAnimator:ReproduzirMorte()
	if self.Destroyed then
		return
	end
	self.AttackGeneration += 1
	self.AttackLockedUntil = 0
	self.CurrentState = nil
	self:_reproduzirEstado("Death", 0.06)
end

-- A reacao e uma sobreposicao visual; nao invalida o golpe nem trava a IA.
function EnemyAnimator:ReagirImpacto(forte: boolean)
 local catalogo=obterPastaMonstros()
 local pasta=if catalogo then catalogo:FindFirstChild(self.Model:GetAttribute("CatalogoAnimacoes") or self.Model.Name) else nil
 local animacao=if pasta then pasta:FindFirstChild(if forte then "ReacaoForte" else "ReacaoLeve") else nil
 local animador=self.Humanoid:FindFirstChildOfClass("Animator")
 if not animacao or not animacao:IsA("Animation") or not animador then return end
 local sucesso,trilha=pcall(function()return animador:LoadAnimation(animacao)end)
 if sucesso then
  trilha.Priority=Enum.AnimationPriority.Action2;trilha.Looped=false;trilha:Play(0.04,if forte then 0.8 else 0.45,1)
  task.delay(if forte then 0.6 else 0.3,function()trilha:Stop(0.08);trilha:Destroy()end)
 end
end

-- Desconecta sinais, interrompe trilhas carregadas e invalida callbacks pendentes deste controlador.
function EnemyAnimator:Destruir()
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	self.AttackGeneration += 1
	for _, track in self.Tracks do
		pararTrilhaAnimacao(track, 0)
		track:Destroy()
	end
	table.clear(self.Tracks)
	self.CurrentState = nil
end

return EnemyAnimator

--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")

local EnemyAnimationLogic = require(script.Parent.EnemyAnimationLogic)
local ConfiguracaoElemental = require(ReplicatedStorage.Shared.Config.ConfiguracaoElemental)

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
    ConexaoPoseFinal: RBXScriptConnection?,
    GeracaoSobreposicao: { [string]: number },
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

local function obterTransicaoClipe(anterior: string?, proximo: string): number
    local tempos = ConfiguracaoElemental.Transicoes
    if proximo == "Death" then
        return tempos.Morte
    elseif proximo == "Idle" then
        return tempos.Repouso
    elseif proximo == "Guarda_Combate" then
        return tempos.Guarda
    elseif proximo:find("^Reacao_Golpe_") then
        return tempos.Reacao
    elseif anterior and anterior:match("^m[1-4]$") and proximo:match("^m[1-4]$") then
        return tempos.Combo
    elseif proximo:find("Walk") or proximo:find("Running") then
        return tempos.Movimento
    end
    return tempos.Padrao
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
        ConexaoPoseFinal = nil,
        GeracaoSobreposicao = {},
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
    local catalogo = obterPastaMonstros()
    local pasta = if catalogo
        then catalogo:FindFirstChild(
            self.Model:GetAttribute("CatalogoAnimacoes") or self.Model.Name
        )
        else nil
    local animacao = if pasta
        then pasta:FindFirstChild(if forte then "ReacaoForte" else "ReacaoLeve")
        else nil
    local animador = self.Humanoid:FindFirstChildOfClass("Animator")
    if not animacao or not animacao:IsA("Animation") or not animador then
        return
    end
    local sucesso, trilha = pcall(function()
        return animador:LoadAnimation(animacao)
    end)
    if sucesso then
        trilha.Priority = Enum.AnimationPriority.Action2
        trilha.Looped = false
        trilha:Play(0.04, if forte then 0.8 else 0.45, 1)
        task.delay(if forte then 0.6 else 0.3, function()
            trilha:Stop(0.08)
            trilha:Destroy()
        end)
    end
end

-- Desconecta sinais, interrompe trilhas carregadas e invalida callbacks pendentes deste controlador.
function EnemyAnimator:Destruir()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    self:DesconectarPoseFinal()
    self.AttackGeneration += 1
    for _, track in self.Tracks do
        pararTrilhaAnimacao(track, 0)
        track:Destroy()
    end
    table.clear(self.Tracks)
    self.CurrentState = nil
end

-- Extensão por nomes preserva os quatro estados usados pelas criaturas antigas.
function EnemyAnimator:CarregarClipes(nomes: { string }): boolean
    local catalogo = obterPastaMonstros()
    local pasta = catalogo
        and catalogo:FindFirstChild(self.Model:GetAttribute("CatalogoAnimacoes") or self.Model.Name)
    local animador = self.Humanoid:FindFirstChildOfClass("Animator")
    if not pasta or not animador then
        return false
    end
    for _, nome in nomes do
        if self.Tracks[nome] then
            if self.Model:GetAttribute("IAElemental") and nome ~= "Death" then
                self.Tracks[nome].Priority = Enum.AnimationPriority.Action2
            end
            continue
        end
        local animacao = pasta:FindFirstChild(nome)
        if not animacao or not animacao:IsA("Animation") or animacao.AnimationId == "" then
            return false
        end
        local sucesso, trilha = pcall(function()
            return animador:LoadAnimation(animacao)
        end)
        if not sucesso then
            return false
        end
        trilha.Priority = if nome == "Death"
            then Enum.AnimationPriority.Action4
            elseif self.Model:GetAttribute("IAElemental") then Enum.AnimationPriority.Action2
            elseif nome == "Idle" then Enum.AnimationPriority.Idle
            elseif nome:find("Walk") or nome:find("Running") then Enum.AnimationPriority.Movement
            else Enum.AnimationPriority.Action2
        trilha.Looped = animacao:GetAttribute("Repetir") == true
        self.Tracks[nome] = trilha
    end
    return true
end

-- Clipes opcionais: carrega os que existem com AnimationId; ausentes são ignorados sem erro.
function EnemyAnimator:CarregarOpcionais(nomes: { string })
    local catalogo = obterPastaMonstros()
    local pasta = catalogo
        and catalogo:FindFirstChild(self.Model:GetAttribute("CatalogoAnimacoes") or self.Model.Name)
    local animador = self.Humanoid:FindFirstChildOfClass("Animator")
    if not pasta or not animador then
        return
    end
    for _, nome in nomes do
        local animacao = pasta:FindFirstChild(nome)
        if
            not self.Tracks[nome]
            and animacao
            and animacao:IsA("Animation")
            and animacao.AnimationId ~= ""
        then
            local sucesso, trilha = pcall(function()
                return animador:LoadAnimation(animacao)
            end)
            if sucesso and trilha then
                trilha.Priority = Enum.AnimationPriority.Action2
                trilha.Looped = false
                self.Tracks[nome] = trilha
            end
        end
    end
end

-- Toca o clipe por cima da ação atual, com peso reduzido, sem trocar o estado nem parar os demais.
-- Repetições durante a duração só reajustam o peso (não reiniciam a pose).
function EnemyAnimator:ReproduzirSobreposicao(
    nome: string,
    peso: number,
    duracao: number,
    transicao: number?
): boolean
    local trilha = self.Tracks[nome]
    if self.Destroyed or not trilha or self.CurrentState == (nome :: any) then
        return false
    end
    local fade = transicao or ConfiguracaoElemental.Transicoes.Reacao
    local geracao = (self.GeracaoSobreposicao[nome] or 0) + 1
    self.GeracaoSobreposicao[nome] = geracao
    trilha.Priority = Enum.AnimationPriority.Action2
    trilha.Looped = false
    if trilha.IsPlaying then
        trilha:AdjustWeight(peso, fade)
    else
        trilha:Play(fade, peso, 1)
    end
    task.delay(duracao, function()
        if self.Destroyed or self.GeracaoSobreposicao[nome] ~= geracao then
            return
        end
        pararTrilhaAnimacao(trilha, fade)
    end)
    return true
end

function EnemyAnimator:DesconectarPoseFinal()
    if self.ConexaoPoseFinal then
        self.ConexaoPoseFinal:Disconnect()
        self.ConexaoPoseFinal = nil
    end
end

-- Segura a última pose até a próxima ação, sem deixar o clipe cair no repouso do rig.
function EnemyAnimator:PreservarPoseFinal(nome: string, trilha: AnimationTrack)
    self:DesconectarPoseFinal()
    if trilha.Looped or nome == "Death" then
        return
    end
    self.ConexaoPoseFinal = Ciclo.PreAnimation:Connect(function(intervalo)
        self:AtualizarPoseFinal(nome, trilha, intervalo)
    end)
end

function EnemyAnimator:AtualizarPoseFinal(nome: string, trilha: AnimationTrack, intervalo: number)
    if self.Destroyed or self.CurrentState ~= nome or not trilha.IsPlaying then
        self:DesconectarPoseFinal()
        return
    end
    if
        trilha.Length > 0
        and trilha.TimePosition + intervalo * trilha.Speed >= trilha.Length - 1 / 120
    then
        trilha.TimePosition = math.max(0, trilha.Length - 1 / 120)
        trilha:AdjustSpeed(0)
        self:DesconectarPoseFinal()
    end
end

function EnemyAnimator:ClipesProntos(nomes: { string }): boolean
    for _, nome in nomes do
        if not self.Tracks[nome] or self.Tracks[nome].Length <= 0 then
            return false
        end
    end
    return true
end

function EnemyAnimator:ReproduzirClipe(
    nome: string,
    repetir: boolean?,
    reiniciar: boolean?,
    velocidade: number?
): AnimationTrack?
    if self.Destroyed then
        return nil
    end
    local trilha = self.Tracks[nome]
    if not trilha then
        return nil
    end
    if self.CurrentState == (nome :: any) and trilha.IsPlaying and not reiniciar then
        if velocidade then
            trilha:AdjustSpeed(velocidade)
        end
        return trilha
    end
    local transicao = obterTransicaoClipe(self.CurrentState :: any, nome)
    self:DesconectarPoseFinal()
    self.CurrentState = nome :: any
    if repetir ~= nil then
        trilha.Looped = repetir
    end
    if trilha.IsPlaying and not reiniciar then
        trilha:AdjustWeight(1, transicao)
        trilha:AdjustSpeed(velocidade or 1)
    else
        trilha:Play(transicao, 1, velocidade or 1)
    end
    for outro, ativa in self.Tracks do
        if outro ~= nome then
            pararTrilhaAnimacao(ativa, transicao)
        end
    end
    self:PreservarPoseFinal(nome, trilha)
    return trilha
end

function EnemyAnimator:CancelarClipes()
    self:DesconectarPoseFinal()
    self.AttackGeneration += 1
    self.AttackLockedUntil = 0
    self.CurrentState = nil
    for _, trilha in self.Tracks do
        pararTrilhaAnimacao(trilha, ConfiguracaoElemental.Transicoes.Padrao)
    end
end

return EnemyAnimator

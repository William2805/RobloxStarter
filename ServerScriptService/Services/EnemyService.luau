--!strict

local EnemyDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local LootRoller = require(ReplicatedStorage.Shared.Loot.LootRoller)
local EnemyAnimator = require(script.Parent.EnemyAnimator)
local Posicionador = require(script.Parent.PosicionadorInimigos)
local ServicoRagdoll = require(script.Parent.ServicoRagdoll)
local ServicoImpulso = require(script.Parent.ServicoImpulso)
local RegrasImpacto = require(ReplicatedStorage.Shared.Combat.RegrasImpacto)
local ConfiguracaoImpactos = require(ReplicatedStorage.Shared.Config.ConfiguracaoImpactos)

local Types = require(ReplicatedStorage.Shared.Types)

local EnemyService = {}
local CerebroCriatura = require(script.Parent.Criaturas.CerebroCriatura)
local controladores: { [Model]: any } = {}
local resolverDetalhado: any = nil
local remotoElemental: RemoteEvent? = nil
local capturarElemental: any = nil
local liberarElemental: any = nil

function EnemyService:DefinirCombateElemental(
    resolver: any,
    remoto: RemoteEvent,
    capturar: any,
    liberar: any
)
    resolverDetalhado = resolver
    remotoElemental = remoto
    capturarElemental = capturar
    liberarElemental = liberar
end
local resolverImpacto: ((Model, Model, any) -> boolean)? = nil

function EnemyService:DefinirResolverImpacto(resolver: (Model, Model, any) -> boolean)
    resolverImpacto = resolver
end

type EnemyState = {
    AguardandoOcupante: boolean,
    Ocupante: Player?,
    Model: Model,
    EncounterId: string,
    Definition: Types.EnemyDefinition,
    EnemyAnchor: BasePart,
    LootAnchor: BasePart,
    RoomBounds: BasePart,
    Contributions: { [Player]: number },
    Animator: any,
    LastAttackAt: number,
    Alive: boolean,
    OnCleared: (number, string?) -> (),
}

local WorldService: any = nil
type ContratoCargas = {
    CriarBau: (
        self: ContratoCargas,
        recompensa: string,
        nivel: number,
        posicao: Vector3,
        prioridade: Player?
    ) -> Model,
}
local ServicoCargas: ContratoCargas
local Notify: RemoteEvent
local states: { [Model]: EnemyState } = {}
local activeByEncounter: { [string]: EnemyState } = {}
local enemiesFolder: Folder
local CanDamagePlayer: (Player) -> boolean = function()
    return true
end

type PlayerHitImpact = {
    Direction: Vector3,
    Knockback: number,
    ReacaoForte: boolean?,
    Variante: string?,
    SemReacaoLeve: boolean?,
    -- M1 comum não finalizador (nil conta como M1; habilidades enviam false);
    -- dentro da janela de imunidade só gera reação visual.
    Basico: boolean?,
}

-- Resolve a peça de referência espacial do inimigo, priorizando HumanoidRootPart e usando PrimaryPart como fallback.
local function obterRaiz(model: Model): BasePart?
    local root = model:FindFirstChild("HumanoidRootPart")
    return if root and root:IsA("BasePart") then root else model.PrimaryPart
end

-- Verifica se um ponto está dentro da caixa orientada da sala após convertê-lo ao espaço local da peça.
local function pontoEstaDentroParte(part: BasePart, point: Vector3): boolean
    local localPoint = part.CFrame:PointToObjectSpace(point)
    local half = part.Size * 0.5
    return math.abs(localPoint.X) <= half.X
        and math.abs(localPoint.Y) <= half.Y
        and math.abs(localPoint.Z) <= half.Z
end

-- Localiza no ServerStorage o template privado da criatura solicitada, retornando nil se o catálogo estiver incompleto.
local function obterModelo(name: string): Model?
    local content = ServerStorage:FindFirstChild("Content")
    local props = if content then content:FindFirstChild("Props") else nil
    local creatures = if props then props:FindFirstChild("Creatures") else nil
    local template = if creatures then creatures:FindFirstChild(name) else nil
    return if template and template:IsA("Model") then template else nil
end

-- Cria sobre o inimigo uma identificação e barra de vida que acompanham as alterações do Humanoid.
local function criarInterfaceStatus(state: EnemyState, humanoid: Humanoid)
    if state.Definition.Id == "CaveGuardian" then
        humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
        return
    end
    local root = obterRaiz(state.Model)
    if not root then
        return
    end
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "EnemyStatus"
    billboard.Adornee = root
    billboard.Size = UDim2.fromScale(6, 1.6)
    billboard.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
    billboard.AlwaysOnTop = false
    billboard.MaxDistance = 25
    billboard.Parent = state.Model

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Size = UDim2.fromScale(1, 0.55)
    title.BackgroundTransparency = 1
    title.Text =
        `{state.Definition.DisplayName} • {state.Definition.Rarity} • T{state.Definition.DifficultyTier}`
    title.TextColor3 = Color3.new(1, 1, 1)
    title.TextStrokeColor3 = Color3.new(0, 0, 0)
    title.TextStrokeTransparency = 1
    title.Font = Enum.Font.GothamBlack
    title.TextScaled = true
    title.Parent = billboard
    local titleOutline = Instance.new("UIStroke")
    titleOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    titleOutline.Color = Color3.new(0, 0, 0)
    titleOutline.Thickness = 1.5
    titleOutline.Parent = title

    local bar = Instance.new("Frame")
    bar.Position = UDim2.fromScale(0.08, 0.68)
    bar.Size = UDim2.fromScale(0.84, 0.1)
    bar.BackgroundColor3 = Color3.new(1, 1, 1)
    bar.BackgroundTransparency = 0.72
    bar.BorderSizePixel = 0
    bar.Parent = billboard
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = bar

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = Color3.fromRGB(232, 66, 76)
    fill.BorderSizePixel = 0
    fill.Parent = bar
    local fillCorner = corner:Clone()
    fillCorner.Parent = fill

    local value = Instance.new("TextLabel")
    value.Size = UDim2.fromScale(1, 1)
    value.BackgroundTransparency = 1
    value.TextColor3 = Color3.new(1, 1, 1)
    value.TextStrokeColor3 = Color3.new(0, 0, 0)
    value.TextStrokeTransparency = 1
    value.Font = Enum.Font.GothamBlack
    value.TextScaled = true
    value.ZIndex = 2
    value.Parent = bar
    local valueOutline = Instance.new("UIStroke")
    valueOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    valueOutline.Color = Color3.new(0, 0, 0)
    valueOutline.Thickness = 1.5
    valueOutline.Parent = value

    -- Recalcula preenchimento e texto da barra sempre que a vida do inimigo mudar.
    local function atualizar()
        fill.Size =
            UDim2.fromScale(math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1), 1)
        value.Text = `{math.ceil(humanoid.Health)}/{math.ceil(humanoid.MaxHealth)}`
    end
    atualizar()
    humanoid.HealthChanged:Connect(atualizar)
end

-- Procura o jogador vivo mais próximo que esteja dentro dos limites da sala e fora de zonas seguras.
-- Retorna jogador, personagem e distância para que a IA reutilize a mesma seleção na decisão atual.
local function encontrarAlvoMaisProximo(
    state: EnemyState,
    rootPosition: Vector3,
    ignorarAlcance: boolean?
): (Player?, Model?, number)
    local bestPlayer: Player? = nil
    local bestCharacter: Model? = nil
    local bestDistance = if ignorarAlcance then math.huge else state.Definition.AggroRange
    for _, player in Players:GetPlayers() do
        if state.Ocupante and state.Ocupante ~= player then
            continue
        end
        local character = player.Character
        local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
        local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
        if
            character
            and humanoid
            and humanoid.Health > 0
            and root
            and root:IsA("BasePart")
            and pontoEstaDentroParte(state.RoomBounds, root.Position)
            and not WorldService:EstaEmZonaSegura(character)
        then
            local distance = (root.Position - rootPosition).Magnitude
            if distance < bestDistance then
                bestDistance = distance
                bestPlayer = player
                bestCharacter = character
            end
        end
    end
    return bestPlayer, bestCharacter, bestDistance
end

-- Injeta serviços e callbacks de combate, cria a pasta de inimigos ativos e prepara a validação de dano contra jogadores.
function EnemyService:Inicializar(
    worldService: any,
    servicoCargas: ContratoCargas,
    notifyRemote: RemoteEvent,
    canDamagePlayer: ((Player) -> boolean)?
)
    WorldService = worldService
    ServicoCargas = servicoCargas
    Notify = notifyRemote
    CanDamagePlayer = canDamagePlayer or function()
        return true
    end
    enemiesFolder = Workspace:FindFirstChild("RUM_Enemies") :: Folder
    if not enemiesFolder then
        enemiesFolder = Instance.new("Folder")
        enemiesFolder.Name = "RUM_Enemies"
        enemiesFolder.Parent = Workspace
    end
    for _, child in enemiesFolder:GetChildren() do
        child:Destroy()
    end
end

-- Clona e posiciona o inimigo definido nos anchors da sala, configura atributos, animação, interface e estado de contribuição.
-- A morte chama o callback do encontro com o atraso de reciclagem calculado para a criatura.
function EnemyService:CriarEncontro(
    context: Types.EncounterContext,
    definitionId: string,
    onCleared: (number, string?) -> ()
): Model?
    if activeByEncounter[context.EncounterId] then
        return nil
    end
    local definition = EnemyDefinitions.ObterPorId(definitionId)
    local template = if definition then obterModelo(definition.TemplateName) else nil
    if not definition or not template then
        warn(`[RUM] Encontro {context.EncounterId} sem inimigo/template válido ({definitionId})`)
        return nil
    end
    local model = template:Clone()
    if definition.Id == "CaveGuardian" then
        model = require(script.Parent.Criaturas.PreparadorModeloElemental).NormalizarEscala(model)
        local escala = require(ReplicatedStorage.Shared.Config.ConfiguracaoElemental).EscalaCombate
        model:ScaleTo(escala)
        model:SetAttribute("EscalaCombate", escala)
    end
    model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    model.Name = definition.Id
    model:SetAttribute("EnemyDefinitionId", definition.Id)
    model:SetAttribute("EncounterId", context.EncounterId)
    model:SetAttribute("DifficultyTier", definition.DifficultyTier)
    model:SetAttribute("Rarity", definition.Rarity)
    model.Parent = enemiesFolder
    model:PivotTo(Posicionador.ObterQuadroNascimento(model, context.EnemyAnchor, context.Room))
    CollectionService:AddTag(model, "Enemy")

    local humanoid = model:FindFirstChildOfClass("Humanoid")
    local root = obterRaiz(model)
    assert(
        humanoid and root,
        `RUM: template {definition.TemplateName} precisa de Humanoid e HumanoidRootPart`
    )
    humanoid.MaxHealth = definition.MaxHealth
    humanoid.Health = humanoid.MaxHealth
    humanoid.WalkSpeed = definition.WalkSpeed
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    root:SetNetworkOwner(nil)

    local state: EnemyState = {
        AguardandoOcupante = context.AguardarOcupante == true,
        Ocupante = context.Ocupante,
        Model = model,
        EncounterId = context.EncounterId,
        Definition = definition,
        EnemyAnchor = context.EnemyAnchor,
        LootAnchor = context.LootAnchor,
        RoomBounds = context.RoomBounds,
        Contributions = {},
        Animator = EnemyAnimator.novo(model, humanoid, definition.Animations),
        LastAttackAt = 0,
        Alive = true,
        OnCleared = onCleared,
    }
    states[model] = state
    model:SetAttribute("AguardandoOcupante", state.AguardandoOcupante)
    activeByEncounter[context.EncounterId] = state
    state.Animator:ReproduzirParado()
    criarInterfaceStatus(state, humanoid)
    humanoid.Died:Connect(function()
        self:AoMorrer(state)
    end)
    task.spawn(function()
        self:ExecutarIA(state)
    end)
    return model
end

function EnemyService:AtivarEncontro(identificador: string, jogador: Player): boolean
    local estado = activeByEncounter[identificador]
    if not estado or not estado.Alive or not estado.AguardandoOcupante then
        return false
    end
    if
        estado.Model:GetAttribute("IAElemental") == true
        and estado.Model:GetAttribute("AnimacoesElementalProntas") ~= true
    then
        return false
    end
    estado.Ocupante = jogador
    estado.AguardandoOcupante = false
    estado.Model:SetAttribute("AguardandoOcupante", false)
    return true
end

-- Mantém o ciclo de perseguição e ataque de um inimigo enquanto seu estado e modelo permanecerem ativos.
-- A IA respeita alcance, cooldown, cambaleio, limites da sala, zonas seguras e i-frames antes de causar dano.
function EnemyService:ExecutarIA(state: EnemyState)
    if state.Definition.Id == "CaveGuardian" then
        assert(resolverDetalhado and remotoElemental, "Combate elemental não configurado")
        local controlador = CerebroCriatura.Novo(state, {
            Resolver = resolverDetalhado,
            Capturar = capturarElemental,
            LiberarCaptura = liberarElemental,
            Remoto = remotoElemental,
            ValidarAlvo = function(alvo: Model): boolean
                local raiz = obterRaiz(alvo)
                local jogador = Players:GetPlayerFromCharacter(alvo)
                return raiz ~= nil
                    and jogador ~= nil
                    and (not state.Ocupante or jogador == state.Ocupante)
                    and pontoEstaDentroParte(state.RoomBounds, raiz.Position)
                    and not WorldService:EstaEmZonaSegura(alvo)
            end,
            ObterAlvo = function()
                local raiz = obterRaiz(state.Model)
                if not raiz then
                    return nil, nil, math.huge
                end
                return encontrarAlvoMaisProximo(state, raiz.Position, true)
            end,
        })
        controladores[state.Model] = controlador
        controlador:Executar()
        return
    end
    local humanoid = state.Model:FindFirstChildOfClass("Humanoid")
    while state.Alive and state.Model.Parent and humanoid and humanoid.Health > 0 do
        if state.AguardandoOcupante then
            task.wait(0.2)
            continue
        end
        if
            state.Model:GetAttribute("Ragdoll")
            or state.Model:GetAttribute("CapturadoHabilidade")
            or (tonumber(state.Model:GetAttribute("AtordoadoHabilidadeAte")) or 0) > os.clock()
        then
            task.wait(0.1)
            continue
        end
        local root = obterRaiz(state.Model)
        if root then
            if not pontoEstaDentroParte(state.RoomBounds, root.Position) then
                state.Animator:ReproduzirCaminhada()
                humanoid:MoveTo(state.EnemyAnchor.Position)
            else
                local targetPlayer, targetCharacter, distance =
                    encontrarAlvoMaisProximo(state, root.Position)
                if targetCharacter then
                    local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
                    local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
                    if targetRoot and targetRoot:IsA("BasePart") and targetHumanoid then
                        if distance <= state.Definition.AttackRange then
                            state.Animator:ReproduzirParado()
                            if
                                os.clock() - state.LastAttackAt >= state.Definition.AttackCooldown
                            then
                                state.LastAttackAt = os.clock()
                                state.Animator:ReproduzirAtaque(
                                    state.Definition.Animations.AttackHitTime,
                                    function()
                                        if
                                            not state.Alive
                                            or state.Model:GetAttribute("Ragdoll")
                                            or state.Model:GetAttribute("CapturadoHabilidade")
                                            or (tonumber(
                                                state.Model:GetAttribute("AtordoadoHabilidadeAte")
                                            ) or 0) > os.clock()
                                            or not targetCharacter.Parent
                                            or targetHumanoid.Health <= 0
                                        then
                                            return
                                        end
                                        local currentRoot = obterRaiz(state.Model)
                                        local currentTargetRoot =
                                            targetCharacter:FindFirstChild("HumanoidRootPart")
                                        if
                                            not currentRoot
                                            or not currentTargetRoot
                                            or not currentTargetRoot:IsA("BasePart")
                                        then
                                            return
                                        end
                                        if
                                            not pontoEstaDentroParte(
                                                state.RoomBounds,
                                                currentTargetRoot.Position
                                            )
                                            or (
                                                    currentTargetRoot.Position
                                                    - currentRoot.Position
                                                ).Magnitude
                                                > state.Definition.AttackRange
                                        then
                                            return
                                        end
                                        if targetPlayer and not CanDamagePlayer(targetPlayer) then
                                            return
                                        end
                                        local confirmado = false
                                        if resolverImpacto then
                                            confirmado =
                                                resolverImpacto(state.Model, targetCharacter, {
                                                    Dano = state.Definition.Damage,
                                                    Direcao = currentTargetRoot.Position
                                                        - currentRoot.Position,
                                                    Alcance = state.Definition.AttackRange,
                                                })
                                        end
                                        if targetPlayer and confirmado then
                                            Notify:FireClient(targetPlayer, {
                                                Kind = "Damage",
                                                Text = `-{state.Definition.Damage} de vida`,
                                            })
                                        end
                                    end
                                )
                            end
                        else
                            state.Animator:ReproduzirCaminhada()
                            humanoid:MoveTo(targetRoot.Position)
                        end
                    end
                else
                    local retornando = Posicionador.DistanciaHorizontal(
                        root.Position,
                        state.EnemyAnchor.Position
                    ) > 1.5
                    if retornando then
                        state.Animator:ReproduzirCaminhada()
                    else
                        state.Animator:ReproduzirParado()
                    end
                    humanoid:MoveTo(state.EnemyAnchor.Position)
                end
            end
        end
        task.wait(0.2)
    end
end

-- Valida um acerto do jogador, reduz a vida do inimigo e registra sua contribuição para prioridade do saque.
-- O impacto opcional pode aplicar knockback e um stagger temporário sem confiar em estado fornecido pelo cliente.
function EnemyService:AplicarDano(
    model: Model,
    amount: number,
    player: Player,
    impact: PlayerHitImpact?
): boolean
    local state = states[model]
    if state and state.AguardandoOcupante then
        return false
    end
    if state and state.Ocupante and state.Ocupante ~= player then
        return false
    end
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not state or not state.Alive or not humanoid or humanoid.Health <= 0 or amount <= 0 then
        return false
    end
    state.Contributions[player] = (state.Contributions[player] or 0)
        + math.min(amount, humanoid.Health)
    local vidaAnterior = humanoid.Health
    local controlador = controladores[model]
    if controlador then
        controlador:PrepararDano()
    end
    humanoid:TakeDamage(amount)
    if controlador then
        controlador:ReceberDano(math.max(0, vidaAnterior - humanoid.Health), impact)
        return true
    end
    -- Ataques especiais controlam o alvo: sem knockback/ragdoll aqui, só a reação visual.
    if impact and humanoid.Health > 0 and impact.SemReacaoLeve then
        state.Animator:ReagirImpacto(false)
        return true
    end
    if impact and humanoid.Health > 0 and not impact.SemReacaoLeve then
        local root = obterRaiz(model)
        local horizontal = Vector3.new(impact.Direction.X, 0, impact.Direction.Z)
        if root and impact.Knockback > 0 and horizontal.Magnitude >= 0.1 then
            root.AssemblyLinearVelocity = horizontal.Unit * impact.Knockback
                + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
        end
        if impact.Variante then
            humanoid:Move(Vector3.zero)
            ServicoRagdoll.Ativar(model, ConfiguracaoImpactos.DuracaoRagdoll, function()
                model:SetAttribute(
                    "ImuneStunBasicoAte",
                    os.clock() + ConfiguracaoImpactos.ImunidadeStunBasico
                )
            end)
            ServicoImpulso.Aplicar(
                model,
                RegrasImpacto.ObterImpulso(impact.Variante, impact.Direction),
                impact.Variante
            )
        else
            state.Animator:ReagirImpacto(impact.ReacaoForte == true)
        end
    end
    return true
end

-- Finaliza o estado do inimigo uma única vez, escolhe o maior contribuidor, sorteia o saque e agenda a liberação do encontro.
-- Respeita a reserva da sala do chefe também antes de uma habilidade capturar o alvo.
function EnemyService:PodeReceberHabilidade(modelo: Model, jogador: Player): boolean
    local estado = states[modelo]
    return estado ~= nil
        and estado.Alive
        and not estado.AguardandoOcupante
        and (estado.Ocupante == nil or estado.Ocupante == jogador)
end

function EnemyService:SuspenderHabilidade(modelo: Model)
    local controlador = controladores[modelo]
    if controlador then
        controlador:SuspenderHabilidade()
    end
end

function EnemyService:AoMorrer(state: EnemyState)
    if not state.Alive then
        return
    end
    state.Alive = false
    if controladores[state.Model] then
        controladores[state.Model]:Destruir("Derrota")
        controladores[state.Model] = nil
    end
    state.Animator:ReproduzirMorte()
    activeByEncounter[state.EncounterId] = nil
    local topPlayer: Player? = nil
    local topDamage = -1
    for player, damage in state.Contributions do
        if player.Parent == Players and damage > topDamage then
            topDamage = damage
            topPlayer = player
        end
    end
    local luck = if topPlayer then tonumber(topPlayer:GetAttribute("Luck")) or 0 else 0
    local rewardId = LootRoller.sortear(state.Definition.LootTableId, luck)
    local bau = ServicoCargas:CriarBau(
        rewardId,
        state.Definition.DifficultyTier,
        state.LootAnchor.Position,
        topPlayer
    )
    if topPlayer then
        Notify:FireClient(
            topPlayer,
            { Kind = "Priority", Text = "Você tem 5s de prioridade no baú da sala!" }
        )
    end
    states[state.Model] = nil
    task.delay(state.Definition.Animations.DeathDuration, function()
        state.Animator:Destruir()
        state.Model:Destroy()
    end)
    state.OnCleared(state.Definition.RespawnSeconds, bau:GetAttribute("CargoInstanceId"))
end

-- Desistir ou reiniciar nao equivale a matar o chefe: nao concede recompensa.
function EnemyService:EncerrarEncontro(identificador: string)
    local estado = activeByEncounter[identificador]
    if not estado then
        return
    end
    estado.Alive = false
    if controladores[estado.Model] then
        controladores[estado.Model]:Destruir()
        controladores[estado.Model] = nil
    end
    activeByEncounter[identificador] = nil
    states[estado.Model] = nil
    ServicoRagdoll.Restaurar(estado.Model)
    estado.Animator:Destruir()
    estado.Model:Destroy()
end

-- Conta somente estados de inimigos que ainda estão marcados como vivos.
function EnemyService:ObterQuantidadeAtivos(): number
    local count = 0
    for _, state in activeByEncounter do
        if state.Alive then
            count += 1
        end
    end
    return count
end

-- Remove o jogador das tabelas de contribuição de todos os inimigos ativos ao sair da sessão.
function EnemyService:LiberarJogador(player: Player)
    for _, state in states do
        state.Contributions[player] = nil
    end
end

return EnemyService

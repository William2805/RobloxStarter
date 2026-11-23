--!strict

local PlayerConfig = require(game:GetService("ReplicatedStorage").Shared.Config.PlayerConfig)

local CombatConfig = require(game:GetService("ReplicatedStorage").Shared.Config.CombatConfig)

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatMath = require(ReplicatedStorage.Shared.Combat.CombatMath)
local CombatRules = require(ReplicatedStorage.Shared.Combat.CombatRules)
local RegrasCorrida = require(ReplicatedStorage.Shared.Combat.RegrasCorrida)
local Cooldown = require(ReplicatedStorage.Shared.Utils.Cooldown)
local ValidarSolicitacao = require(ReplicatedStorage.Shared.Utils.ValidarSolicitacao)
local LimitesRemotes = require(ReplicatedStorage.Shared.Config.LimitesRemotes)
local Types = require(ReplicatedStorage.Shared.Types)
local AparenciaPersonagem = require(script.Parent.AparenciaPersonagem)
local RegistroInventario = require(script.Parent.RegistroCombateInventario)
local HabilidadesEspadas = require(script.Parent.ServicoHabilidadesEspadas)
local RegrasHabilidades = require(ReplicatedStorage.Shared.Combat.RegrasHabilidadesEspadas)

local ConfiguracaoImpactos = require(ReplicatedStorage.Shared.Config.ConfiguracaoImpactos)
local ConfiguracaoElemental = require(ReplicatedStorage.Shared.Config.ConfiguracaoElemental)
local ConfiguracaoAnimacoes = require(ReplicatedStorage.Shared.Config.AnimacoesJogador)

local CombatService = {}
local ServicoDash = require(script.Parent.ServicoDash)
local ServicoHitboxes = require(script.Parent.ServicoHitboxes)
local ServicoMiraAtaque = require(script.Parent.ServicoMiraAtaque)
local AnimadorAtaquesServidor = require(script.Parent.AnimadorAtaquesServidor)
local ConfiguracaoAtaques = require(ReplicatedStorage.Shared.Config.ConfiguracaoAtaques)
local ConfiguracaoDash = require(ReplicatedStorage.Shared.Config.ConfiguracaoDash)
local RegrasDash = require(ReplicatedStorage.Shared.Combat.RegrasDash)

local WorldService: any = nil
local EnemyService: any = nil
type ContratoCargas = {
    Soltar: (self: ContratoCargas, jogador: Player, posicao: Vector3?) -> boolean,
}
local ServicoCargas: ContratoCargas
local InventoryService: any = nil
local Notify: RemoteEvent
local ultimasSolicitacoes: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local ultimasSolicitacoesDash: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local ataquesAntecipados: { [Player]: any } = {}
local recargasEvasivo: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local capturasElemental: { [Model]: Model } = setmetatable({}, { __mode = "k" }) :: any
local lastAbility: { [Player]: number } = {}
local ultimosRemotos: { [Player]: { [string]: number } } = {}
local RemotoCombate: RemoteEvent

-- Aplica o intervalo mínimo por jogador definido em LimitesRemotes; retorna false se o pedido deve ser descartado.
local function liberarCooldownRemoto(player: Player, chave: string, intervalo: number): boolean
    local registros = ultimosRemotos[player]
    if not registros then
        registros = {}
        ultimosRemotos[player] = registros
    end
    local agora = os.clock()
    if not Cooldown.estaDisponivel(registros[chave], agora, intervalo) then
        return false
    end
    registros[chave] = agora
    return true
end

-- Estados liga/desliga: valor false nunca é descartado nem atualiza o timestamp (evita estado preso ligado).
-- Valor que não seja boolean é descartado.
local function liberarCooldownLigaDesliga(
    player: Player,
    chave: string,
    intervalo: number,
    valor: any
): boolean
    if typeof(valor) ~= "boolean" then
        return false
    end
    if valor == false then
        return true
    end
    return liberarCooldownRemoto(player, chave, intervalo)
end
local ServicoRagdoll = require(script.Parent.ServicoRagdoll)
local ServicoImpulso = require(script.Parent.ServicoImpulso)
local AnimadorEstadosCombate = require(script.Parent.AnimadorEstadosCombate)
local RegrasImpacto = require(ReplicatedStorage.Shared.Combat.RegrasImpacto)
local ServicoParry = require(script.Parent.Criaturas.ServicoParry)
local RegrasElemental = require(ReplicatedStorage.Shared.Combat.RegrasElemental)

type PlayerCombatState = {
    Action: string,
    ActionEndsAt: number,
    ComboStage: number,
    ComboExpiresAt: number,
    RecargasDash: { Curto: number, Frontal: number },
    InvulnerableStartsAt: number,
    InvulnerableEndsAt: number,
    Generation: number,
    Ragdoll: boolean,
    RagdollAte: number,
    Atordoado: boolean,
    AtordoadoAte: number,
    Espaco: boolean,
    SoltouTerceiro: boolean,
    SaltoTerceiro: boolean,
    BloqueioInterrompido: boolean?,
}

local combatStates: { [any]: PlayerCombatState } = {}
local bonecosRegistrados: { [Model]: { RBXScriptConnection } } = {}
local restricoesHabilidades: { [Model]: any } = {}
local OrientacaoGolpe = require(ReplicatedStorage.Shared.Combat.OrientacaoGolpe)

-- Confirma que o valor recebido do cliente é um Vector3 finito e seguro para cálculos de direção.
-- Essa validação impede vetores inválidos de contaminarem raycasts, velocidades e operações com Unit.
local function direcaoValida(value: any): boolean
    return CombatRules.direcaoEhFinita(value)
end

-- Cria o estado autoritativo inicial de combate de um jogador, sem ação, combo ou invulnerabilidade ativos.
-- Generation identifica ações assíncronas e permite invalidar callbacks pertencentes a uma ação anterior.
local function criarEstadoCombate(): PlayerCombatState
    return {
        Action = "Idle",
        ActionEndsAt = 0,
        ComboStage = 0,
        ComboExpiresAt = 0,
        RecargasDash = { Curto = 0, Frontal = 0 },
        InvulnerableStartsAt = 0,
        InvulnerableEndsAt = 0,
        Generation = 0,
        Ragdoll = false,
        RagdollAte = 0,
        Atordoado = false,
        AtordoadoAte = 0,
        Espaco = false,
        SoltouTerceiro = false,
        SaltoTerceiro = false,
    }
end

-- Retorna o estado de combate mantido pelo servidor para o jogador.
-- Caso ainda não exista, inicializa e registra um estado limpo antes de devolvê-lo.
local function obterEstadoCombate(player: any): PlayerCombatState
    local state = combatStates[player]
    if not state then
        state = criarEstadoCombate()
        combatStates[player] = state
    end
    return state
end

-- Encerra uma ação cujo prazo já terminou e sincroniza o atributo público CombatAction com o estado ocioso.
-- A função não interfere em ações ainda vigentes nem altera as janelas de combo e esquiva.
local function atualizarAcao(player: Player, state: PlayerCombatState, now: number)
    if
        state.Action ~= "Idle"
        and state.Action ~= "Bloqueando"
        and not state.Ragdoll
        and now >= state.AtordoadoAte
        and CombatRules.acaoDisponivel(state.ActionEndsAt, now)
    then
        state.Action = "Idle"
        player:SetAttribute("CombatAction", "Idle")
    end
end

-- Resolve, de forma tolerante a respawn, o personagem, Humanoid e HumanoidRootPart atuais do jogador.
-- Componentes ainda inexistentes são retornados como nil para que o chamador possa recusar a ação com segurança.
local function obterPartesPersonagem(player: any): (Model?, Humanoid?, BasePart?)
    local character = if typeof(player) == "Instance" and player:IsA("Model")
        then player
        else player.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    return character, humanoid, if root and root:IsA("BasePart") then root else nil
end

-- Localiza a peça usada como referência espacial de um modelo, priorizando HumanoidRootPart e usando PrimaryPart como fallback.
local function obterRaizModelo(model: Model): BasePart?
    local root = model:FindFirstChild("HumanoidRootPart")
    return if root and root:IsA("BasePart") then root else model.PrimaryPart
end

-- Verifica se existe um caminho direto entre atacante e alvo por meio de raycast.
-- O próprio atacante é ignorado; o impacto é válido quando não há obstáculo ou quando a primeira colisão pertence ao alvo.
local function possuiLinhaVisao(
    attackerCharacter: Model,
    target: Model,
    origin: Vector3,
    targetPosition: Vector3
): boolean
    local parameters = RaycastParams.new()
    parameters.FilterType = Enum.RaycastFilterType.Exclude
    parameters.FilterDescendantsInstances = { attackerCharacter }
    local result = Workspace:Raycast(origin, targetPosition - origin, parameters)
    return result == nil or result.Instance:IsDescendantOf(target)
end

-- Recalcula a velocidade do jogador a partir do estado atual de carga, recuperação e knockdown.
-- O servidor escreve o WalkSpeed final no Humanoid para manter as penalidades de movimento autoritativas.
function CombatService:AtualizarMovimento(player: any)
    local _, humanoid = obterPartesPersonagem(player)
    if not humanoid then
        return
    end
    local multiplicadorPeso = 1
    if player:GetAttribute("CarryingVulnerableCargo") then
        local weightClass = tostring(player:GetAttribute("CargoWeightClass") or "Light")
        multiplicadorPeso = TreasureConfig.CarryWeightMultipliers[weightClass]
            or PlayerConfig.CarrySpeedMultiplier
    end
    local correndo = RegrasCorrida.PodeCorrer(
        player:GetAttribute("CorridaSolicitada") == true,
        tostring(player:GetAttribute("CombatAction") or "Idle"),
        player:GetAttribute("AtaqueMantido") == true,
        (player:GetAttribute("Ragdoll") == true or player:GetAttribute("Atordoado") == true),
        humanoid.Health > 0,
        humanoid.Sit or humanoid.PlatformStand
    )
    player:SetAttribute("Correndo", correndo)
    humanoid.WalkSpeed = RegrasCorrida.CalcularVelocidade(
        correndo,
        multiplicadorPeso,
        player:GetAttribute("RecoverySlow") == true,
        (player:GetAttribute("Ragdoll") == true or player:GetAttribute("Atordoado") == true)
    )
    if
        player:GetAttribute("RecuperandoCombo")
        or player:GetAttribute("DashEmAtaque")
        or player:GetAttribute("RecuperandoAtaque")
        or player:GetAttribute("InventarioAberto")
        or player:GetAttribute("HabilidadeEspadaAtiva")
        or player:GetAttribute("CapturadoHabilidade")
    then
        humanoid.WalkSpeed = 0
    end
    if player:GetAttribute("Bloqueando") then
        humanoid.WalkSpeed = RegrasCorrida.CalcularVelocidade(
            false,
            multiplicadorPeso,
            player:GetAttribute("RecoverySlow") == true,
            false
        ) * ConfiguracaoImpactos.MultiplicadorBloqueio
    end
    local bloqueiaSalto = player:GetAttribute("RecuperandoCombo")
        or player:GetAttribute("HabilidadeEspadaAtiva")
        or player:GetAttribute("CapturadoHabilidade")
        or player:GetAttribute("InventarioAberto")
        or player:GetAttribute("Ragdoll")
        or player:GetAttribute("Atordoado")
        or player:GetAttribute("Bloqueando")
        or player:GetAttribute("DashEmAtaque")
        or player:GetAttribute("RecuperandoAtaque")
        or (player:GetAttribute("AtaqueMantido") and obterEstadoCombate(player).Espaco)
    local estado = obterEstadoCombate(player)
    if not (estado :: any).PotenciaSalto then
        (estado :: any).PotenciaSalto = humanoid.JumpPower;
        (estado :: any).AlturaSalto = humanoid.JumpHeight
    end
    humanoid.JumpPower = if bloqueiaSalto then 0 else (estado :: any).PotenciaSalto
    humanoid.JumpHeight = if bloqueiaSalto then 0 else (estado :: any).AlturaSalto
    if bloqueiaSalto then
        humanoid.Jump = false
    end
end

function CombatService:DefinirCorrida(jogador: Player, solicitada: any)
    if typeof(solicitada) ~= "boolean" or jogador.Parent ~= Players then
        return
    end
    local _, humanoide = obterPartesPersonagem(jogador)
    if
        solicitada
        and (
            not humanoide
            or humanoide.Health <= 0
            or (
                jogador:GetAttribute("Ragdoll")
                or jogador:GetAttribute("Atordoado")
                or jogador:GetAttribute("Bloqueando")
            )
        )
    then
        return
    end
    jogador:SetAttribute("CorridaSolicitada", solicitada)
end

-- A intenção mantida apenas suspende corrida; cada golpe continua sendo validado separadamente.
function CombatService:DefinirAtaqueMantido(jogador: Player, mantido: any)
    if typeof(mantido) ~= "boolean" or jogador.Parent ~= Players then
        return
    end
    if
        mantido and (not self:PodeAgir(jogador) or not InventoryService:ObterArmaEquipada(jogador))
    then
        return
    end
    jogador:SetAttribute("AtaqueMantido", mantido)
    local estado = obterEstadoCombate(jogador)
    if not mantido and estado.ComboStage == 3 and os.clock() <= estado.ComboExpiresAt then
        estado.SoltouTerceiro = true
    end
    self:AtualizarMovimento(jogador)
end

-- Inicializa atributos e estado de combate do jogador, além de preparar cada personagem criado após um respawn.
-- Também conecta atualização de movimento às mudanças de carga e garante que tesouros sejam soltos na morte.
function CombatService:RegistrarJogador(player: Player)
    combatStates[player] = criarEstadoCombate()
    recargasEvasivo[player] = recargasEvasivo[player] or 0
    player:SetAttribute("EvasivoDisponivelEm", recargasEvasivo[player])
    player.DevEnableMouseLock = true
    player:SetAttribute("ImpactoArcanoDisponivelEm", 0)
    player:SetAttribute("Ragdoll", false)
    player:SetAttribute("Atordoado", false)
    player:SetAttribute("Bloqueando", false)
    player:SetAttribute("RecoverySlow", false)
    player:SetAttribute("CarryingTreasure", false)
    player:SetAttribute("CarryingVulnerableCargo", false)
    player:SetAttribute("CombatAction", "Idle")
    player:SetAttribute("ComboStage", 0)
    player:SetAttribute("CorridaSolicitada", false)
    player:SetAttribute("Correndo", false)
    player:SetAttribute("AtaqueMantido", false)

    -- Restaura vida, recursos e estados transitórios sempre que um novo personagem é associado ao jogador.
    -- A conexão de morte solta a carga na última posição conhecida antes que o personagem seja removido.
    local function configurarPersonagem(character: Model)
        local humanoid = character:WaitForChild("Humanoid") :: Humanoid
        player:SetAttribute("AgarradoElemental", false)
        character:SetAttribute("Ragdoll", false)
        character:SetAttribute("Atordoado", false)
        character:SetAttribute("Bloqueando", false)
        player:SetAttribute("DashEmAtaque", false)
        player:SetAttribute("GiroRecuperacaoDash", false)
        player:SetAttribute("RecuperandoAtaque", false)
        player:SetAttribute("RecuperandoCombo", false)
        humanoid.BreakJointsOnDeath = false
        humanoid.StateChanged:Connect(function(_anterior, novo)
            local estado = obterEstadoCombate(player)
            if
                player.Character == character
                and os.clock() <= estado.ComboExpiresAt
                and novo == Enum.HumanoidStateType.Jumping
                and estado.ComboStage == 3
                and estado.SoltouTerceiro
                and not player:GetAttribute("AtaqueMantido")
            then
                estado.SaltoTerceiro = true
            end
        end)
        task.spawn(AparenciaPersonagem.Aplicar, player, character)
        -- Criado no servidor para replicar as trilhas iniciadas pelo dono do personagem.
        if not humanoid:FindFirstChildOfClass("Animator") then
            local animador = Instance.new("Animator")
            animador.Parent = humanoid
        end
        task.spawn(AnimadorEstadosCombate.Preparar, character)
        task.spawn(AnimadorAtaquesServidor.Preparar, character)
        humanoid.MaxHealth = PlayerConfig.MaxHealth
        humanoid.Health = humanoid.MaxHealth
        player:SetAttribute("Ragdoll", false)
        player:SetAttribute("Atordoado", false)
        player:SetAttribute("Bloqueando", false)
        player:SetAttribute("RecoverySlow", false)
        combatStates[player] = criarEstadoCombate()
        player:SetAttribute("CombatAction", "Idle")
        player:SetAttribute("ComboStage", 0)
        player:SetAttribute("CorridaSolicitada", false)
        player:SetAttribute("Correndo", false)
        player:SetAttribute("AtaqueMantido", false)
        humanoid:GetPropertyChangedSignal("Sit"):Connect(function()
            self:AtualizarMovimento(player)
        end)
        humanoid:GetPropertyChangedSignal("PlatformStand"):Connect(function()
            self:AtualizarMovimento(player)
        end)
        character.ChildRemoved:Connect(function(objeto: Instance)
            if objeto:IsA("Tool") and objeto:GetAttribute("ItemType") == "Weapon" then
                player:SetAttribute("AtaqueMantido", false)
                local estado = obterEstadoCombate(player)
                if estado.Action == "Attacking" then
                    self:InterromperJogador(player)
                    estado.Action = "Idle"
                    estado.ActionEndsAt = os.clock()
                    player:SetAttribute("CombatAction", "Idle")
                end
            end
        end)
        character.ChildAdded:Connect(function(objeto: Instance)
            if objeto:IsA("Tool") and objeto:GetAttribute("ItemType") == "Cargo" then
                task.defer(function()
                    if player.Character == character and player:GetAttribute("Bloqueando") then
                        humanoid:UnequipTools()
                    end
                end)
            end
        end)
        task.defer(function()
            self:AtualizarMovimento(player)
        end)
        humanoid.Died:Connect(function()
            if player.Character ~= character then
                return
            end
            ServicoParry.LiberarJogador(player)
            self:InterromperJogador(player)
            player:SetAttribute("Bloqueando", false)
            player:SetAttribute("Atordoado", false)
            player:SetAttribute("CorridaSolicitada", false)
            player:SetAttribute("Correndo", false)
            player:SetAttribute("AtaqueMantido", false)
            local root = character:FindFirstChild("HumanoidRootPart")
            ServicoCargas:Soltar(
                player,
                if root and root:IsA("BasePart") then root.Position else nil
            )
        end)
    end
    player.CharacterAdded:Connect(configurarPersonagem)
    if player.Character then
        configurarPersonagem(player.Character)
    end

    for _, attribute in
        {
            "CarryingVulnerableCargo",
            "CargoWeightClass",
            "RecoverySlow",
            "Ragdoll",
            "Atordoado",
            "Bloqueando",
            "CorridaSolicitada",
            "AtaqueMantido",
            "CombatAction",
            "DashEmAtaque",
            "RecuperandoCombo",
            "RecuperandoAtaque",
        }
    do
        player:GetAttributeChangedSignal(attribute):Connect(function()
            if player:GetAttribute("Ragdoll") then
                player:SetAttribute("CorridaSolicitada", false)
                player:SetAttribute("AtaqueMantido", false)
            end
            if
                player.Character
                and (
                    attribute == "Ragdoll"
                    or attribute == "Atordoado"
                    or attribute == "Bloqueando"
                )
            then
                player.Character:SetAttribute(attribute, player:GetAttribute(attribute))
            end
            self:AtualizarMovimento(player)
        end)
    end
end

-- Injeta as dependências do serviço, conecta os remotes autoritativos de ataque e esquiva e inicia a manutenção de recursos.
-- As recargas são validadas no servidor no momento de cada solicitação.
function CombatService:Inicializar(
    worldService: any,
    enemyService: any,
    servicoCargas: ContratoCargas,
    inventoryService: any,
    notifyRemote: RemoteEvent,
    attackRemote: RemoteEvent,
    abilityRemote: RemoteEvent
)
    WorldService = worldService
    EnemyService = enemyService
    ServicoCargas = servicoCargas
    InventoryService = inventoryService
    Notify = notifyRemote
    ServicoDash.Inicializar(self, InventoryService, EnemyService, abilityRemote)
    HabilidadesEspadas.Inicializar(self, InventoryService, WorldService, abilityRemote)

    RemotoCombate = abilityRemote
    attackRemote.OnServerEvent:Connect(function(player, direction, solicitacao)
        if not ValidarSolicitacao.ehNova(solicitacao, ultimasSolicitacoes[player]) then
            return
        end
        ultimasSolicitacoes[player] = solicitacao
        if not liberarCooldownRemoto(player, "RequestAttack", LimitesRemotes.RequestAttack) then
            abilityRemote:FireClient(player, "AtaqueRejeitado", solicitacao)
            return
        end
        if ataquesAntecipados[player] or not direcaoValida(direction) then
            abilityRemote:FireClient(player, "AtaqueRejeitado", solicitacao)
            return
        end
        local estado = obterEstadoCombate(player)
        local restante = estado.ActionEndsAt - os.clock()
        if
            restante > 0
            and restante <= ConfiguracaoAnimacoes.JanelaAntecipacao
            and (estado.Action == "Attacking" or ServicoDash.PodeAntecipar(player, estado))
        then
            local personagem = player.Character
            local ferramenta = if personagem then personagem:FindFirstChildOfClass("Tool") else nil
            local registro = { Geracao = estado.Generation, Personagem = personagem, Valido = true }
            local conexao: RBXScriptConnection? = nil
            if ferramenta then
                conexao = ferramenta.AncestryChanged:Connect(function()
                    if ferramenta.Parent ~= personagem then
                        registro.Valido = false
                    end
                end)
            end
            ataquesAntecipados[player] = registro
            task.delay(restante + 0.005, function()
                if conexao then
                    conexao:Disconnect()
                end
                if ataquesAntecipados[player] ~= registro then
                    return
                end
                ataquesAntecipados[player] = nil
                if not player.Parent then
                    return
                end
                local valido = registro.Valido
                    and player.Character == personagem
                    and combatStates[player] == estado
                    and estado.Generation == registro.Geracao
                    and ferramenta
                    and ferramenta.Parent == personagem
                if not valido or not self:TentarAtaqueBasico(player, direction, solicitacao) then
                    abilityRemote:FireClient(player, "AtaqueRejeitado", solicitacao)
                end
            end)
            return
        end
        local aceito = self:TentarAtaqueBasico(player, direction, solicitacao)
        if not aceito then
            abilityRemote:FireClient(player, "AtaqueRejeitado", solicitacao)
        end
    end)
    abilityRemote.OnServerEvent:Connect(
        function(player, abilityId, direction, modalidade, solicitacao, identificadorHabilidade)
            if typeof(abilityId) ~= "string" then
                return
            end
            if abilityId == "HabilidadeEspada" then
                HabilidadesEspadas.Solicitar(
                    player,
                    direction,
                    modalidade,
                    solicitacao,
                    identificadorHabilidade
                )
            elseif abilityId == "Dodge" then
                if not liberarCooldownRemoto(player, "Dodge", LimitesRemotes.Dodge) then
                    return
                end
                if not ValidarSolicitacao.ehNova(solicitacao, ultimasSolicitacoesDash[player]) then
                    return
                end
                ultimasSolicitacoesDash[player] = solicitacao
                local aceito = self:TentarEsquiva(player, direction, modalidade, solicitacao)
                abilityRemote:FireClient(
                    player,
                    "DashResposta",
                    player,
                    modalidade,
                    Workspace:GetServerTimeNow(),
                    solicitacao,
                    aceito,
                    player.Character
                )
            elseif abilityId == "AjustarDash" then
                if liberarCooldownRemoto(player, "AjustarDash", LimitesRemotes.AjustarDash) then
                    ServicoDash.AjustarDirecao(player, direction, modalidade)
                end
            elseif abilityId == "AjustarMiraAtaque" then
                if
                    liberarCooldownRemoto(
                        player,
                        "AjustarMiraAtaque",
                        LimitesRemotes.AjustarMiraAtaque
                    )
                then
                    ServicoMiraAtaque.AjustarDirecao(player, direction, modalidade)
                end
            elseif abilityId == "DefinirCorrida" then
                if
                    liberarCooldownLigaDesliga(
                        player,
                        "DefinirCorrida",
                        LimitesRemotes.DefinirCorrida,
                        direction
                    )
                then
                    self:DefinirCorrida(player, direction)
                end
            elseif abilityId == "DefinirAtaqueMantido" then
                if
                    liberarCooldownLigaDesliga(
                        player,
                        "DefinirAtaqueMantido",
                        LimitesRemotes.DefinirAtaqueMantido,
                        direction
                    )
                then
                    self:DefinirAtaqueMantido(player, direction)
                end
            elseif abilityId == "DefinirEspaco" then
                if
                    typeof(direction) == "boolean"
                    and liberarCooldownLigaDesliga(
                        player,
                        "DefinirEspaco",
                        LimitesRemotes.DefinirEspaco,
                        direction
                    )
                then
                    obterEstadoCombate(player).Espaco = direction
                    self:AtualizarMovimento(player)
                end
            elseif abilityId == "DefinirBloqueio" then
                if
                    liberarCooldownLigaDesliga(
                        player,
                        "DefinirBloqueio",
                        LimitesRemotes.DefinirBloqueio,
                        direction
                    )
                then
                    self:DefinirBloqueio(player, direction)
                end
            end
            -- abilityId desconhecido ou de tipo inesperado: descartado sem efeito.
        end
    )
end

-- Valida as condições mínimas para uma ação de combate: personagem completo, Humanoid vivo, raiz presente e ausência de knockdown.
-- Retorna junto o personagem e sua raiz para evitar novas buscas nos fluxos que continuarem a ação.
function CombatService:PodeAgir(
    player: any,
    permitirInventario: boolean?
): (boolean, Model?, BasePart?)
    local character, humanoid, root = obterPartesPersonagem(player)
    if
        not character
        or not humanoid
        or humanoid.Health <= 0
        or not root
        or player:GetAttribute("Ragdoll")
        or player:GetAttribute("Atordoado")
        or player:GetAttribute("Bloqueando")
        or (player:GetAttribute("InventarioAberto") and not permitirInventario)
        or player:GetAttribute("HabilidadeEspadaAtiva")
        or player:GetAttribute("CapturadoHabilidade")
    then
        return false, character, root
    end
    return true, character, root
end

function CombatService:ObterEstadoHabilidade(jogador: any): any
    return obterEstadoCombate(jogador)
end

function CombatService:EhBonecoRegistrado(modelo: Model): boolean
    return bonecosRegistrados[modelo] ~= nil
end

function CombatService:ObterBonecosRegistrados(): { Model }
    local lista = {}
    for modelo in bonecosRegistrados do
        table.insert(lista, modelo)
    end
    return lista
end

function CombatService:TemVisaoHabilidade(atacante: Model, alvo: Model, origem: Vector3): boolean
    local raiz = obterRaizModelo(alvo)
    return raiz ~= nil and possuiLinhaVisao(atacante, alvo, origem, raiz.Position)
end

function CombatService:PodeReceberHabilidade(modelo: Model, autor: Player): boolean
    local jogador: any = Players:GetPlayerFromCharacter(modelo)
        or (if bonecosRegistrados[modelo] then modelo else nil)
    if not jogador then
        return EnemyService:PodeReceberHabilidade(modelo, autor)
            and os.clock() >= (tonumber(modelo:GetAttribute("EsquivaElementalAte")) or 0)
    end
    local estado = obterEstadoCombate(jogador)
    return not CombatRules.estaInvulneravel(
        os.clock(),
        estado.InvulnerableStartsAt,
        estado.InvulnerableEndsAt
    )
end

function CombatService:IniciarHabilidade(jogador: Player)
    self:InterromperJogador(jogador)
    local estado = obterEstadoCombate(jogador)
    estado.Action = "HabilidadeEspada"
    estado.ActionEndsAt = math.huge
    estado.ComboStage = 0
    estado.ComboExpiresAt = 0
    jogador:SetAttribute("ComboStage", 0)
    jogador:SetAttribute("CombatAction", estado.Action)
    self:AtualizarMovimento(jogador)
end

function CombatService:ConcluirHabilidade(jogador: Player, combo: any?)
    local estado = obterEstadoCombate(jogador)
    if combo then
        estado.ComboStage, estado.ComboExpiresAt =
            RegrasHabilidades.RestaurarCombo(combo, os.clock())
    else
        estado.ComboStage = 0
        estado.ComboExpiresAt = 0
    end
    jogador:SetAttribute("ComboStage", estado.ComboStage)
    if estado.Action == "HabilidadeEspada" then
        estado.Action = "Idle"
        estado.ActionEndsAt = os.clock()
        jogador:SetAttribute("CombatAction", "Idle")
    end
    self:AtualizarMovimento(jogador)
end

function CombatService:PrepararRestricaoHabilidade(modelo: Model)
    local jogador: any = Players:GetPlayerFromCharacter(modelo)
        or (if bonecosRegistrados[modelo] then modelo else nil)
    if jogador then
        self:InterromperJogador(jogador)
        local estado = obterEstadoCombate(jogador)
        estado.Action = "CapturadoHabilidade"
        estado.ActionEndsAt = math.huge
        jogador:SetAttribute("CombatAction", estado.Action)
    else
        EnemyService:SuspenderHabilidade(modelo)
    end
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    if humanoide then
        restricoesHabilidades[modelo] = restricoesHabilidades[modelo]
            or {
                Velocidade = humanoide.WalkSpeed,
                Potencia = humanoide.JumpPower,
                Altura = humanoide.JumpHeight,
                Rotacao = humanoide.AutoRotate,
            }
        humanoide.WalkSpeed = 0
        humanoide.JumpPower = 0
        humanoide.JumpHeight = 0
        humanoide.AutoRotate = false
        humanoide:Move(Vector3.zero)
    end
end

-- Uma restrição de habilidade nunca restaura movimento no meio de um ragdoll vigente.
function CombatService:FinalizarRestricaoHabilidade(modelo: Model)
    if not modelo.Parent then
        restricoesHabilidades[modelo] = nil
        return
    end
    if modelo:GetAttribute("Ragdoll") then
        task.delay(0.1, function()
            if restricoesHabilidades[modelo] then
                self:FinalizarRestricaoHabilidade(modelo)
            end
        end)
        return
    end
    if
        modelo:GetAttribute("CapturadoHabilidade")
        or (tonumber(modelo:GetAttribute("AtordoadoHabilidadeAte")) or 0) > os.clock()
    then
        return
    end
    local registro = restricoesHabilidades[modelo]
    restricoesHabilidades[modelo] = nil
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    if registro and humanoide then
        humanoide.WalkSpeed = registro.Velocidade
        humanoide.JumpPower = registro.Potencia
        humanoide.JumpHeight = registro.Altura
        humanoide.AutoRotate = registro.Rotacao
    end
    local jogador: any = Players:GetPlayerFromCharacter(modelo)
        or (if bonecosRegistrados[modelo] then modelo else nil)
    if jogador then
        local estado = obterEstadoCombate(jogador)
        if estado.Action == "CapturadoHabilidade" then
            estado.Action = "Idle"
            estado.ActionEndsAt = os.clock()
            jogador:SetAttribute("CombatAction", "Idle")
        end
        self:AtualizarMovimento(jogador)
    end
end

function CombatService:AtordoarAlvoHabilidade(modelo: Model, duracao: number)
    if
        HabilidadesEspadas.ResisteInterrupcao(modelo) or modelo:GetAttribute("CapturadoHabilidade")
    then
        return
    end
    local jogador: any = Players:GetPlayerFromCharacter(modelo)
        or (if bonecosRegistrados[modelo] then modelo else nil)
    if jogador then
        self:Atordoar(jogador, duracao)
        return
    end
    self:PrepararRestricaoHabilidade(modelo)
    local prazo =
        math.max(os.clock() + duracao, tonumber(modelo:GetAttribute("AtordoadoHabilidadeAte")) or 0)
    modelo:SetAttribute("AtordoadoHabilidadeAte", prazo)
    task.delay(duracao, function()
        if modelo:GetAttribute("AtordoadoHabilidadeAte") == prazo then
            self:FinalizarRestricaoHabilidade(modelo)
        end
    end)
end

function CombatService:DerrubarAlvoHabilidade(modelo: Model, direcao: Vector3, configuracao: any)
    HabilidadesEspadas.Interromper(modelo)
    local horizontal = direcao * Vector3.new(1, 0, 1)
    local impulso = if horizontal.Magnitude > 0.001
        then horizontal.Unit * configuracao.Impulso
        else Vector3.zero
    local jogador: any = Players:GetPlayerFromCharacter(modelo)
        or (if bonecosRegistrados[modelo] then modelo else nil)
    if not modelo:GetAttribute("Ragdoll") and not (jogador and jogador:GetAttribute("Ragdoll")) then
        if jogador then
            self:AplicarRagdoll(jogador, impulso, nil, configuracao.DuracaoRagdoll)
        else
            EnemyService:SuspenderHabilidade(modelo)
            ServicoRagdoll.Ativar(modelo, configuracao.DuracaoRagdoll)
            ServicoImpulso.Aplicar(modelo, impulso)
        end
    else
        ServicoImpulso.Aplicar(modelo, impulso)
    end
end

function CombatService:PodeTrocarArma(jogador: Player): boolean
    local podeAgir = self:PodeAgir(jogador, true)
    local estado = obterEstadoCombate(jogador)
    return podeAgir
        and os.clock() >= estado.ActionEndsAt
        and not estado.Ragdoll
        and not estado.Atordoado
        and not jogador:GetAttribute("AgarradoElemental")
        and not jogador:GetAttribute("CarryingVulnerableCargo")
        and not jogador:GetAttribute("RecuperandoAtaque")
        and not jogador:GetAttribute("RecuperandoCombo")
end

-- Reúne inimigos e jogadores vivos dentro do alcance, cone frontal e linha de visão do atacante.
-- PvP é excluído dentro de zonas seguras, e o resultado é ordenado pela distância para priorizar o alvo mais próximo.
function CombatService:EncontrarAlvos(
    player: Player,
    range: number,
    forward: Vector3,
    minimumDot: number,
    diagnostico: string?
): {
    {
        Kind: string,
        Model: Model,
        Player: Player?,
        Distance: number,
    }
}
    local targets = {}
    local character, _, root = obterPartesPersonagem(player)
    if not character or not root then
        return targets
    end
    -- Consultas de cone permanecem somente para habilidades que as utilizam.
    for _, instance in CollectionService:GetTagged("Enemy") do
        if instance:IsA("Model") then
            local targetRoot = obterRaizModelo(instance)
            local humanoid = instance:FindFirstChildOfClass("Humanoid")
            if
                targetRoot
                and humanoid
                and humanoid.Health > 0
                and CombatMath.estaDentroCone(
                    root.Position,
                    forward,
                    targetRoot.Position,
                    range,
                    minimumDot
                )
                and possuiLinhaVisao(character, instance, root.Position, targetRoot.Position)
            then
                table.insert(targets, {
                    Kind = "Enemy",
                    Model = instance,
                    Player = nil,
                    Distance = (targetRoot.Position - root.Position).Magnitude,
                })
            end
        end
    end
    for _, other in Players:GetPlayers() do
        if other ~= player then
            local otherCharacter, otherHumanoid, otherRoot = obterPartesPersonagem(other)
            if
                otherCharacter
                and otherHumanoid
                and otherHumanoid.Health > 0
                and otherRoot
                and not WorldService:EstaEmZonaSegura(character)
                and not WorldService:EstaEmZonaSegura(otherCharacter)
                and CombatMath.estaDentroCone(
                    root.Position,
                    forward,
                    otherRoot.Position,
                    range,
                    minimumDot
                )
                and possuiLinhaVisao(character, otherCharacter, root.Position, otherRoot.Position)
            then
                table.insert(targets, {
                    Kind = "Player",
                    Model = otherCharacter,
                    Player = other,
                    Distance = (otherRoot.Position - root.Position).Magnitude,
                })
            end
        end
    end
    for modelo in bonecosRegistrados do
        local alvoRaiz = obterRaizModelo(modelo)
        local humanoide = modelo:FindFirstChildOfClass("Humanoid")
        if
            modelo ~= character
            and modelo.Parent
            and alvoRaiz
            and humanoide
            and humanoide.Health > 0
            and CombatMath.estaDentroCone(
                root.Position,
                forward,
                alvoRaiz.Position,
                range,
                minimumDot
            )
            and possuiLinhaVisao(character, modelo, root.Position, alvoRaiz.Position)
        then
            table.insert(targets, {
                Kind = "Treino",
                Model = modelo,
                Player = nil,
                Distance = (alvoRaiz.Position - root.Position).Magnitude,
            })
        end
    end
    table.sort(targets, function(a, b)
        return a.Distance < b.Distance
    end)
    return targets
end

-- Consulta exclusivamente o relógio e o estado mantidos pelo servidor para saber se o jogador está dentro da janela de i-frames.
function CombatService:EstaInvulneravel(player: Player): boolean
    local state = combatStates[player]
    return state ~= nil
        and CombatRules.estaInvulneravel(
            os.clock(),
            state.InvulnerableStartsAt,
            state.InvulnerableEndsAt
        )
end

-- Valida e inicia no servidor o próximo golpe permitido da arma equipada, bloqueando ações até o fim da animação lógica.
-- O dano é aplicado no instante de impacto da definição somente se jogador, equipamento e geração da ação continuarem válidos.
function CombatService:TentarAtaqueBasico(
    player: any,
    direction: any,
    solicitacao: number?
): boolean
    local boneco = typeof(player) == "Instance" and player:IsA("Model")
    if boneco and not bonecosRegistrados[player] then
        return false
    end
    local personagemAtaque = obterPartesPersonagem(player)
    if not direcaoValida(direction) then
        return false
    end
    local canAct = self:PodeAgir(player)
    local now = os.clock()
    local weaponDefinition = (
        if boneco
            then require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions).ObterPorNivel(1)
            else InventoryService:ObterDefinicaoArmaEquipada(player)
    )
    local state = obterEstadoCombate(player)
    atualizarAcao(player, state, now)
    local ataqueDuranteDash = not boneco and ServicoDash.PermiteAtaque(player, state)
    if
        not canAct
        or player:GetAttribute("RecuperandoCombo")
        or not weaponDefinition
        or (not CombatRules.acaoDisponivel(state.ActionEndsAt, now) and not ataqueDuranteDash)
    then
        return false
    end

    local combo = weaponDefinition.Combo
    local stage = 1
    local hit: Types.WeaponComboHitDefinition
    if combo then
        stage = CombatRules.obterProximaEtapaCombo(
            state.ComboStage,
            state.ComboExpiresAt,
            now,
            #combo.Hits
        )
        hit = combo.Hits[stage]
    else
        hit = {
            Damage = weaponDefinition.Damage,
            Duration = weaponDefinition.Cooldown,
            HitTime = 0,
            Knockback = 0,
        }
    end

    local humanoide = personagemAtaque and personagemAtaque:FindFirstChildOfClass("Humanoid")
    local saltoValido = state.SaltoTerceiro
        and state.SoltouTerceiro
        and humanoide ~= nil
        and humanoide.FloorMaterial == Enum.Material.Air
    local variante = if boneco
        then "Normal"
        else RegrasImpacto.ObterVariante(
            stage,
            state.Espaco,
            player:GetAttribute("AtaqueMantido") == true,
            saltoValido,
            humanoide ~= nil and humanoide.FloorMaterial ~= Enum.Material.Air
        )
    if stage == 3 then
        state.SoltouTerceiro = false
        state.SaltoTerceiro = false
    end
    if stage == 4 then
        state.SaltoTerceiro = false
        state.SoltouTerceiro = false
    end
    if ataqueDuranteDash then
        ServicoDash.RegistrarAtaque(player, state)
    end
    state.Generation += 1
    local generation = state.Generation
    player:SetAttribute("RecuperandoAtaque", false)
    self:AtualizarMovimento(player)
    state.Action = "Attacking"
    state.ActionEndsAt = now + hit.Duration
    state.ComboStage = stage
    state.ComboExpiresAt = state.ActionEndsAt + (if combo then combo.ResetSeconds else 0)
    player:SetAttribute("CombatAction", "Attacking")
    player:SetAttribute("ComboStage", stage)
    player:SetAttribute("VarianteAtaque", variante)
    local lockedDirection = direction.Unit
    if not AnimadorAtaquesServidor.Reproduzir(personagemAtaque :: Model, stage, variante) then
        if personagemAtaque then
            OrientacaoGolpe.Parar(personagemAtaque)
        end
        state.Action = "Idle"
        state.ActionEndsAt = now
        player:SetAttribute("CombatAction", "Idle")
        return false
    end
    local personagemMira = personagemAtaque :: Model
    local ferramentaMira = personagemMira:FindFirstChildOfClass("Tool")

    local function miraValida(): boolean
        local equipada = if boneco
            then weaponDefinition
            else InventoryService:ObterDefinicaoArmaEquipada(player)
        return combatStates[player] == state
            and state.Generation == generation
            and obterPartesPersonagem(player) == personagemMira
            and self:PodeAgir(player)
            and (not ferramentaMira or ferramentaMira.Parent == personagemMira)
            and equipada ~= nil
            and equipada.Id == weaponDefinition.Id
    end

    local function frenteBoneco(): Vector3
        local raiz = obterRaizModelo(personagemMira)
        return if raiz
            then OrientacaoGolpe.ObterFrente(raiz.CFrame.LookVector, lockedDirection)
            else lockedDirection
    end
    local obterFrente = if boneco
        then frenteBoneco
        else ServicoMiraAtaque.Iniciar(
            player,
            personagemMira,
            generation,
            direction,
            math.max(0, hit.HitTime) + ConfiguracaoAtaques.JanelaAcerto,
            miraValida
        )
    RemotoCombate:FireAllClients(
        "EfeitoCombate",
        "Golpe",
        personagemAtaque,
        stage,
        Workspace:GetServerTimeNow(),
        generation
    )
    if not boneco then
        RemotoCombate:FireClient(
            player,
            "AtaqueConfirmado",
            stage,
            variante,
            Workspace:GetServerTimeNow(),
            lockedDirection,
            solicitacao,
            personagemAtaque,
            generation
        )
    end

    local weaponId = weaponDefinition.Id

    task.delay(math.max(0, hit.HitTime), function()
        local currentState = combatStates[player]
        local equipped = (
            if boneco
                then require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions).ObterPorNivel(
                    1
                )
                else InventoryService:ObterDefinicaoArmaEquipada(player)
        )
        local stillAble = self:PodeAgir(player)
        if
            (not boneco and player.Parent ~= Players)
            or currentState ~= state
            or state.Generation ~= generation
            or state.Action ~= "Attacking"
            or not stillAble
            or not equipped
            or equipped.Id ~= weaponId
        then
            ServicoMiraAtaque.Parar(player, generation)
            return
        end
        local personagem = personagemAtaque :: Model

        local function valido(): boolean
            local equipada = (
                if boneco
                    then require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions).ObterPorNivel(
                        1
                    )
                    else InventoryService:ObterDefinicaoArmaEquipada(player)
            )
            return (boneco or player.Parent == Players)
                and obterPartesPersonagem(player) == personagem
                and combatStates[player] == state
                and (not ferramentaMira or ferramentaMira.Parent == personagem)
                and state.Generation == generation
                and self:PodeAgir(player)
                and equipada ~= nil
                and equipada.Id == weaponId
        end
        self:IniciarHitboxJogador(player, false, valido, function(alvo: Model): boolean
            local raizAtual = obterRaizModelo(personagem)
            if not raizAtual then
                return false
            end
            return self:ResolverImpacto(personagem, alvo, {
                Dano = hit.Damage,
                Direcao = obterFrente(),
                Finalizador = stage == 4,
                Variante = variante,
                ataqueRagdoll = variante == "Downslam",
                ignoraBloqueio = variante == "Downslam",
                Alcance = ConfiguracaoAtaques.AlcanceValidacao,
            })
        end, function(acertou: boolean)
            ServicoMiraAtaque.Parar(player, generation)
            if stage == 4 and valido() then
                self:IniciarRecuperacaoCombo(
                    player,
                    personagem,
                    state,
                    generation,
                    acertou,
                    solicitacao
                )
            end
        end, obterFrente)
    end)

    task.delay(hit.Duration, function()
        if stage == 4 then
            return
        end
        if
            combatStates[player] == state
            and state.Generation == generation
            and state.Action == "Attacking"
        then
            local fimDash = if boneco then nil else ServicoDash.ObterFimDash(player, state)
            if fimDash and fimDash > os.clock() then
                state.Action = "Dodging"
                state.ActionEndsAt = fimDash
                player:SetAttribute("CombatAction", "Dodging")
            else
                state.Action = "Idle"
                player:SetAttribute("CombatAction", "Idle")
            end
        end
    end)
    return true
end

-- Entrada interna: nenhum remoto aceita um modelo como identidade do atacante.
function CombatService:TentarAtaqueBoneco(personagem: Model): boolean
    if not bonecosRegistrados[personagem] or personagem.Name ~= "BonecoCombo" then
        return false
    end
    local raiz = obterRaizModelo(personagem)
    if not raiz then
        return false
    end
    return self:TentarAtaqueBasico(personagem, raiz.CFrame.LookVector)
end

-- A mesma caixa acompanha a raiz durante toda a janela; clientes nao informam alvos ou posicoes.
function CombatService:IniciarHitboxJogador(
    jogador: any,
    frontal: boolean,
    estaValido: () -> boolean,
    aoAlvo: (Model) -> boolean,
    aoEncerrar: ((boolean) -> ())?,
    obterFrente: (() -> Vector3)?
): any
    local personagem = obterPartesPersonagem(jogador)
    if not personagem then
        return nil
    end
    local boneco = bonecosRegistrados[personagem] ~= nil
    return ServicoHitboxes.Iniciar(
        personagem,
        {
            Tamanho = if frontal
                then ConfiguracaoAtaques.TamanhoDash
                else ConfiguracaoAtaques.TamanhoBasico,
            Deslocamento = if frontal
                then ConfiguracaoAtaques.DeslocamentoDash
                else ConfiguracaoAtaques.DeslocamentoBasico,
            Duracao = if frontal
                then ConfiguracaoDash.JanelaAcertoFrontal
                else ConfiguracaoAtaques.JanelaAcerto,
            ObterFrente = obterFrente,
        },
        estaValido,
        function(alvo: Model): boolean
            if boneco and not Players:GetPlayerFromCharacter(alvo) then
                return false
            end
            if
                not CollectionService:HasTag(alvo, "Enemy")
                and not bonecosRegistrados[alvo]
                and not Players:GetPlayerFromCharacter(alvo)
            then
                return false
            end
            return aoAlvo(alvo)
        end,
        aoEncerrar
    )
end

-- Contato apenas antecipa a apresentacao; dano exige a janela de impacto separada.
function CombatService:ConsultarContatoDash(jogador: Player): boolean
    local personagem, _, raiz = obterPartesPersonagem(jogador)
    if not personagem or not raiz then
        return false
    end
    local parametros = OverlapParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { personagem }
    local vistos: { [Model]: boolean } = {}
    for _, parte in
        Workspace:GetPartBoundsInBox(
            raiz.CFrame * ConfiguracaoAtaques.DeslocamentoDash,
            ConfiguracaoAtaques.TamanhoDash,
            parametros
        )
    do
        local alvo: Instance? = parte.Parent
        while
            alvo
            and alvo ~= Workspace
            and not (alvo:IsA("Model") and alvo:FindFirstChildOfClass("Humanoid"))
        do
            alvo = alvo.Parent
        end
        if not alvo or not alvo:IsA("Model") or vistos[alvo] then
            continue
        end
        vistos[alvo] = true
        local outro = Players:GetPlayerFromCharacter(alvo)
        local treino = bonecosRegistrados[alvo] ~= nil
        if not outro and not treino and not CollectionService:HasTag(alvo, "Enemy") then
            continue
        end
        local humanoide = alvo:FindFirstChildOfClass("Humanoid")
        local raizAlvo = obterRaizModelo(alvo)
        if
            not humanoide
            or humanoide.Health <= 0
            or not raizAlvo
            or alvo:GetAttribute("Ragdoll")
        then
            continue
        end
        local deslocamento = raizAlvo.Position - raiz.Position
        if deslocamento.Magnitude > 8 or deslocamento:Dot(raiz.CFrame.LookVector) <= 0 then
            continue
        end
        if
            outro
            and (WorldService:EstaEmZonaSegura(personagem) or WorldService:EstaEmZonaSegura(alvo))
        then
            continue
        end
        local estado = if outro then combatStates[outro] else combatStates[alvo]
        if
            estado
            and (
                estado.Ragdoll
                or CombatRules.estaInvulneravel(
                    os.clock(),
                    estado.InvulnerableStartsAt,
                    estado.InvulnerableEndsAt
                )
            )
        then
            continue
        end
        if possuiLinhaVisao(personagem, alvo, raiz.Position, raizAlvo.Position) then
            return true
        end
    end
    return false
end

-- O resultado vem somente da janela de dano do servidor.
function CombatService:IniciarRecuperacaoCombo(
    jogador: any,
    personagem: Model,
    estado: any,
    geracao: number,
    acertou: boolean,
    solicitacao: number?
)
    if
        combatStates[jogador] ~= estado
        or estado.Generation ~= geracao
        or obterPartesPersonagem(jogador) ~= personagem
    then
        return
    end
    local duracao = if acertou
        then ConfiguracaoAtaques.RecuperacaoFinalAcerto
        else ConfiguracaoAtaques.RecuperacaoFinalErro
    local boneco = bonecosRegistrados[personagem] ~= nil
    if not boneco then
        ServicoDash.Liberar(jogador)
    end
    estado.Action = "RecuperandoCombo"
    estado.ActionEndsAt = os.clock() + duracao
    estado.ComboStage = 0
    estado.ComboExpiresAt = 0
    jogador:SetAttribute("CombatAction", "RecuperandoCombo")
    jogador:SetAttribute("ComboStage", 0)
    jogador:SetAttribute("RecuperandoAtaque", false)
    jogador:SetAttribute("RecuperandoCombo", true)
    OrientacaoGolpe.Parar(personagem)
    local raiz = obterRaizModelo(personagem)
    if boneco then
        require(ReplicatedStorage.Shared.Combat.DesaceleracaoCombate).Iniciar(personagem)
    end
    self:AtualizarMovimento(jogador)
    AnimadorAtaquesServidor.Recuperar(personagem, duracao)
    if not boneco then
        RemotoCombate:FireClient(
            jogador,
            "RecuperacaoCombo",
            geracao,
            personagem,
            Workspace:GetServerTimeNow() + duracao,
            solicitacao
        )
    end
    task.delay(duracao, function()
        if
            combatStates[jogador] ~= estado
            or estado.Generation ~= geracao
            or obterPartesPersonagem(jogador) ~= personagem
        then
            return
        end
        jogador:SetAttribute("RecuperandoCombo", false)
        OrientacaoGolpe.Parar(personagem)
        estado.Action = "Idle"
        estado.ActionEndsAt = os.clock()
        jogador:SetAttribute("CombatAction", "Idle")
        self:AtualizarMovimento(jogador)
    end)
end

-- Encaminha o dash ao servico autoritativo, reutilizando o estado de combate do jogador.
function CombatService:TentarEsquiva(
    jogador: Player,
    direcao: any,
    modalidade: any,
    solicitacao: number?
): boolean
    if jogador:GetAttribute("InventarioAberto") then
        return false
    end
    local estado = obterEstadoCombate(jogador)
    atualizarAcao(jogador, estado, os.clock())
    if estado.Ragdoll then
        local personagem, humanoide, raiz = obterPartesPersonagem(jogador)
        local agora = Workspace:GetServerTimeNow()
        if
            not personagem
            or not humanoide
            or humanoide.Health <= 0
            or not raiz
            or raiz.Anchored
            or personagem:GetAttribute("AgarradoElemental")
            or jogador:GetAttribute("CarryingVulnerableCargo")
            or agora < (recargasEvasivo[jogador] or 0)
            or not RegrasDash.ObterDirecaoHorizontal(direcao)
            or not RegrasDash.PermiteEvasivo(modalidade)
            or not raiz:CanSetNetworkOwnership()
        then
            return false
        end
        local duracaoRestante = math.max(0.1, estado.RagdollAte - os.clock())
        ServicoRagdoll.Restaurar(personagem)
        estado.Ragdoll = false
        estado.RagdollAte = 0
        estado.Action = "Idle"
        estado.ActionEndsAt = 0
        jogador:SetAttribute("Ragdoll", false)
        jogador:SetAttribute("CombatAction", "Idle")
        self:AtualizarMovimento(jogador)
        local aceito = ServicoDash.Tentar(jogador, direcao, modalidade, estado, function()
            return combatStates[jogador] == estado
        end, solicitacao, true)
        if not aceito then
            self:AplicarRagdoll(jogador, Vector3.zero, nil, duracaoRestante)
            return false
        end
        recargasEvasivo[jogador] = agora + ConfiguracaoDash.RecargaEvasivo
        jogador:SetAttribute("EvasivoDisponivelEm", recargasEvasivo[jogador])
        return true
    end
    return ServicoDash.Tentar(jogador, direcao, modalidade, estado, function()
        return combatStates[jogador] == estado
    end, solicitacao)
end

function CombatService:TentarImpactoArcano(player: Player, direction: any): boolean
    if not direcaoValida(direction) then
        return false
    end
    local canAct = self:PodeAgir(player)
    local now = os.clock()
    if
        not canAct
        or not InventoryService:ObterArmaEquipada(player)
        or not Cooldown.estaDisponivel(lastAbility[player], now, CombatConfig.ArcaneCooldown)
    then
        if canAct and not InventoryService:ObterArmaEquipada(player) then
            Notify:FireClient(
                player,
                { Kind = "Error", Text = "Equipe uma espada para usar habilidades." }
            )
        end
        return false
    end
    lastAbility[player] = now
    player:SetAttribute(
        "ImpactoArcanoDisponivelEm",
        Workspace:GetServerTimeNow() + CombatConfig.ArcaneCooldown
    )
    for _, target in
        self:EncontrarAlvos(
            player,
            CombatConfig.ArcaneRange,
            direction.Unit,
            CombatConfig.ArcaneMinimumDot
        )
    do
        self:ResolverImpacto(player.Character :: Model, target.Model, {
            Dano = CombatConfig.ArcaneDamage,
            Direcao = direction.Unit,
            Alcance = CombatConfig.ArcaneRange,
            Basico = false,
        })
    end
    Notify:FireClient(player, { Kind = "Ability", Text = "Impacto Arcano!" })
    return true
end

-- Remove todos os estados temporários e registros de cooldown associados ao jogador que está deixando a sessão.
function CombatService:LiberarJogador(player: Player)
    HabilidadesEspadas.Encerrar(player, true)
    ServicoParry.LiberarJogador(player)
    ServicoMiraAtaque.Parar(player)
    ServicoDash.Liberar(player)
    if player.Character then
        OrientacaoGolpe.Parar(player.Character)
        ServicoRagdoll.Restaurar(player.Character)
    end
    combatStates[player] = nil
    lastAbility[player] = nil
    ultimosRemotos[player] = nil
end

-- Encerra os controladores de movimento e combate mantidos pelo serviço.
function CombatService:Parar()
    ServicoMiraAtaque.PararTodos()
    ServicoDash.Parar()
    for personagem in bonecosRegistrados do
        self:LiberarBonecoTreino(personagem)
    end
end

function CombatService:DefinirBloqueio(jogador: any, mantido: any)
    if
        typeof(jogador) == "Instance"
        and jogador:IsA("Model")
        and not bonecosRegistrados[jogador]
    then
        return
    end
    if typeof(mantido) ~= "boolean" then
        return
    end
    local estado = obterEstadoCombate(jogador)
    if not mantido then
        estado.BloqueioInterrompido = false
        jogador:SetAttribute("Bloqueando", false)
        jogador:SetAttribute("InicioDefesaServidor", nil)
        if estado.Action == "Bloqueando" then
            estado.Action = "Idle"
            estado.ActionEndsAt = os.clock()
            jogador:SetAttribute("CombatAction", "Idle")
        end
        local personagem = obterPartesPersonagem(jogador)
        if personagem then
            AnimadorEstadosCombate.Parar(personagem, "Bloqueio")
        end
        self:AtualizarMovimento(jogador)
        return
    end
    if
        jogador:GetAttribute("RecuperandoCombo")
        or estado.BloqueioInterrompido
        or not self:PodeAgir(jogador)
        or estado.Action ~= "Idle"
    then
        return
    end
    local personagem, humanoide = obterPartesPersonagem(jogador)
    if not personagem or not humanoide or humanoide.Sit then
        return
    end
    local carga = if typeof(jogador) == "Instance" and jogador:IsA("Model")
        then nil
        else InventoryService:ObterCargaEquipada(jogador)
    if carga and carga:GetAttribute("CargoKind") == "Chest" then
        humanoide:UnequipTools()
    end
    estado.Action = "Bloqueando"
    estado.ActionEndsAt = math.huge
    jogador:SetAttribute("InicioDefesaServidor", os.clock())
    jogador:SetAttribute("CombatAction", "Bloqueando")
    jogador:SetAttribute("Bloqueando", true)
    jogador:SetAttribute("AtaqueMantido", false)
    AnimadorEstadosCombate.Reproduzir(personagem, "Bloqueio")
    self:AtualizarMovimento(jogador)
end

function CombatService:InterromperJogador(jogador: any)
    local personagemHabilidade = obterPartesPersonagem(jogador)
    if personagemHabilidade then
        HabilidadesEspadas.Interromper(personagemHabilidade)
    end
    if jogador:GetAttribute("InventarioAberto") then
        require(script.Parent.ServicoApresentacaoInventario).Encerrar(jogador, true)
    end
    ServicoMiraAtaque.Parar(jogador)
    local estado = obterEstadoCombate(jogador)
    jogador:SetAttribute("RecuperandoAtaque", false)
    jogador:SetAttribute("RecuperandoCombo", false)
    jogador:SetAttribute("GiroRecuperacaoDash", false)
    estado.Generation += 1
    estado.BloqueioInterrompido = estado.BloqueioInterrompido
        or jogador:GetAttribute("Bloqueando") == true
    local personagem = obterPartesPersonagem(jogador)
    if not (typeof(jogador) == "Instance" and jogador:IsA("Model")) and personagem then
        RemotoCombate:FireClient(jogador, "AtaqueInterrompido", personagem, estado.Generation)
    end
    if personagem then
        AnimadorAtaquesServidor.Parar(personagem)
        OrientacaoGolpe.Parar(personagem)
        local humanoide = personagem:FindFirstChildOfClass("Humanoid")
        local animador = if humanoide then humanoide:FindFirstChildOfClass("Animator") else nil
        if animador then
            for _, trilha in animador:GetPlayingAnimationTracks() do
                if trilha.Priority.Value >= Enum.AnimationPriority.Action2.Value then
                    trilha:Stop(0.04)
                end
            end
        end
    end
    jogador:SetAttribute("Bloqueando", false)
    jogador:SetAttribute("AtaqueMantido", false)
    if not (typeof(jogador) == "Instance" and jogador:IsA("Model")) then
        ServicoDash.Liberar(jogador)
    end
    if personagem then
        AnimadorEstadosCombate.Parar(personagem)
    end
end

function CombatService:Atordoar(jogador: any, duracao: number)
    local modeloHabilidade = obterPartesPersonagem(jogador)
    if modeloHabilidade and HabilidadesEspadas.ResisteInterrupcao(modeloHabilidade) then
        return
    end
    if
        typeof(jogador) == "Instance"
        and jogador:IsA("Model")
        and not bonecosRegistrados[jogador]
    then
        return
    end
    local estado = obterEstadoCombate(jogador)
    local personagem, humanoide, raiz = obterPartesPersonagem(jogador)
    if estado.Ragdoll or not personagem or not humanoide or humanoide.Health <= 0 then
        return
    end
    self:InterromperJogador(jogador)
    estado.AtordoadoAte = math.max(estado.AtordoadoAte, os.clock() + duracao)
    estado.Atordoado = true
    estado.Action = "Atordoado"
    estado.ActionEndsAt = estado.AtordoadoAte
    jogador:SetAttribute("Atordoado", true)
    jogador:SetAttribute("CombatAction", "Atordoado")
    if bonecosRegistrados[personagem] then
        require(ReplicatedStorage.Shared.Combat.DesaceleracaoCombate).Iniciar(personagem)
    end
    AnimadorEstadosCombate.Reproduzir(personagem, "Atordoado", duracao)
    self:AtualizarMovimento(jogador)
    local prazo = estado.AtordoadoAte
    task.delay(math.max(0, prazo - os.clock()), function()
        if
            combatStates[jogador] ~= estado
            or obterPartesPersonagem(jogador) ~= personagem
            or estado.Ragdoll
            or estado.AtordoadoAte ~= prazo
        then
            return
        end
        jogador:SetAttribute("Atordoado", false)
        estado.Atordoado = false
        if humanoide.Health > 0 then
            estado.Action = "Idle"
            estado.ActionEndsAt = os.clock()
            jogador:SetAttribute("CombatAction", "Idle")
            self:AtualizarMovimento(jogador)
        end
    end)
end

function CombatService:AplicarRagdoll(
    jogador: any,
    impulso: Vector3,
    perfil: string?,
    duracao: number?
)
    if
        typeof(jogador) == "Instance"
        and jogador:IsA("Model")
        and not bonecosRegistrados[jogador]
    then
        return
    end
    local estado = obterEstadoCombate(jogador)
    local personagem, humanoide, raiz = obterPartesPersonagem(jogador)
    if not personagem or not humanoide or humanoide.Health <= 0 or not raiz then
        return
    end
    local iniciou = not estado.Ragdoll
    self:InterromperJogador(jogador)
    local duracaoRagdoll = duracao or ConfiguracaoImpactos.DuracaoRagdoll
    estado.Ragdoll = true
    estado.RagdollAte = math.max(estado.RagdollAte, os.clock() + duracaoRagdoll)
    estado.Atordoado = false
    estado.Action = "Ragdoll"
    estado.ActionEndsAt = estado.RagdollAte
    jogador:SetAttribute("Atordoado", false)
    jogador:SetAttribute("Ragdoll", true)
    jogador:SetAttribute("CorridaSolicitada", false)
    jogador:SetAttribute("CombatAction", "Ragdoll")
    if iniciou and jogador:GetAttribute("CarryingVulnerableCargo") == true then
        ServicoCargas:Soltar(jogador, raiz.Position)
    end
    ServicoRagdoll.Ativar(personagem, duracaoRagdoll, function()
        if combatStates[jogador] ~= estado or obterPartesPersonagem(jogador) ~= personagem then
            return
        end
        estado.Ragdoll = false
        jogador:SetAttribute("Ragdoll", false)
        if humanoide.Health > 0 then
            estado.Action = "Idle"
            estado.ActionEndsAt = os.clock()
            jogador:SetAttribute("CombatAction", "Idle")
            self:AtualizarMovimento(jogador)
        end
    end)
    ServicoImpulso.Aplicar(personagem, impulso, perfil)
    self:AtualizarMovimento(jogador)
end

-- Entrada unica de dano. Os parametros sao construidos pelo servidor, nunca pelo remoto.
function CombatService:TentarAgarrarElemental(atacante: Model, alvo: Model): any
    local jogador = Players:GetPlayerFromCharacter(alvo)
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local raiz = obterRaizModelo(alvo)
    local origem = obterRaizModelo(atacante)
    if
        not jogador
        or not humanoide
        or humanoide.Health <= 0
        or not raiz
        or not origem
        or capturasElemental[alvo]
        or WorldService:EstaEmZonaSegura(alvo)
        or not possuiLinhaVisao(atacante, alvo, origem.Position, raiz.Position)
    then
        return { Resultado = "Rejeitado", Dano = 0 }
    end
    local diferenca = raiz.Position - origem.Position
    if
        Vector3.new(diferenca.X, 0, diferenca.Z).Magnitude
            > ConfiguracaoElemental.Agarrar.AlcanceCaptura + ConfiguracaoElemental.Agarrar.ToleranciaCaptura
        or math.abs(diferenca.Y) > 8
    then
        return { Resultado = "Rejeitado", Dano = 0 }
    end
    local estado = obterEstadoCombate(jogador)
    if
        CombatRules.estaInvulneravel(
            os.clock(),
            estado.InvulnerableStartsAt,
            estado.InvulnerableEndsAt
        )
    then
        return { Resultado = "Esquiva", Dano = 0 }
    end
    if
        jogador:GetAttribute("Bloqueando")
        and RegrasImpacto.Bloqueia(raiz.CFrame.LookVector, raiz.Position, origem.Position)
    then
        AnimadorEstadosCombate.Reproduzir(alvo, "ReacaoBloqueio", 0.22)
        RemotoCombate:FireAllClients(
            "EfeitoCombate",
            "Bloqueio",
            alvo,
            nil,
            Workspace:GetServerTimeNow()
        )
        return { Resultado = "Bloqueio", Dano = 0 }
    end
    self:AplicarRagdoll(jogador, Vector3.zero, nil, 5)
    if not estado.Ragdoll then
        return { Resultado = "Rejeitado", Dano = 0 }
    end
    capturasElemental[alvo] = atacante
    alvo:SetAttribute("AgarradoElemental", true)
    jogador:SetAttribute("AgarradoElemental", true)
    return { Resultado = "Acerto", Dano = 0 }
end

function CombatService:LiberarAgarradoElemental(atacante: Model, alvo: Model)
    if capturasElemental[alvo] ~= atacante then
        return
    end
    capturasElemental[alvo] = nil
    alvo:SetAttribute("AgarradoElemental", false)
    local jogador = Players:GetPlayerFromCharacter(alvo)
    if jogador then
        jogador:SetAttribute("AgarradoElemental", false)
    end
end

function CombatService:ResolverImpactoBase(atacante: Model, alvo: Model, impacto: any): boolean
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local raiz = obterRaizModelo(alvo)
    local origem = obterRaizModelo(atacante)
    if not humanoide or humanoide.Health <= 0 or not raiz or not origem or atacante == alvo then
        return false
    end
    if
        typeof(impacto.Dano) ~= "number"
        or impacto.Dano <= 0
        or impacto.Dano ~= impacto.Dano
        or impacto.Dano == math.huge
    then
        return false
    end
    local pontoOrigem = if typeof(impacto.OrigemHabilidade) == "Vector3"
        then impacto.OrigemHabilidade
        else origem.Position
    if
        (raiz.Position - pontoOrigem).Magnitude > (impacto.Alcance or 12)
        or not possuiLinhaVisao(atacante, alvo, pontoOrigem, raiz.Position)
    then
        return false
    end
    local jogador: any = Players:GetPlayerFromCharacter(alvo)
    local treino = bonecosRegistrados[alvo] ~= nil
    if treino then
        jogador = alvo
    end
    local autor = Players:GetPlayerFromCharacter(atacante)
    local direcaoImpacto =
        Vector3.new(raiz.Position.X - origem.Position.X, 0, raiz.Position.Z - origem.Position.Z)
    direcaoImpacto = if direcaoImpacto.Magnitude > 0.001
        then direcaoImpacto.Unit
        else origem.CFrame.LookVector
    if jogador then
        if
            not treino
            and not bonecosRegistrados[atacante]
            and (
                WorldService:EstaEmZonaSegura(alvo)
                or (autor and WorldService:EstaEmZonaSegura(atacante))
            )
        then
            return false
        end
        local estado = obterEstadoCombate(jogador)
        if
            not RegrasImpacto.PodeAtingir(
                estado.Ragdoll,
                impacto.ataqueRagdoll == true,
                CombatRules.estaInvulneravel(
                    os.clock(),
                    estado.InvulnerableStartsAt,
                    estado.InvulnerableEndsAt
                )
            )
        then
            return false
        end
        if
            jogador:GetAttribute("Bloqueando")
            and not impacto.ignoraBloqueio
            and RegrasImpacto.Bloqueia(raiz.CFrame.LookVector, raiz.Position, pontoOrigem)
        then
            AnimadorEstadosCombate.Reproduzir(alvo, "ReacaoBloqueio", 0.22)
            RemotoCombate:FireAllClients(
                "EfeitoCombate",
                "Bloqueio",
                alvo,
                nil,
                Workspace:GetServerTimeNow()
            )
            return false
        end
        if impacto.QuebraBloqueio and jogador:GetAttribute("Bloqueando") then
            self:InterromperJogador(jogador)
        end
        local vidaAnterior = humanoide.Health
        humanoide:TakeDamage(impacto.Dano)
        if humanoide.Health >= vidaAnterior then
            return false
        end
        RegistroInventario.RegistrarConfronto(atacante, alvo, vidaAnterior - humanoide.Health)
        HabilidadesEspadas.AoReceberDano(alvo, impacto)
        if not treino then
            local agora = Workspace:GetServerTimeNow()
            local prazo = math.max(
                agora,
                (recargasEvasivo[jogador] or 0) - ConfiguracaoDash.ReducaoEvasivoPorDano
            )
            recargasEvasivo[jogador] = prazo
            jogador:SetAttribute("EvasivoDisponivelEm", prazo)
        end
        if humanoide.Health > 0 then
            if impacto.Finalizador then
                self:AplicarRagdoll(
                    jogador,
                    RegrasImpacto.ObterImpulso(impacto.Variante or "Normal", direcaoImpacto),
                    impacto.Variante or "Normal"
                )
            elseif impacto.Basico ~= false and not HabilidadesEspadas.ResisteInterrupcao(alvo) then
                local duracao = ConfiguracaoImpactos.DuracaoStun
                if
                    atacante:GetAttribute("IAElemental") == true
                    and impacto.GolpeElemental == "m3"
                then
                    duracao = ConfiguracaoElemental.Combo[3].DuracaoStun
                end
                self:Atordoar(jogador, duracao)
            end
        end
    else
        if not autor or not CollectionService:HasTag(alvo, "Enemy") then
            return false
        end
        if
            not RegrasImpacto.PodeAtingir(
                alvo:GetAttribute("Ragdoll") == true,
                impacto.ataqueRagdoll == true,
                false
            )
        then
            return false
        end
        if
            not EnemyService:AplicarDano(alvo, impacto.Dano, autor, {
                Direction = direcaoImpacto,
                Knockback = 0,
                ReacaoForte = impacto.Finalizador == true,
                Variante = if impacto.Finalizador then (impacto.Variante or "Normal") else nil,
                SemReacaoLeve = impacto.SemReacaoLeve == true,
            })
        then
            return false
        end
        HabilidadesEspadas.AoReceberDano(alvo, impacto)
    end
    RemotoCombate:FireAllClients(
        "EfeitoAcerto",
        alvo,
        atacante,
        impacto.Finalizador == true,
        impacto.Variante,
        Workspace:GetServerTimeNow(),
        if impacto.Basico == false and not impacto.Habilidade then "Arcano" else "Espada"
    )
    return true
end

-- O adaptador booleano permanece compatível com ataques e habilidades existentes.
function CombatService:ResolverImpactoDetalhado(atacante: Model, alvo: Model, impacto: any): any
    -- Mantém o caminho anterior intacto para PvP, treino e demais criaturas.
    if
        atacante:GetAttribute("IAElemental") ~= true
        and alvo:GetAttribute("IAElemental") ~= true
    then
        local humanoideAntigo = alvo:FindFirstChildOfClass("Humanoid")
        local vida = if humanoideAntigo then humanoideAntigo.Health else 0
        local acertou = self:ResolverImpactoBase(atacante, alvo, impacto)
        return {
            Resultado = if acertou then "Acerto" else "Rejeitado",
            Dano = if humanoideAntigo then math.max(0, vida - humanoideAntigo.Health) else 0,
        }
    end
    local rejeitado = { Resultado = "Rejeitado", Dano = 0 }
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local raiz = obterRaizModelo(alvo)
    local origem = obterRaizModelo(atacante)
    if
        not humanoide
        or humanoide.Health <= 0
        or not raiz
        or not origem
        or atacante == alvo
        or type(impacto) ~= "table"
        or type(impacto.Dano) ~= "number"
        or impacto.Dano <= 0
        or impacto.Dano ~= impacto.Dano
        or impacto.Dano == math.huge
    then
        return rejeitado
    end
    local pontoOrigem = if typeof(impacto.OrigemHabilidade) == "Vector3"
        then impacto.OrigemHabilidade
        else origem.Position
    if
        (raiz.Position - pontoOrigem).Magnitude > (impacto.Alcance or 12)
        or not possuiLinhaVisao(atacante, alvo, pontoOrigem, raiz.Position)
    then
        return rejeitado
    end
    local jogador = Players:GetPlayerFromCharacter(alvo)
    local autor = Players:GetPlayerFromCharacter(atacante)
    if
        not bonecosRegistrados[atacante]
        and (
            WorldService:EstaEmZonaSegura(alvo)
            or (autor and WorldService:EstaEmZonaSegura(atacante))
        )
    then
        return rejeitado
    end
    if jogador then
        local estado = obterEstadoCombate(jogador)
        if
            CombatRules.estaInvulneravel(
                os.clock(),
                estado.InvulnerableStartsAt,
                estado.InvulnerableEndsAt
            )
        then
            return { Resultado = "Esquiva", Dano = 0 }
        end
        if not RegrasImpacto.PodeAtingir(estado.Ragdoll, impacto.ataqueRagdoll == true, false) then
            return rejeitado
        end
        local frontal = RegrasImpacto.Bloqueia(raiz.CFrame.LookVector, raiz.Position, pontoOrigem)
        if
            atacante:GetAttribute("IAElemental") == true
            and impacto.ParryPermitido == true
            and impacto.Combo == atacante:GetAttribute("ComboElemental")
            and RegrasElemental.ParryValido(
                jogador:GetAttribute("InicioDefesaServidor"),
                os.clock(),
                jogador:GetAttribute("Bloqueando") == true,
                frontal
            )
        then
            ServicoParry.Registrar(jogador, atacante, impacto.Combo, os.clock())
            RemotoCombate:FireAllClients(
                "EfeitoElemental",
                "Parry",
                atacante,
                alvo,
                Workspace:GetServerTimeNow()
            )
            return { Resultado = "Parry", Dano = 0 }
        end
        if jogador:GetAttribute("Bloqueando") and frontal and not impacto.ignoraBloqueio then
            self:ResolverImpactoBase(atacante, alvo, impacto)
            return { Resultado = "Bloqueio", Dano = 0 }
        end
    elseif alvo:GetAttribute("IAElemental") == true then
        local invulneravel = alvo:GetAttribute("EsquivaElementalAte")
        local inicioEsquiva = alvo:GetAttribute("InicioEsquivaElemental")
        if
            invulneravel
            and inicioEsquiva
            and os.clock() >= inicioEsquiva
            and os.clock() < invulneravel
        then
            return { Resultado = "Esquiva", Dano = 0 }
        end
        if
            alvo:GetAttribute("Bloqueando")
            and not impacto.ignoraBloqueio
            and RegrasImpacto.Bloqueia(raiz.CFrame.LookVector, raiz.Position, pontoOrigem)
        then
            RemotoCombate:FireAllClients(
                "EfeitoCombate",
                "Bloqueio",
                alvo,
                nil,
                Workspace:GetServerTimeNow()
            )
            return { Resultado = "Bloqueio", Dano = 0 }
        end
    end
    local aplicado = table.clone(impacto)
    if autor and alvo:GetAttribute("IAElemental") == true then
        aplicado.Dano *= 1 + ServicoParry.Obter(autor, alvo, os.clock())
    end
    if jogador and impacto.QuebraBloqueio and jogador:GetAttribute("Bloqueando") then
        self:InterromperJogador(jogador)
    end
    local vidaAnterior = humanoide.Health
    local acertou = self:ResolverImpactoBase(atacante, alvo, aplicado)
    local dano = math.max(0, vidaAnterior - humanoide.Health)
    if acertou and dano > 0 and autor and alvo:GetAttribute("IAElemental") == true then
        ServicoParry.Consumir(autor, alvo)
    end
    return { Resultado = if acertou and dano > 0 then "Acerto" else "Rejeitado", Dano = dano }
end

function CombatService:ResolverImpacto(atacante: Model, alvo: Model, impacto: any): boolean
    return self:ResolverImpactoDetalhado(atacante, alvo, impacto).Resultado == "Acerto"
end

function CombatService:ObterAlvoContato(jogador: Player, origem: Vector3, destino: Vector3): any
    local personagem = jogador.Character
    if not personagem then
        return nil
    end
    local deslocamento = destino - origem
    local tamanho = deslocamento.Magnitude
    local alvos = self:EncontrarAlvos(
        jogador,
        math.max(6, tamanho + 4),
        if tamanho > 0.001 then deslocamento.Unit else personagem:GetPivot().LookVector,
        -0.2
    )
    local melhor = nil
    local menor = math.huge
    for _, alvo in alvos do
        local raiz = obterRaizModelo(alvo.Model)
        if raiz then
            local progresso = if tamanho > 0.001
                then math.clamp(
                    (raiz.Position - origem):Dot(deslocamento) / (tamanho * tamanho),
                    0,
                    1
                )
                else 0
            local distancia = (raiz.Position - (origem + deslocamento * progresso)).Magnitude
            local entidade: any = alvo.Player
                or (if bonecosRegistrados[alvo.Model] then alvo.Model else nil)
            local estado = if entidade then obterEstadoCombate(entidade) else nil
            local elegivel = not estado
                or RegrasImpacto.PodeAtingir(
                    estado.Ragdoll,
                    false,
                    CombatRules.estaInvulneravel(
                        os.clock(),
                        estado.InvulnerableStartsAt,
                        estado.InvulnerableEndsAt
                    )
                )
            if elegivel and distancia <= 4 and progresso < menor then
                menor = progresso
                melhor = alvo
            end
        end
    end
    return melhor
end

-- Somente o servico de treino registra modelos; tags/atributos isolados nao autorizam dano.
function CombatService:RegistrarBonecoTreino(personagem: Model)
    if bonecosRegistrados[personagem] then
        return
    end
    assert(
        personagem:FindFirstChildOfClass("Humanoid") and obterRaizModelo(personagem),
        "Boneco R6 incompleto"
    )
    combatStates[personagem] = criarEstadoCombate()
    local conexoes: { RBXScriptConnection } = {}
    bonecosRegistrados[personagem] = conexoes
    CollectionService:AddTag(personagem, "BonecoTreino")
    for _, atributo in
        {
            "Ragdoll",
            "Atordoado",
            "Bloqueando",
            "Correndo",
            "CorridaSolicitada",
            "AtaqueMantido",
            "RecoverySlow",
        }
    do
        personagem:SetAttribute(atributo, false)
    end
    personagem:SetAttribute("CombatAction", "Idle")
    personagem:SetAttribute("ComboStage", 0)
    for _, atributo in { "Ragdoll", "Atordoado", "Bloqueando", "CombatAction" } do
        table.insert(
            conexoes,
            personagem:GetAttributeChangedSignal(atributo):Connect(function()
                if bonecosRegistrados[personagem] then
                    self:AtualizarMovimento(personagem)
                end
            end)
        )
    end
    self:AtualizarMovimento(personagem)
end

function CombatService:LiberarBonecoTreino(personagem: Model)
    local conexoes = bonecosRegistrados[personagem]
    if not conexoes then
        return
    end
    bonecosRegistrados[personagem] = nil
    combatStates[personagem] = nil
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    CollectionService:RemoveTag(personagem, "BonecoTreino")
    OrientacaoGolpe.Parar(personagem)
    AnimadorEstadosCombate.Parar(personagem)
    AnimadorAtaquesServidor.Parar(personagem)
    ServicoRagdoll.Restaurar(personagem)
end

return CombatService

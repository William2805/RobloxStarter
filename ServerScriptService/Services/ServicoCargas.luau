--!strict

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TreasureEconomy = require(ReplicatedStorage.Shared.Loot.TreasureEconomy)
local Cooldown = require(ReplicatedStorage.Shared.Utils.Cooldown)
local LimitesRemotes = require(ReplicatedStorage.Shared.Config.LimitesRemotes)

local Types = require(ReplicatedStorage.Shared.Types)

local ServicoCargas = {}

type EstadoCarga = {
    Identificador: string,
    Recompensa: string,
    Tipo: Types.CargoKind,
    Nivel: number,
    Raridade: Types.Rarity,
    RendaPorSegundo: number,
    Modelo: Model?,
    Portador: Player?,
    UsuarioPrioritario: number,
    PrioridadeAte: number,
    ColetaLiberadaEm: number,
    Versao: number,
    Reservada: boolean,
}

-- Mantém os campos públicos existentes, sem expor modelo, posse ou temporizadores.
export type CargaTransportada = {
    InstanceId: string,
    Kind: Types.CargoKind,
    RewardId: string,
    Tier: number,
    Rarity: Types.Rarity,
    IncomePerSecond: number,
}

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local Visualizador = require(script.Parent.VisualizadorTesouros)
local Pedestais = require(script.Parent.ServicoPedestais)
local Notify: RemoteEvent
local ultimasInteracoes: { [Player]: number } = {}
local carriedBy: { [Player]: EstadoCarga } = {}
local states: { [string]: EstadoCarga } = {}
local droppedFolder: Folder
local conexoes: { RBXScriptConnection } = {}
local zonas: { [BasePart]: RBXScriptConnection } = {}
local reservasJogadores: { [Player]: boolean } = {}
local ativo = false
local geracao = 0
export type Relogio =
    { Agora: () -> number, Monotono: () -> number, Adiar: (number, () -> ()) -> () }
local relogioPadrao: Relogio = {
    Agora = os.time,
    Monotono = os.clock,
    Adiar = function(segundos, executar)
        task.delay(segundos, executar)
    end,
}
local relogio = relogioPadrao
local obterPartePrimaria = Visualizador.ObterPartePrimaria
local obterModelo = Visualizador.ObterModelo
local configurarFisicaMundo = Visualizador.ConfigurarFisicaMundo
local atualizarAtributosCarga = Visualizador.AtualizarAtributosCarga
local limparAtributosCarga = Visualizador.LimparAtributosCarga

local function jogadorVivo(jogador: Player): boolean
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    return jogador.Parent == Players
        and humanoide ~= nil
        and humanoide.Health > 0
        and not jogador:GetAttribute("Ragdoll")
        and not jogador:GetAttribute("Atordoado")
end

local function executarApresentacao(executar: () -> ())
    local sucesso, erro = pcall(executar)
    if not sucesso then
        warn(`[RUM Cargas] Falha de apresentação: {erro}`)
    end
end

local function estaProximo(player: Player, part: BasePart, distance: number): boolean
    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    return root ~= nil
        and root:IsA("BasePart")
        and (root.Position - part.Position).Magnitude <= distance
end

-- Determina se um ponto do mundo está contido no volume orientado de uma peça.
local function pontoEstaDentroParte(part: BasePart, point: Vector3): boolean
    local localPoint = part.CFrame:PointToObjectSpace(point)
    local half = part.Size * 0.5 + Vector3.new(2, 2, 2)
    return math.abs(localPoint.X) <= half.X
        and math.abs(localPoint.Y) <= half.Y
        and math.abs(localPoint.Z) <= half.Z
end

local function garantirPrompt(state: EstadoCarga)
    local model = state.Modelo
    local primary = if model then obterPartePrimaria(model) else nil
    if not primary then
        return
    end
    local oldPrompt = primary:FindFirstChildOfClass("ProximityPrompt")
    if oldPrompt then
        oldPrompt:Destroy()
    end
    local reward =
        assert(TreasureDefinitions.ObterPorId(state.Recompensa), "recompensa de carga desconhecida")
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = if state.Tipo == "Chest" then "Pegar baú" else "Pegar tesouro"
    prompt.ObjectText = if state.Tipo == "Chest"
        then `Baú Selado • {state.Raridade}`
        else reward.DisplayName
    prompt.MaxActivationDistance = TreasureConfig.PickupRange
    prompt.HoldDuration = 0.15
    prompt.RequiresLineOfSight = false
    prompt.Parent = primary
    prompt.Triggered:Connect(function(player)
        ServicoCargas:TentarColetar(player, state.Identificador)
    end)
end

local function garantirZonaExtracao(): BasePart?
    local world = Workspace:FindFirstChild("RUM_MVP")
    local cave = if world then world:FindFirstChild("CaveSector") else nil
    if not cave or not cave:IsA("Model") then
        return nil
    end
    local existing = cave:FindFirstChild("CaveExtractionZone")
    local zone: BasePart
    if existing and existing:IsA("BasePart") then
        zone = existing
    else
        if existing then
            existing:Destroy()
        end
        zone = Instance.new("Part")
        zone.Name = "CaveExtractionZone"
        zone.Size = Vector3.new(28, 12, 5)
        zone.CFrame = cave:GetPivot() * CFrame.new(0, 5, 18)
        zone.Parent = cave
    end
    zone.Anchored = true
    zone.Transparency = 1
    zone.CanCollide = false
    zone.CanQuery = false
    zone.CanTouch = true
    CollectionService:AddTag(zone, "CaveExtractionZone")
    return zone
end

local function vincularZonaExtracao(zona: BasePart)
    if zonas[zona] then
        return
    end
    zonas[zona] = zona.Touched:Connect(function(parte)
        local personagem = parte:FindFirstAncestorOfClass("Model")
        local jogador = if personagem then Players:GetPlayerFromCharacter(personagem) else nil
        if jogador then
            ServicoCargas:TentarProtegerNaEntrada(jogador, zona)
        end
    end)
end

function ServicoCargas:Inicializar(
    dados: typeof(DataService),
    inventario: typeof(InventoryService),
    pedestais: typeof(Pedestais),
    notificacao: RemoteEvent,
    interacao: RemoteEvent,
    relogioInjetado: Relogio?
)
    self:Parar()
    DataService, InventoryService, Pedestais, Notify = dados, inventario, pedestais, notificacao
    relogio = relogioInjetado or relogioPadrao
    ativo = true
    droppedFolder = Workspace:FindFirstChild("RUM_DroppedTreasures") :: Folder
    if not droppedFolder then
        droppedFolder = Instance.new("Folder")
        droppedFolder.Name, droppedFolder.Parent = "RUM_DroppedTreasures", Workspace
    end
    for _, instancia in CollectionService:GetTagged("CaveExtractionZone") do
        if instancia:IsA("BasePart") then
            vincularZonaExtracao(instancia)
        end
    end
    table.insert(
        conexoes,
        CollectionService:GetInstanceAddedSignal("CaveExtractionZone"):Connect(function(instancia)
            if instancia:IsA("BasePart") then
                vincularZonaExtracao(instancia)
            end
        end)
    )
    table.insert(
        conexoes,
        CollectionService:GetInstanceRemovedSignal("CaveExtractionZone"):Connect(function(instancia)
            if instancia:IsA("BasePart") and zonas[instancia] then
                zonas[instancia]:Disconnect()
                zonas[instancia] = nil
            end
        end)
    )
    table.insert(
        conexoes,
        interacao.OnServerEvent:Connect(function(jogador, acao, alvo)
            if typeof(acao) ~= "string" then
                return
            end
            local agora = relogio.Monotono()
            if
                not Cooldown.estaDisponivel(
                    ultimasInteracoes[jogador],
                    agora,
                    LimitesRemotes.RequestTreasureInteraction
                )
            then
                return
            end
            ultimasInteracoes[jogador] = agora
            -- A distância é validada no servidor em TentarColetar e InteragirComPedestal.
            if acao == "Pickup" and typeof(alvo) == "string" and #alvo <= 64 then
                self:TentarColetar(jogador, alvo)
            elseif acao == "Pedestal" and typeof(alvo) == "Instance" and alvo:IsA("BasePart") then
                Pedestais:InteragirComPedestal(jogador, alvo)
            end
        end)
    )
end

function ServicoCargas:GarantirZonaExtracao(): BasePart?
    return garantirZonaExtracao()
end

function ServicoCargas:CriarBau(
    rewardId: string,
    tier: number,
    position: Vector3,
    priorityPlayer: Player?
): Model
    assert(ativo, "RUM: serviço de cargas não inicializado")
    assert(TreasureDefinitions.ObterPorId(rewardId), `RUM: recompensa desconhecida {rewardId}`)
    local instanceId = HttpService:GenerateGUID(false)
    local state: EstadoCarga = {
        Identificador = instanceId,
        Recompensa = rewardId,
        Tipo = "Chest",
        Nivel = tier,
        Raridade = assert(TreasureDefinitions.ObterPorId(rewardId)).Rarity,
        RendaPorSegundo = TreasureEconomy.sortearRenda(rewardId),
        Modelo = nil,
        Portador = nil,
        UsuarioPrioritario = if priorityPlayer then priorityPlayer.UserId else 0,
        PrioridadeAte = if priorityPlayer
            then relogio.Monotono() + TreasureConfig.ContributorPrioritySeconds
            else 0,
        ColetaLiberadaEm = relogio.Monotono(),
        Versao = 1,
        Reservada = false,
    }
    local model = Visualizador.CriarModeloMundo(state)
    state.Modelo = model
    states[instanceId] = state
    model.Parent = droppedFolder
    model:PivotTo(CFrame.new(position + Vector3.new(0, 2, 0)))
    configurarFisicaMundo(model)
    garantirPrompt(state)
    self:AgendarExpiracao(state, TreasureConfig.SpawnLifetimeSeconds)
    return model
end

-- Programa a remoção de uma carga abandonada e usa Version para ignorar temporizadores pertencentes a estados anteriores.
function ServicoCargas:AgendarExpiracao(state: EstadoCarga, seconds: number)
    state.Versao += 1
    local version = state.Versao
    local ciclo = geracao

    local function expirar()
        if
            ativo
            and ciclo == geracao
            and states[state.Identificador] == state
            and state.Versao == version
            and state.Reservada
        then
            relogio.Adiar(0.25, expirar)
            return
        end
        if
            ativo
            and ciclo == geracao
            and not state.Reservada
            and states[state.Identificador] == state
            and state.Versao == version
            and state.Portador == nil
        then
            states[state.Identificador] = nil
            if state.Modelo then
                state.Modelo:Destroy()
            end
            Notify:FireAllClients({ Kind = "Info", Text = "Uma carga abandonada desapareceu." })
        end
    end
    relogio.Adiar(seconds, expirar)
end

-- Valida existência, capacidade, proximidade, prioridade e bloqueios antes de entregar a carga vulnerável ao jogador.
-- Em sucesso, remove o modelo do mundo e transfere sua posse para os registros autoritativos do serviço.
function ServicoCargas:TentarColetar(player: Player, instanceId: string): (boolean, string?)
    local state = states[instanceId]
    if not ativo or not state or state.Portador or state.Reservada then
        return false, "estado ausente ou carregado"
    end
    if not DataService:ObterPerfil(player) then
        return false, "perfil ausente"
    end
    if
        reservasJogadores[player]
        or carriedBy[player]
        or InventoryService:PossuiCargaVulneravel(player)
    then
        return false, "jogador já possui carga vulnerável"
    end
    if DataService:ObterQuantidadeCargasSeguras(player) >= TreasureConfig.MaxSecuredCargo then
        Notify:FireClient(player, {
            Kind = "Error",
            Text = "Inventário seguro cheio (100/100). Deposite um item antes de explorar.",
        })
        return false, "inventário seguro cheio"
    end
    if not jogadorVivo(player) then
        return false, "jogador derrubado"
    end
    local model = state.Modelo
    local primary = if model then obterPartePrimaria(model) else nil
    if not primary or not estaProximo(player, primary, TreasureConfig.PickupRange + 2) then
        return false, "fora do alcance"
    end
    if relogio.Monotono() < state.ColetaLiberadaEm then
        return false, "coleta bloqueada temporariamente"
    end
    if
        state.UsuarioPrioritario ~= 0
        and relogio.Monotono() < state.PrioridadeAte
        and state.UsuarioPrioritario ~= player.UserId
    then
        Notify:FireClient(
            player,
            { Kind = "Info", Text = "Outro jogador tem prioridade nesta carga." }
        )
        return false, "prioridade de outro jogador"
    end
    local template = obterModelo(state.Tipo, state.Recompensa, state.Raridade)
    if not template then
        return false, "template ausente"
    end
    local reward =
        assert(TreasureDefinitions.ObterPorId(state.Recompensa), "recompensa de carga desconhecida")
    local displayName = if state.Tipo == "Chest"
        then `Baú Vulnerável T{state.Nivel}`
        else reward.DisplayName
    state.Reservada, reservasJogadores[player] = true, true
    local sucesso, tool = pcall(function()
        return InventoryService:EntregarCargaVulneravel(
            player,
            template,
            state.Identificador,
            state.Tipo,
            displayName,
            state.Raridade,
            state.Nivel,
            state.Recompensa,
            state.RendaPorSegundo
        )
    end)
    if
        not sucesso
        or not tool
        or not ativo
        or states[state.Identificador] ~= state
        or not jogadorVivo(player)
    then
        -- A entrega pode ter falhado após criar uma Tool parcial.
        executarApresentacao(function()
            InventoryService:RemoverCargaVulneravel(player)
        end)
        state.Reservada, reservasJogadores[player] = false, nil
        return false, "inventário indisponível"
    end

    if model then
        model:Destroy()
    end
    state.Modelo = nil
    state.Portador = player
    state.Versao += 1
    carriedBy[player] = state
    state.Reservada, reservasJogadores[player] = false, nil
    executarApresentacao(function()
        atualizarAtributosCarga(player, state)
    end)
    Notify:FireClient(
        player,
        { Kind = "Treasure", Text = `Carga {state.Raridade} coletada. Leve-a até a entrada!` }
    )
    return true, nil
end

-- A zona e o personagem são verificados também nas chamadas diretas do servidor.
function ServicoCargas:TentarProtegerNaEntrada(jogador: Player, zona: BasePart): boolean
    local estado = carriedBy[jogador]
    local personagem = jogador.Character
    local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
    if
        not ativo
        or not estado
        or estado.Reservada
        or not jogadorVivo(jogador)
        or not zona:IsDescendantOf(Workspace)
        or not CollectionService:HasTag(zona, "CaveExtractionZone")
        or not raiz
        or not raiz:IsA("BasePart")
        or not pontoEstaDentroParte(zona, raiz.Position)
    then
        return false
    end
    local registro: Types.SecuredCargoRecord = {
        InstanceId = estado.Identificador,
        Kind = estado.Tipo,
        RewardId = estado.Recompensa,
        Tier = estado.Nivel,
        Rarity = estado.Raridade,
        IncomePerSecond = estado.RendaPorSegundo,
        AcquiredAt = relogio.Agora(),
    }
    estado.Reservada = true
    if not DataService:AdicionarCargaSegura(jogador, registro) then
        estado.Reservada = false
        Notify:FireClient(jogador, {
            Kind = "Error",
            Text = "Não foi possível extrair a carga. Confira o espaço no inventário seguro.",
        })
        return false
    end
    -- O perfil já é dono da carga; falhas visuais não podem reativar sua coleta.
    carriedBy[jogador], states[estado.Identificador] = nil, nil
    estado.Versao += 1
    executarApresentacao(function()
        InventoryService:RemoverCargaVulneravel(jogador)
    end)
    executarApresentacao(function()
        limparAtributosCarga(jogador)
    end)
    executarApresentacao(function()
        InventoryService:ReconciliarCargasSeguras(jogador)
    end)
    task.spawn(function()
        DataService:Salvar(jogador, false)
    end)
    executarApresentacao(function()
        Notify:FireClient(
            jogador,
            { Kind = "Treasure", Text = "Baú extraído! Ele agora está seguro no inventário." }
        )
    end)
    return true
end

function ServicoCargas:Soltar(jogador: Player, posicao: Vector3?): boolean
    local estado = carriedBy[jogador]
    if not ativo or not estado or estado.Reservada then
        return false
    end
    local raiz = if jogador.Character
        then jogador.Character:FindFirstChild("HumanoidRootPart")
        else nil
    local destino = posicao
        or (if raiz and raiz:IsA("BasePart") then raiz.Position else Vector3.zero)
    local modelo: Model? = nil
    estado.Reservada = true
    local sucesso, erro = pcall(function()
        local preparado = Visualizador.CriarModeloMundo(estado)
        modelo = preparado
        preparado:PivotTo(CFrame.new(destino + Vector3.new(0, 1.5, 0)))
        configurarFisicaMundo(preparado)
        assert(obterPartePrimaria(preparado), "modelo de carga sem BasePart")
        local candidato = table.clone(estado)
        candidato.Modelo = preparado
        garantirPrompt(candidato)
        preparado.Parent = droppedFolder
    end)
    if not sucesso then
        estado.Reservada = false
        if modelo then
            modelo:Destroy()
        end
        warn(`[RUM Cargas] Queda não preparada: {erro}`)
        return false
    end
    local preparado = assert(modelo)
    estado.Portador, estado.Modelo = nil, preparado
    estado.Reservada = false
    estado.UsuarioPrioritario, estado.PrioridadeAte = 0, 0
    estado.ColetaLiberadaEm = relogio.Monotono() + TreasureConfig.DropPickupLockSeconds
    carriedBy[jogador] = nil
    executarApresentacao(function()
        InventoryService:RemoverCargaVulneravel(jogador)
    end)
    executarApresentacao(function()
        limparAtributosCarga(jogador)
    end)
    self:AgendarExpiracao(estado, TreasureConfig.DropLifetimeSeconds)
    executarApresentacao(function()
        Notify:FireClient(
            jogador,
            { Kind = "Treasure", Text = "Sua carga vulnerável caiu no chão!" }
        )
    end)
    return true
end

function ServicoCargas:ObterCargaTransportada(jogador: Player): CargaTransportada?
    local estado = carriedBy[jogador]
    if not estado then
        return nil
    end
    return {
        InstanceId = estado.Identificador,
        Kind = estado.Tipo,
        RewardId = estado.Recompensa,
        Tier = estado.Nivel,
        Rarity = estado.Raridade,
        IncomePerSecond = estado.RendaPorSegundo,
    }
end

-- Move a mesma recompensa; chamadas repetidas nunca criam uma segunda carga.
-- Uma coleta em andamento deve terminar antes de a sala ser desmontada.
function ServicoCargas:ReposicionarCarga(
    identificador: string,
    posicao: Vector3,
    portadorPreservado: Player?
): (boolean, boolean?)
    local estado = states[identificador]
    if not estado then
        return true
    end -- Ja expirou ou foi extraida: nao recriar.
    if not ativo or estado.Reservada then
        return false
    end
    if estado.Portador then
        if estado.Portador == portadorPreservado then
            return true, true
        end
        return self:Soltar(estado.Portador, posicao)
    end
    if not estado.Modelo or not estado.Modelo.Parent then
        return false
    end
    estado.Modelo:PivotTo(CFrame.new(posicao + Vector3.new(0, 1.5, 0)))
    estado.UsuarioPrioritario, estado.PrioridadeAte = 0, 0
    self:AgendarExpiracao(estado, TreasureConfig.DropLifetimeSeconds)
    return true
end

function ServicoCargas:LiberarJogador(jogador: Player)
    self:Soltar(jogador)
    reservasJogadores[jogador] = nil
    ultimasInteracoes[jogador] = nil
end

function ServicoCargas:Parar()
    ativo = false
    geracao += 1
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    for _, conexao in zonas do
        conexao:Disconnect()
    end
    table.clear(zonas)
    for _, estado in states do
        if estado.Modelo then
            estado.Modelo:Destroy()
        end
        if estado.Portador then
            executarApresentacao(function()
                InventoryService:RemoverCargaVulneravel(estado.Portador :: Player)
            end)
            executarApresentacao(function()
                limparAtributosCarga(estado.Portador :: Player)
            end)
        end
    end
    table.clear(states)
    table.clear(carriedBy)
    table.clear(reservasJogadores)
end

return ServicoCargas

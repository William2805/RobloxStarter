--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local TreasureConfig = require(ReplicatedStorage.Shared.Config.TreasureConfig)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)
local InventoryService = require(script.Parent.InventoryService)
local Visualizador = require(script.Parent.VisualizadorTesouros)

local ServicoPedestais = {}
export type Relogio = { Agora: () -> number, Adiar: (number, () -> ()) -> () }
type Abertura = { Identificador: string }
local relogioPadrao: Relogio = {
    Agora = os.time,
    Adiar = function(segundos, executar)
        task.delay(segundos, executar)
    end,
}
local relogio = relogioPadrao
local notificacao: RemoteEvent
local ativo = false
local aberturas: { [Player]: { [number]: Abertura } } = {}
local vinculos: { [BasePart]: RBXScriptConnection } = {}
local conexoes: { RBXScriptConnection } = {}

local function apresentar(executar: () -> ())
    local sucesso, erro = pcall(executar)
    if not sucesso then
        warn(`[RUM Pedestais] Falha de apresentação: {erro}`)
    end
end

local function salvar(jogador: Player)
    task.spawn(function()
        DataService:Salvar(jogador, false)
    end)
end

function ServicoPedestais:RenderizarPedestal(jogador: Player, indice: number)
    local pedestal = WorldService:ObterPedestal(jogador, indice)
    local perfil: Types.PlayerProfileV4? = DataService:ObterPerfil(jogador)
    if pedestal and perfil then
        local registro = perfil.Pedestals[tostring(indice)]
        apresentar(function()
            Visualizador:RenderizarPedestal(pedestal, registro, relogio.Agora())
        end)
    end
end

-- Cada slot possui um único acompanhamento. A identidade do token invalida
-- callbacks antigos mesmo que o jogador receba novamente o mesmo GUID.
function ServicoPedestais:AgendarAberturaPedestal(
    jogador: Player,
    indice: number,
    identificador: string
)
    local acompanhamentos = aberturas[jogador]
    if not acompanhamentos then
        acompanhamentos = {}
        aberturas[jogador] = acompanhamentos
    end
    local anterior = acompanhamentos[indice]
    if anterior and anterior.Identificador == identificador then
        return
    end
    local abertura: Abertura = { Identificador = identificador }
    acompanhamentos[indice] = abertura

    local function acompanhar()
        if
            not ativo
            or aberturas[jogador] ~= acompanhamentos
            or acompanhamentos[indice] ~= abertura
        then
            return
        end
        local perfil: Types.PlayerProfileV4? = DataService:ObterPerfil(jogador)
        local registro = if perfil then perfil.Pedestals[tostring(indice)] else nil
        if
            jogador.Parent ~= Players
            or not registro
            or registro.InstanceId ~= identificador
            or registro.State ~= "Opening"
        then
            acompanhamentos[indice] = nil
            return
        end
        if registro.OpenCompleteAt <= relogio.Agora() then
            -- A conclusão pertence aos dados, nunca à renderização.
            if DataService:ConcluirAberturaPedestal(jogador, indice, identificador) then
                acompanhamentos[indice] = nil
                self:RenderizarPedestal(jogador, indice)
                salvar(jogador)
                notificacao:FireClient(
                    jogador,
                    { Kind = "Treasure", Text = "Baú aberto! Seu tesouro agora produz renda." }
                )
                return
            end
        end
        local pedestal = WorldService:ObterPedestal(jogador, indice)
        if pedestal then
            apresentar(function()
                Visualizador:AtualizarAbertura(pedestal, registro, relogio.Agora())
            end)
        end
        relogio.Adiar(0.25, acompanhar)
    end
    acompanhar()
end

function ServicoPedestais:InteragirComPedestal(jogador: Player, pedestal: BasePart): boolean
    if
        not ativo
        or jogador.Parent ~= Players
        or jogador:GetAttribute("Ragdoll")
        or jogador:GetAttribute("Atordoado")
        or not pedestal:IsDescendantOf(Workspace)
        or not CollectionService:HasTag(pedestal, "PedestalSlot")
    then
        return false
    end
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
    if
        not humanoide
        or humanoide.Health <= 0
        or not raiz
        or not raiz:IsA("BasePart")
        or (raiz.Position - pedestal.Position).Magnitude > TreasureConfig.DepositRange + 2
    then
        return false
    end
    local indice = pedestal:GetAttribute("SlotIndex")
    local perfil: Types.PlayerProfileV4? = DataService:ObterPerfil(jogador)
    if
        type(indice) ~= "number"
        or indice ~= indice
        or indice % 1 ~= 0
        or not perfil
        or indice < 1
        or indice > perfil.PedestalCapacity
        or WorldService:ObterPedestal(jogador, indice) ~= pedestal
    then
        return false
    end
    local base = WorldService:ObterBase(jogador)
    if
        not base
        or WorldService:ObterProprietario(base) ~= jogador
        or not pedestal:IsDescendantOf(base)
    then
        return false
    end
    local existente = perfil.Pedestals[tostring(indice)]
    if existente then
        local aceito, motivo =
            DataService:RetirarCargaDoPedestal(jogador, indice, existente.InstanceId)
        if not aceito then
            notificacao:FireClient(
                jogador,
                { Kind = "Info", Text = motivo or "Não foi possível retirar o tesouro." }
            )
            return false
        end
        local acompanhamentos = aberturas[jogador]
        if acompanhamentos then
            acompanhamentos[indice] = nil
        end
    else
        local equipada = InventoryService:ObterCargaEquipada(jogador, "Secured")
        if not equipada then
            notificacao:FireClient(
                jogador,
                { Kind = "Info", Text = "Equipe o baú ou tesouro seguro que deseja depositar." }
            )
            return false
        end
        local identificador = equipada:GetAttribute("CargoInstanceId")
        if type(identificador) ~= "string" then
            return false
        end
        local aceito = DataService:DepositarCargaNoPedestal(jogador, indice, identificador)
        if not aceito then
            return false
        end
    end
    -- Falhas de Tools ou modelos não desfazem o commit do perfil.
    apresentar(function()
        InventoryService:ReconciliarCargasSeguras(jogador)
    end)
    self:RenderizarPedestal(jogador, indice)
    local atual = perfil.Pedestals[tostring(indice)]
    if atual and atual.State == "Opening" then
        self:AgendarAberturaPedestal(jogador, indice, atual.InstanceId)
    end
    salvar(jogador)
    notificacao:FireClient(jogador, {
        Kind = "Treasure",
        Text = if existente
            then "Tesouro seguro devolvido à hotbar."
            else "Carga segura depositada no pedestal.",
    })
    return true
end

local function vincular(pedestal: BasePart)
    if vinculos[pedestal] then
        return
    end
    local prompt = pedestal:FindFirstChildOfClass("ProximityPrompt")
        or Instance.new("ProximityPrompt")
    prompt.ActionText, prompt.ObjectText =
        "Usar pedestal", `Pedestal {pedestal:GetAttribute("SlotIndex") or ""}`
    prompt.MaxActivationDistance, prompt.HoldDuration, prompt.RequiresLineOfSight =
        TreasureConfig.DepositRange, 0.2, false
    prompt.Parent = pedestal
    vinculos[pedestal] = prompt.Triggered:Connect(function(jogador)
        ServicoPedestais:InteragirComPedestal(jogador, pedestal)
    end)
end

function ServicoPedestais:Inicializar(
    dados: typeof(DataService),
    mundo: typeof(WorldService),
    inventario: typeof(InventoryService),
    remote: RemoteEvent,
    relogioInjetado: Relogio?
)
    self:Parar()
    DataService, WorldService, InventoryService, notificacao = dados, mundo, inventario, remote
    relogio = relogioInjetado or relogioPadrao
    ativo = true
    for _, instancia in CollectionService:GetTagged("PedestalSlot") do
        if instancia:IsA("BasePart") then
            vincular(instancia)
        end
    end
    table.insert(
        conexoes,
        CollectionService:GetInstanceAddedSignal("PedestalSlot"):Connect(function(instancia)
            if instancia:IsA("BasePart") then
                vincular(instancia)
            end
        end)
    )
    table.insert(
        conexoes,
        CollectionService:GetInstanceRemovedSignal("PedestalSlot"):Connect(function(instancia)
            if instancia:IsA("BasePart") and vinculos[instancia] then
                vinculos[instancia]:Disconnect()
                vinculos[instancia] = nil
            end
        end)
    )
end

function ServicoPedestais:RestaurarPedestais(jogador: Player)
    local perfil: Types.PlayerProfileV4? = DataService:ObterPerfil(jogador)
    if not perfil then
        return
    end
    for indice = 1, perfil.PedestalCapacity do
        self:RenderizarPedestal(jogador, indice)
        local registro = perfil.Pedestals[tostring(indice)]
        if registro and registro.State == "Opening" then
            self:AgendarAberturaPedestal(jogador, indice, registro.InstanceId)
        end
    end
end

function ServicoPedestais:LiberarJogador(jogador: Player)
    aberturas[jogador] = nil
    local base = WorldService:ObterBase(jogador)
    if base then
        for _, instancia in CollectionService:GetTagged("PedestalSlot") do
            if instancia:IsA("BasePart") and instancia:IsDescendantOf(base) then
                apresentar(function()
                    Visualizador:LimparVisualPedestal(instancia)
                end)
            end
        end
    end
end

function ServicoPedestais:Parar()
    ativo = false
    table.clear(aberturas)
    for _, conexao in vinculos do
        conexao:Disconnect()
    end
    table.clear(vinculos)
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
end

return ServicoPedestais

--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Habilita o Shift Lock nativo para os jogadores desta experiencia.
game:GetService("StarterPlayer").EnableMouseLockOption = true

local Cooldown = require(ReplicatedStorage.Shared.Utils.Cooldown)
local DataConfig = require(ReplicatedStorage.Shared.Config.DataConfig)
local LimitesRemotes = require(ReplicatedStorage.Shared.Config.LimitesRemotes)
local ultimosUpgrades: { [Player]: number } = {}

local Services = script.Parent:WaitForChild("Services")
local CombatService = require(Services.CombatService)
local DataService = require(Services.DataService)
local DungeonService = require(Services.DungeonService)
local InventoryService = require(Services.InventoryService)
local InventarioEspadas = require(Services.ServicoInventarioEspadas)
local EnemyService = require(Services.EnemyService)
local IncomeService = require(Services.IncomeService)
local SalvageService = require(Services.SalvageService)
local ServicoCargas = require(Services.ServicoCargas)
local ServicoPedestais = require(Services.ServicoPedestais)
local UpgradeService = require(Services.UpgradeService)
local WorldService = require(Services.WorldService)

-- Reutiliza ou cria um RemoteEvent com o nome solicitado dentro da pasta de comunicação compartilhada.
local function garantirRemote(folder: Folder, name: string): RemoteEvent
    local existing = folder:FindFirstChild(name)
    if existing and existing:IsA("RemoteEvent") then
        return existing
    end
    local remote = Instance.new("RemoteEvent")
    remote.Name = name
    remote.Parent = folder
    return remote
end

local remotes = ReplicatedStorage:FindFirstChild("Remotes") :: Folder
if not remotes then
    remotes = Instance.new("Folder")
    remotes.Name = "Remotes"
    remotes.Parent = ReplicatedStorage
end

local RequestAttack = garantirRemote(remotes, "RequestAttack")
local RequestAbility = garantirRemote(remotes, "RequestAbility")
local RequestTreasureInteraction = garantirRemote(remotes, "RequestTreasureInteraction")
local RequestUpgrade = garantirRemote(remotes, "RequestUpgrade")
local Notify = garantirRemote(remotes, "Notify")
local EstadoSalaChefe = garantirRemote(remotes, "EstadoSalaChefe")
local EstadoInventario = garantirRemote(remotes, "EstadoInventario")

require(Services.ServicoGruposColisao).Inicializar()
DataService:Inicializar()
WorldService:Inicializar()
InventoryService:Inicializar(DataService)
InventarioEspadas.Inicializar(DataService, InventoryService, CombatService, EstadoInventario)
ServicoPedestais:Inicializar(DataService, WorldService, InventoryService, Notify)
ServicoCargas:GarantirZonaExtracao()
ServicoCargas:Inicializar(
    DataService,
    InventoryService,
    ServicoPedestais,
    Notify,
    RequestTreasureInteraction
)
EnemyService:Inicializar(WorldService, ServicoCargas, Notify, function(player: Player): boolean
    return not CombatService:EstaInvulneravel(player)
end)
EnemyService:DefinirResolverImpacto(function(atacante, alvo, impacto)
    return CombatService:ResolverImpacto(atacante, alvo, impacto)
end)
EnemyService:DefinirCombateElemental(
    function(atacante, alvo, impacto)
        return CombatService:ResolverImpactoDetalhado(atacante, alvo, impacto)
    end,
    RequestAbility,
    function(atacante, alvo)
        return CombatService:TentarAgarrarElemental(atacante, alvo)
    end,
    function(atacante, alvo)
        CombatService:LiberarAgarradoElemental(atacante, alvo)
    end
)
CombatService:Inicializar(
    WorldService,
    EnemyService,
    ServicoCargas,
    InventoryService,
    Notify,
    RequestAttack,
    RequestAbility
)
UpgradeService:Inicializar(DataService, WorldService, Notify)
DungeonService:Inicializar(EnemyService, ServicoCargas, CombatService, EstadoSalaChefe)
require(Services.ServicoBonecoTreino).Inicializar(CombatService)
SalvageService:Inicializar(DataService, WorldService, InventoryService, Notify)
IncomeService:Inicializar(DataService)

-- Executa a sequência de entrada do jogador: carrega dados, reserva base e registra combate, inventário e progressão.
-- Se o perfil não puder ser obtido com segurança, remove o jogador antes de inicializar sistemas dependentes.
local function inicializarJogador(player: Player)
    local loaded, errorMessage = DataService:Carregar(player)
    if not loaded then
        player:Kick(
            `Não foi possível carregar seus dados com segurança. Tente novamente. ({errorMessage or "erro"})`
        )
        return
    end
    local base = WorldService:AtribuirBase(player)
    if not base then
        DataService:Liberar(player)
        player:Kick("Todas as 10 bases estão ocupadas neste servidor.")
        return
    end

    CombatService:RegistrarJogador(player)
    InventoryService:RegistrarJogador(player)
    InventarioEspadas.RegistrarJogador(player)

    -- Aguarda a base estar pronta e move cada novo personagem para seu spawn após o respawn.
    local function teletransportar(character: Model)
        task.wait(0.2)
        WorldService:TeletransportarParaBase(player, character)
    end
    player.CharacterAdded:Connect(teletransportar)
    if player.Character then
        task.spawn(teletransportar, player.Character)
    end

    ServicoPedestais:RestaurarPedestais(player)
    UpgradeService:Restaurar(player)
    local offlineEarned = DataService:ObterRendaOffline(player)
    if offlineEarned > 0 then
        task.delay(2, function()
            if player.Parent == Players then
                Notify:FireClient(player, {
                    Kind = "Offline",
                    Text = `Você ganhou {offlineEarned} moedas enquanto estava offline!`,
                    Amount = offlineEarned,
                })
            end
        end)
    end
    Notify:FireClient(
        player,
        { Kind = "Base", Text = `Base {base:GetAttribute("BaseSlotId")} atribuída.` }
    )
end

-- Libera, na ordem apropriada, estados de inimigos, combate, upgrades, tesouros, inventário, base e perfil persistente.
local function removerJogador(player: Player)
    DungeonService:LiberarJogador(player)
    ServicoCargas:LiberarJogador(player)
    EnemyService:LiberarJogador(player)
    ServicoPedestais:LiberarJogador(player)
    UpgradeService:Liberar(player)
    SalvageService:Liberar(player)
    CombatService:LiberarJogador(player)
    InventoryService:LiberarJogador(player)
    InventarioEspadas.LiberarJogador(player)
    ultimosUpgrades[player] = nil
    DataService:Liberar(player)
    WorldService:LiberarBase(player)
end

-- O custo é cobrado no servidor em UpgradeService:TentarComprarOficina (TentarGastar), com checagem de dono, distância e saldo.
RequestUpgrade.OnServerEvent:Connect(function(player, upgradeId)
    if typeof(upgradeId) ~= "string" or upgradeId ~= "Workshop" then
        return
    end
    local agora = os.clock()
    if
        not Cooldown.estaDisponivel(
            ultimosUpgrades[player],
            agora,
            LimitesRemotes.RequestUpgrade
        )
    then
        return
    end
    ultimosUpgrades[player] = agora
    local base = WorldService:ObterBase(player)
    local pad = if base then base:FindFirstChild("WorkshopPad", true) else nil
    if pad and pad:IsA("BasePart") then
        UpgradeService:TentarComprarOficina(player, pad)
    end
end)

Players.PlayerAdded:Connect(function(player)
    task.spawn(inicializarJogador, player)
end)
Players.PlayerRemoving:Connect(removerJogador)
for _, player in Players:GetPlayers() do
    task.spawn(inicializarJogador, player)
end

task.spawn(function()
    while task.wait(60) do
        local jogadores = DataService:ObterJogadoresComPerfis()
        -- Espalha os saves ao longo da janela para evitar rajada no DataStore.
        local passo = DataConfig.AutosaveSpreadSeconds / math.max(1, #jogadores)
        for indice, player in jogadores do
            task.delay((indice - 1) * passo, function()
                -- Perfil retido após falha de save de jogador que saiu: tenta liberar a sessão.
                if player.Parent == nil then
                    DataService:Liberar(player)
                else
                    DataService:Salvar(player, false)
                end
            end)
        end
    end
end)

game:BindToClose(function()
    IncomeService:Parar()
    CombatService:Parar()
    DungeonService:Parar()
    ServicoCargas:Parar()
    ServicoPedestais:Parar()
    DataService:SalvarTodosEFechar()
end)

game:SetAttribute("RUM_Ready", true)
print("[RUM] MVP 0.1 inicializado")

--!strict

local EnvironmentConfig =
    require(game:GetService("ReplicatedStorage").Shared.Config.EnvironmentConfig)

local DataConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DataConfig)

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)

local UpgradeConfig = require(game:GetService("ReplicatedStorage").Shared.Config.UpgradeConfig)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local MaterialDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.MaterialDefinitions)

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local OfflineIncome = require(Shared.Data.OfflineIncome)
local OpeningSettlement = require(Shared.Data.OpeningSettlement)
local ProfileSchema = require(Shared.Data.ProfileSchema)
local TreasureEconomy = require(Shared.Loot.TreasureEconomy)
local Types = require(Shared.Types)
local TransferenciasTesouros = require(Shared.Data.TransferenciasTesouros)
local WeaponDefinitions = require(Shared.Definitions.WeaponDefinitions)

local DataService = {}
local profiles: { [Player]: any } = {}
local saving: { [Player]: boolean } = {}
local savingDone: { [Player]: BindableEvent } = {}
local transient: { [Player]: { OfflineEarned: number } } = {}
-- O DataStore real só é obtido sob demanda; testes injetam um store falso via Inicializar({ Store = ... }).
local store: any = nil
local useDataStore = not RunService:IsStudio()
local esperar: (number) -> any = task.wait

local function obterStore(): any
    if not store then
        store = DataStoreService:GetDataStore(
            DataConfig.StorePrefix .. EnvironmentConfig.Environment
        )
    end
    return store
end

export type OpcoesDataService = {
    Store: any?, -- objeto com UpdateAsync(key, transformFn); implica UsarDataStore = true
    UsarDataStore: boolean?, -- força o caminho de persistência (útil em Studio)
    Esperar: ((segundos: number) -> any)?, -- substitui task.wait nos backoffs de retry
}

-- Produz uma cópia independente de tabelas aninhadas para que perfis padrão e dados em memória não compartilhem referências mutáveis.
local function copiarProfundamente(value: any): any
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, child in value do
        result[copiarProfundamente(key)] = copiarProfundamente(child)
    end
    return result
end

-- Soma a renda por segundo gerada pelos registros ativos nos pedestais do perfil informado.
local function calcularTaxaRenda(profile: any): number
    local rate = 0
    for _, record in profile.Pedestals do
        if record.State == "Displayed" then
            rate += math.max(0, tonumber(record.IncomePerSecond) or 0)
        end
    end
    return rate
end

-- Espelha no Player os valores do perfil usados pela interface, incluindo dinheiro, materiais, oficina e renda atual.
local function atualizarAtributos(player: Player, profile: any)
    player:SetAttribute("Cash", profile.Cash)
    player:SetAttribute("WeaponLevel", profile.Equipment.WeaponLevel)
    player:SetAttribute("WorkshopLevel", profile.Upgrades.Workshop)
    player:SetAttribute("PedestalCapacity", profile.PedestalCapacity)
    player:SetAttribute("Luck", profile.Stats.Luck)
    player:SetAttribute("SecuredCargoCount", #profile.SecuredCargo)
    player:SetAttribute("MaxSecuredCargo", TreasureConfig.MaxSecuredCargo)
    for _, material in MaterialDefinitions.ObterTodos() do
        local materialId = material.Id
        player:SetAttribute(`Material_{materialId}`, profile.Materials[materialId] or 0)
    end
end

-- Abre o DataStore configurado e prepara o serviço para carregar e persistir perfis de jogadores.
-- Sem argumentos o comportamento é o de produção. `opcoes` existe para testes (ver OpcoesDataService).
function DataService:Inicializar(opcoes: OpcoesDataService?)
    if opcoes then
        if opcoes.Store ~= nil then
            store = opcoes.Store
            useDataStore = true
        end
        if opcoes.UsarDataStore ~= nil then
            useDataStore = opcoes.UsarDataStore
        end
        if opcoes.Esperar then
            esperar = opcoes.Esperar
        end
    end
    game:SetAttribute("RUM_DataMode", if useDataStore then "DataStore" else "StudioMemory")
end

-- Carrega o perfil persistido, reconcilia campos ausentes e aplica a renda offline antes de registrá-lo em memória.
-- Retorna sucesso e, em caso de falha, uma mensagem adequada para interromper a entrada do jogador.
function DataService:Carregar(player: Player): (boolean, string?)
    local now = os.time()
    if not useDataStore then
        local profile = ProfileSchema.criarPadrao(now)
        profiles[player] = profile
        transient[player] = { OfflineEarned = 0 }
        atualizarAtributos(player, profile)
        return true
    end
    local key = "Player_" .. player.UserId
    local armazenamento = obterStore()
    for attempt = 1, DataConfig.LoadAttempts do
        local acquired, offlineEarned, loadedProfile = false, 0, nil
        local success, errorMessage = pcall(function()
            armazenamento:UpdateAsync(key, function(raw)
                local profile = ProfileSchema.sanitizar(raw, now)
                if
                    profile.Session.JobId ~= ""
                    and profile.Session.JobId ~= game.JobId
                    and profile.Session.LeaseUntil > now
                then
                    return nil
                end
                offlineEarned = OfflineIncome.calcular(
                    now - profile.LastAccruedAt,
                    profile.OfflineRateSnapshot,
                    DataConfig.MaxOfflineSeconds
                ) + OpeningSettlement.concluirAberturasExpiradas(profile, now)
                profile.Cash += offlineEarned
                profile.LastAccruedAt = now
                profile.Session =
                    { JobId = game.JobId, LeaseUntil = now + DataConfig.SessionLeaseSeconds }
                acquired, loadedProfile = true, profile
                return profile
            end)
        end)
        if success and acquired and loadedProfile then
            profiles[player] = loadedProfile
            transient[player] = { OfflineEarned = offlineEarned }
            atualizarAtributos(player, loadedProfile)
            player:SetAttribute("OfflineEarned", offlineEarned)
            return true
        end
        if attempt < DataConfig.LoadAttempts then
            esperar(DataConfig.LoadRetrySeconds)
        else
            return false, tostring(errorMessage or "sessão de dados ocupada")
        end
    end
    return false, "não foi possível carregar os dados"
end

-- Retorna o perfil em memória associado ao jogador, ou nil quando o carregamento ainda não foi concluído.
function DataService:ObterPerfil(player: Player): Types.PlayerProfileV4?
    return profiles[player]
end

-- Retorna a renda offline calculada durante o carregamento atual do perfil.
function DataService:ObterRendaOffline(player: Player): number
    local state = transient[player]
    return if state then state.OfflineEarned else 0
end

-- Calcula a produção por segundo dos tesouros atualmente instalados nos pedestais do jogador.
function DataService:ObterTaxaRenda(player: Player): number
    local profile = profiles[player]
    return if profile then calcularTaxaRenda(profile) else 0
end

-- Credita uma quantia positiva ao perfil carregado e atualiza imediatamente os atributos replicados do jogador.
function DataService:AdicionarDinheiro(player: Player, amount: number): boolean
    local profile = profiles[player]
    if not profile or amount <= 0 then
        return false
    end
    profile.Cash += math.floor(amount)
    atualizarAtributos(player, profile)
    return true
end

-- Debita dinheiro somente quando o perfil existe, o valor é válido e o saldo é suficiente; informa se a compra foi aceita.
function DataService:TentarGastar(player: Player, amount: number): boolean
    local profile = profiles[player]
    local cost = math.max(0, math.floor(amount))
    if not profile or profile.Cash < cost then
        return false
    end
    profile.Cash -= cost
    atualizarAtributos(player, profile)
    return true
end

-- Substitui o registro de um slot válido de pedestal e recalcula os atributos derivados de renda do jogador.
function DataService:DefinirPedestal(player: Player, slotIndex: number, record: any?): boolean
    local profile = profiles[player]
    if not profile or slotIndex < 1 or slotIndex > profile.PedestalCapacity then
        return false
    end
    local key = tostring(slotIndex)
    if record == nil then
        profile.Pedestals[key] = nil
    elseif ProfileSchema.podePosicionar(profile, slotIndex, record) then
        profile.Pedestals[key] = {
            InstanceId = record.InstanceId,
            DefinitionId = record.DefinitionId,
            IncomePerSecond = TreasureEconomy.sanitizarRenda(
                record.DefinitionId,
                record.IncomePerSecond
            ),
            State = if record.State == "Opening" then "Opening" else "Displayed",
            OpenCompleteAt = math.max(0, math.floor(tonumber(record.OpenCompleteAt) or 0)),
        }
    else
        return false
    end
    return true
end

-- As coleções são preparadas antes do commit; nenhuma chamada externa ocorre entre as escritas.
function DataService:DepositarCargaNoPedestal(
    jogador: Player,
    indice: number,
    identificador: string
): (boolean, string?)
    local perfil = profiles[jogador]
    if not perfil then
        return false, "perfil ausente"
    end
    local colecoes, motivo =
        TransferenciasTesouros.PrepararDeposito(perfil, indice, identificador, os.time())
    if not colecoes then
        return false, motivo
    end
    perfil.SecuredCargo, perfil.Pedestals = colecoes.Cargas, colecoes.Pedestais
    local sucesso, erro = pcall(atualizarAtributos, jogador, perfil)
    if not sucesso then
        warn(`[RUM] Falha ao replicar depósito: {erro}`)
    end
    return true, nil
end

function DataService:RetirarCargaDoPedestal(
    jogador: Player,
    indice: number,
    identificadorEsperado: string
): (boolean, string?)
    local perfil = profiles[jogador]
    if not perfil then
        return false, "perfil ausente"
    end
    local colecoes, motivo =
        TransferenciasTesouros.PrepararRetirada(perfil, indice, identificadorEsperado, os.time())
    if not colecoes then
        return false, motivo
    end
    perfil.SecuredCargo, perfil.Pedestals = colecoes.Cargas, colecoes.Pedestais
    local sucesso, erro = pcall(atualizarAtributos, jogador, perfil)
    if not sucesso then
        warn(`[RUM] Falha ao replicar retirada: {erro}`)
    end
    return true, nil
end

-- Finaliza somente a abertura do mesmo GUID, após o prazo persistido.
function DataService:ConcluirAberturaPedestal(
    player: Player,
    slotIndex: number,
    instanceId: string
): boolean
    local profile = profiles[player]
    local record = if profile then profile.Pedestals[tostring(slotIndex)] else nil
    if
        not record
        or record.InstanceId ~= instanceId
        or record.State ~= "Opening"
        or record.OpenCompleteAt > os.time()
    then
        return false
    end
    record.State, record.OpenCompleteAt = "Displayed", 0
    return true
end

-- Retorna a coleção persistida de cargas protegidas do jogador, ou uma lista vazia quando não há perfil ativo.
function DataService:ObterCargasSeguras(player: Player): { Types.SecuredCargoRecord }
    local profile = profiles[player]
    return if profile then profile.SecuredCargo else {}
end

-- Informa quantas cargas protegidas estão armazenadas no perfil atual do jogador.
function DataService:ObterQuantidadeCargasSeguras(player: Player): number
    local profile = profiles[player]
    return if profile then #profile.SecuredCargo else 0
end

-- Procura uma carga protegida pelo identificador único e retorna seu registro sem removê-lo do perfil.
function DataService:EncontrarCargaSegura(
    player: Player,
    instanceId: string
): Types.SecuredCargoRecord?
    local profile = profiles[player]
    return if profile then ProfileSchema.encontrarCargaSegura(profile, instanceId) else nil
end

-- Insere uma cópia validada da carga no armazenamento seguro, impedindo IDs duplicados e respeitando a capacidade configurada.
function DataService:AdicionarCargaSegura(player: Player, record: Types.SecuredCargoRecord): boolean
    local profile = profiles[player]
    if not profile or not ProfileSchema.podeAdicionarCargaSegura(profile, record) then
        return false
    end
    local reward = TreasureDefinitions.ObterPorId(record.RewardId)
    table.insert(profile.SecuredCargo, {
        InstanceId = record.InstanceId,
        Kind = if record.Kind == "Treasure" then "Treasure" else "Chest",
        RewardId = record.RewardId,
        Tier = math.clamp(math.floor(tonumber(record.Tier) or 0), 0, 99),
        Rarity = reward.Rarity,
        IncomePerSecond = TreasureEconomy.sanitizarRenda(record.RewardId, record.IncomePerSecond),
        AcquiredAt = math.floor(tonumber(record.AcquiredAt) or os.time()),
    })
    local sucesso, erro = pcall(atualizarAtributos, player, profile)
    if not sucesso then
        warn(`[RUM] Falha ao replicar carga segura: {erro}`)
    end
    return true
end

-- Remove e retorna a carga protegida correspondente ao ID, permitindo transferi-la para outro sistema sem duplicação.
function DataService:RemoverCargaSegura(player: Player, instanceId: string): any?
    local profile = profiles[player]
    if not profile then
        return nil
    end
    for index, record in profile.SecuredCargo do
        if record.InstanceId == instanceId then
            local removed = table.remove(profile.SecuredCargo, index)
            atualizarAtributos(player, profile)
            return removed
        end
    end
    return nil
end

-- Soma recompensas positivas de materiais conhecidos ao perfil e replica os novos totais nos atributos do jogador.
function DataService:AdicionarMateriais(player: Player, rewards: { [string]: number }): boolean
    local profile = profiles[player]
    if not profile then
        return false
    end
    for materialId, amount in rewards do
        if
            MaterialDefinitions.ObterPorId(materialId)
            and type(amount) == "number"
            and amount > 0
        then
            profile.Materials[materialId] = (profile.Materials[materialId] or 0)
                + math.floor(amount)
        end
    end
    atualizarAtributos(player, profile)
    return true
end

-- Retorna uma cópia dos saldos de materiais, protegendo a tabela persistida contra alterações externas acidentais.
function DataService:ObterMateriais(player: Player): { [string]: number }
    local profile = profiles[player]
    return if profile then profile.Materials else {}
end

-- Marca permanentemente a oficina como adquirida e atualiza o atributo consumido pela interface e pelo mundo.
function DataService:DefinirOficinaComprada(player: Player): boolean
    local profile = profiles[player]
    if not profile or profile.Upgrades.Workshop >= 1 then
        return false
    end
    profile.Upgrades.Workshop = 1
    profile.Equipment.EspadasDesbloqueadas.UpgradedSword = true
    profile.Equipment.WeaponLevel = UpgradeConfig.WorkshopWeaponLevel
    atualizarAtributos(player, profile)
    return true
end

-- Retorna uma cópia da coleção para impedir alterações externas nos desbloqueios persistidos.
function DataService:ObterEspadas(jogador: Player): { [string]: boolean }
    local perfil = profiles[jogador]
    return if perfil then table.clone(perfil.Equipment.EspadasDesbloqueadas) else {}
end

function DataService:SelecionarEspada(jogador: Player, identificador: string): boolean
    local perfil = profiles[jogador]
    local definicao = WeaponDefinitions.ObterPorId(identificador)
    if not perfil or not definicao or not perfil.Equipment.EspadasDesbloqueadas[identificador] then
        return false
    end
    perfil.Equipment.WeaponLevel = definicao.Level
    atualizarAtributos(jogador, perfil)
    return true
end

-- Persiste uma cópia do perfil com o horário atual e, opcionalmente, libera a sessão após uma gravação bem-sucedida.
-- Falhas de DataStore são tratadas sem descartar os dados mantidos em memória.
function DataService:Salvar(player: Player, releaseSession: boolean?): boolean
    local profile = profiles[player]
    if not profile then
        return true
    end
    -- Fila por jogador: espera o save em andamento terminar sem polling por frame.
    while saving[player] do
        local evento = savingDone[player]
        if not evento then
            break
        end
        evento.Event:Wait()
    end
    -- O perfil pode ter sido liberado enquanto esperávamos.
    if profiles[player] ~= profile then
        return true
    end
    local conclusao = Instance.new("BindableEvent")
    saving[player], savingDone[player] = true, conclusao
    local success = true
    local maxTentativas = math.max(1, DataConfig.SaveAttempts)
    for tentativa = 1, maxTentativas do
        local now = os.time()
        profile.LastAccruedAt = now
        profile.OfflineRateSnapshot = calcularTaxaRenda(profile)
        profile.Session = if releaseSession
            then { JobId = "", LeaseUntil = 0 }
            else { JobId = game.JobId, LeaseUntil = now + DataConfig.SessionLeaseSeconds }
        if not useDataStore then
            success = true
            break
        end
        local snapshot, key, wrote = copiarProfundamente(profile), "Player_" .. player.UserId, false
        local callSuccess, erro = pcall(function()
            obterStore():UpdateAsync(key, function(raw)
                local existing = ProfileSchema.sanitizar(raw, now)
                if
                    existing.Session.JobId ~= ""
                    and existing.Session.JobId ~= game.JobId
                    and existing.Session.LeaseUntil > now
                then
                    return nil
                end
                wrote = true
                return snapshot
            end)
        end)
        success = callSuccess and wrote
        if success then
            break
        end
        if callSuccess then
            -- Sessão pertence a outro servidor: repetir não resolve.
            warn(`[RUM] Save recusado (sessão de outro servidor) para UserId {player.UserId}`)
            break
        end
        warn(
            `[RUM] Save falhou ({tentativa}/{maxTentativas}) para UserId {player.UserId}: {tostring(erro)}`
        )
        if tentativa < maxTentativas then
            esperar(DataConfig.SaveRetryBaseSeconds * 2 ^ (tentativa - 1))
        end
    end
    saving[player], savingDone[player] = nil, nil
    conclusao:Fire()
    conclusao:Destroy()
    return success
end

-- Salva o perfil e encerra sua posse pela sessão atual quando o jogador deixa o servidor.
-- O perfil só sai da memória após save bem-sucedido; do contrário permanece para nova tentativa no BindToClose.
function DataService:Liberar(player: Player)
    if not self:Salvar(player, true) then
        warn(
            `[RUM] Perfil de UserId {player.UserId} mantido em memória; nova tentativa no encerramento`
        )
        return
    end
    profiles[player], transient[player] = nil, nil
end

-- Lista somente jogadores que já possuem perfil carregado, usada por salvamentos periódicos e encerramento do servidor.
function DataService:ObterJogadoresComPerfis(): { Player }
    local result = {}
    for player in profiles do
        table.insert(result, player)
    end
    return result
end

-- Persiste e libera todos os perfis ativos durante o fechamento do servidor.
function DataService:SalvarTodosEFechar()
    local remaining, finished = 0, Instance.new("BindableEvent")
    local pendentes: { [Player]: boolean } = {}
    for player in profiles do
        remaining += 1
        pendentes[player] = true
        task.spawn(function()
            if self:Salvar(player, true) then
                pendentes[player] = nil
            end
            remaining -= 1
            finished:Fire()
        end)
    end
    -- Desperta a espera ao estourar o prazo para não depender de outro save terminar.
    local deadline = os.clock() + 25
    task.delay(25, function()
        finished:Fire()
    end)
    while remaining > 0 and os.clock() < deadline do
        finished.Event:Wait()
    end
    local naoSalvos = {}
    for player in pendentes do
        table.insert(naoSalvos, player.UserId)
    end
    if #naoSalvos > 0 then
        warn(`[RUM] BindToClose: perfis NÃO salvos (UserIds): {table.concat(naoSalvos, ", ")}`)
    end
    finished:Destroy()
end

return DataService

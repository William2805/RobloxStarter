--!strict

local DataConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DataConfig)

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)
local MaterialDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.MaterialDefinitions)

local TreasureEconomy = require(script.Parent.Parent.Loot.TreasureEconomy)

local ProfileSchema = {}
local Espadas = require(script.Parent.Parent.Definitions.WeaponDefinitions)

-- Inicializa com saldo zero todos os materiais reconhecidos pela configuração atual.
local function criarMateriaisPadrao(): { [string]: number }
    local result = {}
    for _, material in MaterialDefinitions.ObterTodos() do
        local materialId = material.Id
        result[materialId] = 0
    end
    return result
end

-- Cria um perfil completo na versão atual do schema, com progressão inicial e estruturas independentes vazias.
function ProfileSchema.criarPadrao(now: number): any
    return {
        SchemaVersion = DataConfig.SchemaVersion,
        Cash = 0,
        PedestalCapacity = TreasureConfig.InitialPedestalCapacity,
        Pedestals = {},
        Upgrades = { Workshop = 0 },
        Equipment = { WeaponLevel = 1, EspadasDesbloqueadas = { StarterSword = true } },
        Stats = { Luck = 0 },
        Materials = criarMateriaisPadrao(),
        SecuredCargo = {},
        LastAccruedAt = now,
        OfflineRateSnapshot = 0,
        Session = { JobId = "", LeaseUntil = 0 },
    }
end

-- Reconstrói dados persistidos sobre o schema atual, convertendo tipos, limitando valores e descartando referências inválidas.
-- Também elimina cargas duplicadas entre pedestais e inventário e aplica limites de capacidade e progressão.
function ProfileSchema.sanitizar(raw: any, now: number): any
    local profile = ProfileSchema.criarPadrao(now)
    if type(raw) ~= "table" then
        return profile
    end
    profile.Cash = math.max(0, math.floor(tonumber(raw.Cash) or 0))
    profile.PedestalCapacity = math.max(
        TreasureConfig.InitialPedestalCapacity,
        math.floor(tonumber(raw.PedestalCapacity) or TreasureConfig.InitialPedestalCapacity)
    )
    profile.LastAccruedAt = math.floor(tonumber(raw.LastAccruedAt) or now)
    profile.OfflineRateSnapshot = math.max(0, tonumber(raw.OfflineRateSnapshot) or 0)
    profile.SchemaVersion = DataConfig.SchemaVersion

    if type(raw.Pedestals) == "table" then
        for slot, record in raw.Pedestals do
            local index = tonumber(slot)
            if
                index
                and index >= 1
                and index <= profile.PedestalCapacity
                and type(record) == "table"
            then
                local instanceId, definitionId =
                    tostring(record.InstanceId or ""), tostring(record.DefinitionId or "")
                if instanceId ~= "" and TreasureDefinitions.ObterPorId(definitionId) then
                    profile.Pedestals[tostring(index)] = {
                        InstanceId = instanceId,
                        DefinitionId = definitionId,
                        IncomePerSecond = TreasureEconomy.sanitizarRenda(
                            definitionId,
                            record.IncomePerSecond
                        ),
                        State = if record.State == "Opening" then "Opening" else "Displayed",
                        OpenCompleteAt = math.max(
                            0,
                            math.floor(tonumber(record.OpenCompleteAt) or 0)
                        ),
                    }
                end
            end
        end
    end

    if type(raw.Materials) == "table" then
        for _, material in MaterialDefinitions.ObterTodos() do
            local materialId = material.Id
            profile.Materials[materialId] =
                math.max(0, math.floor(tonumber(raw.Materials[materialId]) or 0))
        end
    end

    if type(raw.SecuredCargo) == "table" then
        local seen = {}
        for _, pedestal in profile.Pedestals do
            seen[pedestal.InstanceId] = true
        end
        for _, record in raw.SecuredCargo do
            if #profile.SecuredCargo >= TreasureConfig.MaxSecuredCargo then
                break
            end
            if type(record) == "table" then
                local instanceId, rewardId =
                    tostring(record.InstanceId or ""), tostring(record.RewardId or "")
                local reward = TreasureDefinitions.ObterPorId(rewardId)
                if instanceId ~= "" and not seen[instanceId] and reward then
                    seen[instanceId] = true
                    table.insert(profile.SecuredCargo, {
                        InstanceId = instanceId,
                        Kind = if record.Kind == "Treasure" then "Treasure" else "Chest",
                        RewardId = rewardId,
                        Tier = math.clamp(math.floor(tonumber(record.Tier) or 0), 0, 99),
                        Rarity = reward.Rarity,
                        IncomePerSecond = TreasureEconomy.sanitizarRenda(
                            rewardId,
                            record.IncomePerSecond
                        ),
                        AcquiredAt = math.floor(tonumber(record.AcquiredAt) or now),
                    })
                end
            end
        end
    end

    if type(raw.Upgrades) == "table" then
        profile.Upgrades.Workshop =
            math.clamp(math.floor(tonumber(raw.Upgrades.Workshop) or 0), 0, 1)
    end
    if type(raw.Equipment) == "table" then
        profile.Equipment.WeaponLevel =
            math.clamp(math.floor(tonumber(raw.Equipment.WeaponLevel) or 1), 1, 2)
        local desbloqueadas = raw.Equipment.EspadasDesbloqueadas
        if type(desbloqueadas) == "table" then
            for identificador, adquirida in desbloqueadas do
                if adquirida == true and Espadas.ObterPorId(identificador) then
                    profile.Equipment.EspadasDesbloqueadas[identificador] = true
                end
            end
        end
    end
    if profile.Equipment.WeaponLevel >= 2 or profile.Upgrades.Workshop >= 1 then
        profile.Equipment.EspadasDesbloqueadas.UpgradedSword = true
    end
    if type(raw.Stats) == "table" then
        profile.Stats.Luck = math.clamp(tonumber(raw.Stats.Luck) or 0, 0, 500)
    else
        profile.Stats.Luck = math.clamp(tonumber(raw.Luck) or 0, 0, 500)
    end
    if type(raw.Session) == "table" then
        profile.Session.JobId = tostring(raw.Session.JobId or "")
        profile.Session.LeaseUntil = math.floor(tonumber(raw.Session.LeaseUntil) or 0)
    end
    return profile
end

-- Valida slot e registro de pedestal e impede que o mesmo InstanceId exista em outro slot ou no inventário seguro.
function ProfileSchema.podePosicionar(profile: any, slotIndex: number, record: any): boolean
    if
        type(profile) ~= "table"
        or type(profile.Pedestals) ~= "table"
        or slotIndex < 1
        or slotIndex > (tonumber(profile.PedestalCapacity) or 0)
    then
        return false
    end
    if
        type(record) ~= "table"
        or type(record.InstanceId) ~= "string"
        or not TreasureDefinitions.ObterPorId(record.DefinitionId)
    then
        return false
    end
    local key = tostring(slotIndex)
    for existingSlot, existing in profile.Pedestals do
        if
            type(existing) == "table"
            and existing.InstanceId == record.InstanceId
            and existingSlot ~= key
        then
            return false
        end
    end
    for _, cargo in profile.SecuredCargo do
        if type(cargo) == "table" and cargo.InstanceId == record.InstanceId then
            return false
        end
    end
    return true
end

-- Busca pelo InstanceId dentro do inventário seguro, retornando o registro original ou nil para dados inválidos e ausentes.
function ProfileSchema.encontrarCargaSegura(profile: any, instanceId: string): any?
    if type(profile) ~= "table" or type(profile.SecuredCargo) ~= "table" then
        return nil
    end
    for _, record in profile.SecuredCargo do
        if type(record) == "table" and record.InstanceId == instanceId then
            return record
        end
    end
    return nil
end

-- Confirma formato, recompensa, capacidade e unicidade antes de permitir a inclusão de uma carga no inventário seguro.
function ProfileSchema.podeAdicionarCargaSegura(profile: any, record: any): boolean
    if
        not (
            type(profile) == "table"
            and type(profile.SecuredCargo) == "table"
            and #profile.SecuredCargo < TreasureConfig.MaxSecuredCargo
            and type(record) == "table"
            and type(record.InstanceId) == "string"
            and record.InstanceId ~= ""
            and TreasureDefinitions.ObterPorId(record.RewardId) ~= nil
            and ProfileSchema.encontrarCargaSegura(profile, record.InstanceId) == nil
        )
    then
        return false
    end
    for _, pedestal in profile.Pedestals do
        if type(pedestal) == "table" and pedestal.InstanceId == record.InstanceId then
            return false
        end
    end
    return true
end

return table.freeze(ProfileSchema)

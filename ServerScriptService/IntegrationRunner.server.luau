--!strict

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)

local UpgradeConfig = require(game:GetService("ReplicatedStorage").Shared.Config.UpgradeConfig)

local ENABLED = false -- Ative somente para o playtest integrado em Studio; nunca em produção.

if not ENABLED or not game:GetService("RunService"):IsStudio() then
    return
end

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local EnemyService = require(Services.EnemyService)
local ServicoCargas = require(Services.ServicoCargas)
local ServicoPedestais = require(Services.ServicoPedestais)
local UpgradeService = require(Services.UpgradeService)
local WorldService = require(Services.WorldService)
local InventoryService = require(Services.InventoryService)
local SalvageService = require(Services.SalvageService)
local TreasureEconomy = require(ReplicatedStorage.Shared.Loot.TreasureEconomy)

-- Registra o resultado consolidado dos testes de integração e sinaliza a conclusão para ferramentas executadas em modo Edit.
local function finalizar(result: any)
    local encoded = HttpService:JSONEncode(result)
    game:SetAttribute("RUM_IntegrationResult", encoded)
    game:SetAttribute("RUM_IntegrationPassed", result.ok == true)
    print(`[RUM Integration] {encoded}`)
end

task.spawn(function()
    local success, result = pcall(function()
        local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
        local deadline = os.clock() + 15
        while
            (
                not DataService:ObterPerfil(player)
                or not WorldService:ObterBase(player)
                or not player.Character
            ) and os.clock() < deadline
        do
            task.wait(0.1)
        end
        assert(DataService:ObterPerfil(player), "perfil não carregou")
        assert(WorldService:ObterBase(player), "base não foi atribuída")
        local character = player.Character
        assert(character, "personagem ausente")

        -- As arenas agora sao abertas pelo jogador; nao ha chefes ativos na inicializacao.
        print("[RUM Integration] Entre por uma porta de névoa para iniciar o teste integrado.")
        local limiteEntrada = os.clock() + 120
        local enemy: Instance? = nil
        repeat
            local encontro = player:GetAttribute("SalaChefeAtual")
            for _, candidato in CollectionService:GetTagged("Enemy") do
                if encontro and candidato:GetAttribute("EncounterId") == encontro then
                    enemy = candidato
                    break
                end
            end
            if not enemy then
                task.wait(0.1)
            end
        until enemy or os.clock() >= limiteEntrada
        assert(enemy and enemy:IsA("Model"), "guardião ausente")
        character:PivotTo(enemy:GetPivot() * CFrame.new(0, 0, 5))
        local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
        assert(enemyHumanoid, "Humanoid do inimigo ausente")
        assert(
            EnemyService:AplicarDano(enemy, enemyHumanoid.Health, player),
            "dano no inimigo recusado"
        )
        task.wait(0.25)

        local droppedFolder = Workspace:FindFirstChild("RUM_DroppedTreasures")
        assert(droppedFolder, "pasta de tesouros ausente")
        local treasure = droppedFolder:GetChildren()[1]
        assert(treasure and treasure:IsA("Model"), "tesouro não apareceu")
        local treasureId = treasure:GetAttribute("CargoInstanceId")
        assert(type(treasureId) == "string", "GUID do tesouro ausente")
        local treasurePrimary = treasure.PrimaryPart
            or treasure:FindFirstChildWhichIsA("BasePart", true)
        assert(treasurePrimary, "PrimaryPart do tesouro ausente")
        character:PivotTo(treasurePrimary.CFrame * CFrame.new(0, 3, 3))
        local pickedAfterKill, pickupReason = ServicoCargas:TentarColetar(player, treasureId)
        local dropped = ServicoCargas:Soltar(player)
        local pickedDuringLock, lockReason = ServicoCargas:TentarColetar(player, treasureId)
        task.wait(TreasureConfig.DropPickupLockSeconds + 0.1)
        local pickedAfterLock, afterLockReason = ServicoCargas:TentarColetar(player, treasureId)
        assert(
            pickedAfterKill and dropped and not pickedDuringLock and pickedAfterLock,
            "ciclo de coleta/queda falhou"
        )
        local cargo = ServicoCargas:ObterCargaTransportada(player)
        assert(cargo, "carga vulnerável ausente")
        local rewardId, income = cargo.RewardId, cargo.IncomePerSecond

        local zone = Workspace.RUM_MVP.CaveSector:FindFirstChild("CaveExtractionZone")
        assert(zone and zone:IsA("BasePart"), "zona de extração ausente")
        character:PivotTo(zone.CFrame)
        local extractionDeadline = os.clock() + 5
        while
            not DataService:EncontrarCargaSegura(player, treasureId)
            and os.clock() < extractionDeadline
        do
            task.wait(0.1)
        end
        assert(DataService:EncontrarCargaSegura(player, treasureId), "extração pela zona falhou")
        assert(
            not ServicoCargas:ObterCargaTransportada(player),
            "carga continuou vulnerável após extração"
        )
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        assert(humanoid, "Humanoid do jogador ausente")

        local function equiparCargaSegura()
            for _, tool in player.Backpack:GetChildren() do
                if tool:IsA("Tool") and tool:GetAttribute("CargoInstanceId") == treasureId then
                    humanoid:EquipTool(tool)
                    break
                end
            end
            assert(
                InventoryService:ObterCargaEquipada(player, "Secured"),
                "carga segura não equipada"
            )
        end
        equiparCargaSegura()

        local pedestal = WorldService:ObterPedestal(player, 1)
        assert(pedestal, "pedestal 1 ausente")
        character:PivotTo(pedestal.CFrame * CFrame.new(0, 3, 3))
        local deposited = ServicoPedestais:InteragirComPedestal(player, pedestal)
        assert(deposited, "depósito recusado")
        assert(DataService:ObterTaxaRenda(player) == 0, "baú fechado não deve gerar renda")
        local openingDeadline = os.clock()
            + TreasureEconomy.calcularSegundosAbertura(rewardId, income)
            + 3
        while DataService:ObterTaxaRenda(player) == 0 and os.clock() < openingDeadline do
            task.wait(0.1)
        end
        local incomeRate = DataService:ObterTaxaRenda(player)
        local cashBeforeIncome = tonumber(player:GetAttribute("Cash")) or 0
        task.wait(2.2)
        local cashAfterIncome = tonumber(player:GetAttribute("Cash")) or 0

        local needed = math.max(0, UpgradeConfig.WorkshopCost - cashAfterIncome)
        if needed > 0 then
            DataService:AdicionarDinheiro(player, needed)
        end
        local base = WorldService:ObterBase(player)
        local pad = if base then base:FindFirstChild("WorkshopPad", true) else nil
        assert(pad and pad:IsA("BasePart"), "WorkshopPad ausente")
        character:PivotTo(pad.CFrame * CFrame.new(0, 3, 3))
        local cashBeforeUpgrade = tonumber(player:GetAttribute("Cash")) or 0
        local firstUpgrade = UpgradeService:TentarComprarOficina(player, pad)
        local cashAfterFirst = tonumber(player:GetAttribute("Cash")) or 0
        local secondUpgrade = UpgradeService:TentarComprarOficina(player, pad)
        local cashAfterSecond = tonumber(player:GetAttribute("Cash")) or 0
        character:PivotTo(pedestal.CFrame * CFrame.new(0, 3, 3))
        assert(
            ServicoPedestais:InteragirComPedestal(player, pedestal),
            "retirada do tesouro recusada"
        )
        equiparCargaSegura()
        character:PivotTo(pad.CFrame * CFrame.new(0, 3, 3))
        local salvaged = SalvageService:TentarReciclar(player, pad)
        assert(
            salvaged and not DataService:EncontrarCargaSegura(player, treasureId),
            "desmontagem falhou"
        )

        local observations = {
            ok = false,
            pickedAfterKill = pickedAfterKill,
            pickupReason = pickupReason or "",
            dropped = dropped,
            pickedDuringLock = pickedDuringLock,
            lockReason = lockReason or "",
            pickedAfterLock = pickedAfterLock,
            afterLockReason = afterLockReason or "",
            deposited = deposited,
            extracted = true,
            salvaged = salvaged,
            incomeRate = incomeRate,
            cashBeforeIncome = cashBeforeIncome,
            cashAfterIncome = cashAfterIncome,
            firstUpgrade = firstUpgrade,
            secondUpgrade = secondUpgrade,
            cashBeforeUpgrade = cashBeforeUpgrade,
            cashAfterFirst = cashAfterFirst,
            cashAfterSecond = cashAfterSecond,
            weaponLevel = player:GetAttribute("WeaponLevel"),
            workshopLevel = player:GetAttribute("WorkshopLevel"),
        }
        observations.ok = pickedAfterKill
            and dropped
            and not pickedDuringLock
            and pickedAfterLock
            and deposited
            and incomeRate > 0
            and cashAfterIncome >= cashBeforeIncome + incomeRate
            and firstUpgrade
            and not secondUpgrade
            and cashAfterFirst == cashBeforeUpgrade - UpgradeConfig.WorkshopCost
            and cashAfterSecond == cashAfterFirst
            and observations.weaponLevel == 2
            and observations.workshopLevel == 1
        return observations
    end)

    if success then
        finalizar(result)
    else
        finalizar({ ok = false, error = tostring(result) })
    end
end)

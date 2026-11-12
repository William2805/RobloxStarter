--!strict

local DataConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DataConfig)

local OfflineIncome = require(script.Parent.OfflineIncome)

local OpeningSettlement = {}

-- Converte em exibidos os baús cuja abertura terminou enquanto o jogador estava ausente.
-- Retorna apenas a renda acumulada após cada conclusão, evitando remunerar o período em que o baú ainda estava fechado.
function OpeningSettlement.concluirAberturasExpiradas(profile: any, now: number): number
    local earnedAfterOpening = 0
    for _, record in profile.Pedestals do
        if
            record.State == "Opening"
            and record.OpenCompleteAt > 0
            and record.OpenCompleteAt <= now
        then
            local earningStart = math.max(profile.LastAccruedAt, record.OpenCompleteAt)
            earnedAfterOpening += OfflineIncome.calcular(
                now - earningStart,
                record.IncomePerSecond,
                DataConfig.MaxOfflineSeconds
            )
            record.State = "Displayed"
            record.OpenCompleteAt = 0
        end
    end
    return earnedAfterOpening
end

return table.freeze(OpeningSettlement)

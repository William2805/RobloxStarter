--!strict

local OfflineIncome = require(game:GetService("ReplicatedStorage").Shared.Data.OfflineIncome)

-- Confirma limites e multiplicadores progressivos aplicados ao cálculo de renda acumulada fora da sessão.

return function()
    local day = 24 * 60 * 60
    local cap = 30 * day
    assert(OfflineIncome.calcular(day, 1, cap) == 86400, "faixa de 24h incorreta")
    assert(OfflineIncome.calcular(2 * day, 1, cap) == 129600, "faixa de 48h incorreta")
    assert(OfflineIncome.calcular(3 * day, 1, cap) == 151200, "faixa de 72h incorreta")
    assert(OfflineIncome.calcular(4 * day, 1, cap) == 152064, "piso de 1% incorreto")
    assert(
        OfflineIncome.calcular(90 * day, 1, cap) == OfflineIncome.calcular(cap, 1, cap),
        "limite de 30 dias incorreto"
    )
    assert(OfflineIncome.calcular(-100, 1, cap) == 0, "tempo negativo deve render zero")
end

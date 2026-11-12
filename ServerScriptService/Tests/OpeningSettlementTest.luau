--!strict

local OpeningSettlement =
    require(game:GetService("ReplicatedStorage").Shared.Data.OpeningSettlement)

-- Valida a conclusão de baús expirados e a renda atribuída somente ao período posterior à abertura.

return function()
    local profile = {
        LastAccruedAt = 100,
        Pedestals = {
            ["1"] = { State = "Opening", OpenCompleteAt = 130, IncomePerSecond = 50 },
            ["2"] = { State = "Opening", OpenCompleteAt = 220, IncomePerSecond = 80 },
            ["3"] = { State = "Displayed", OpenCompleteAt = 0, IncomePerSecond = 100 },
        },
    }
    local earned = OpeningSettlement.concluirAberturasExpiradas(profile, 200)
    assert(earned == 3500, "renda offline deve começar somente após a abertura real")
    assert(
        profile.Pedestals["1"].State == "Displayed" and profile.Pedestals["1"].OpenCompleteAt == 0,
        "timer vencido deve concluir"
    )
    assert(profile.Pedestals["2"].State == "Opening", "timer futuro deve permanecer bloqueado")
    assert(profile.Pedestals["3"].State == "Displayed", "pedestal exposto não deve ser alterado")
end

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Esquema = require(Armazenamento.Shared.Data.ProfileSchema)

return function()
    local novo = Esquema.criarPadrao(100)
    assert(novo.Equipment.EspadasDesbloqueadas.StarterSword)
    assert(not novo.Equipment.EspadasDesbloqueadas.UpgradedSword)
    local antigo = Esquema.sanitizar({ Equipment = { WeaponLevel = 2 }, Cash = 123 }, 100)
    assert(antigo.Equipment.EspadasDesbloqueadas.StarterSword)
    assert(antigo.Equipment.EspadasDesbloqueadas.UpgradedSword)
    assert(antigo.Cash == 123)
    local oficina =
        Esquema.sanitizar({ Equipment = { WeaponLevel = 1 }, Upgrades = { Workshop = 1 } }, 100)
    assert(oficina.Equipment.EspadasDesbloqueadas.UpgradedSword)
    local trocada = Esquema.sanitizar({
        Equipment = {
            WeaponLevel = 1,
            EspadasDesbloqueadas = {
                StarterSword = false,
                UpgradedSword = true,
                Inexistente = true,
            },
        },
    }, 100)
    assert(trocada.Equipment.WeaponLevel == 1)
    assert(trocada.Equipment.EspadasDesbloqueadas.StarterSword)
    assert(trocada.Equipment.EspadasDesbloqueadas.UpgradedSword)
    assert(trocada.Equipment.EspadasDesbloqueadas.Inexistente == nil)
    local reentrada = Esquema.sanitizar(trocada, 200)
    assert(reentrada.Equipment.EspadasDesbloqueadas.UpgradedSword)
    return true
end

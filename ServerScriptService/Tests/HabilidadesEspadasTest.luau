--!strict

return function(dependencias: any?)
    local Regras = if dependencias
        then dependencias.Regras
        else require(game.ReplicatedStorage.Shared.Combat.RegrasHabilidadesEspadas)
    local Catalogo = if dependencias
        then dependencias.Catalogo
        else require(game.ReplicatedStorage.Shared.Config.ConfiguracaoHabilidadesEspadas)
    local Armas = require(game.ReplicatedStorage.Shared.Definitions.WeaponDefinitions)
    local conjunto = Catalogo.StarterSword
    local Dash = require(game.ReplicatedStorage.Shared.Combat.RegrasDash)
    assert(conjunto.OndaCortes.PerfilDash == "Frente")
    assert(conjunto.OndaCortes.Distancia == Dash.ObterDistancia("Frente"))
    assert(conjunto.OndaCortes.DuracaoAvanco == Dash.ObterDuracaoImpulso("Frente"))
    assert(conjunto.CorteRapido.Distancia == conjunto.OndaCortes.Distancia)
    assert(conjunto.CorteRapido.DuracaoAvanco == 0.2)
    assert(math.abs(conjunto.CorteRapido.Distancia / 0.2 - 102.75) < 0.001)
    for _, nome in
        {
            "AvancoOnda",
            "SequenciaOnda",
            "RecuperacaoOnda",
            "PreparacaoRapida",
            "DisparoRapido",
            "CorteVendaval",
        }
    do
        assert(
            type(Catalogo.Animacoes[nome]) == "string"
                and Catalogo.Animacoes[nome]:match("^rbxassetid://%d+$"),
            "Clipe publicado ausente: " .. nome
        )
    end

    assert(Regras.ProgressoCarga(9, 10, 2) == 0, "Carga não deve ser negativa")
    assert(Regras.ProgressoCarga(11, 10, 2) == 0.5, "Carga intermediária")
    assert(Regras.ProgressoCarga(12, 10, 2) == 1, "Máximo exato aos dois segundos")
    assert(Regras.ProgressoCarga(30, 10, 2) == 1, "Segurar não ultrapassa o máximo")
    assert(Regras.DanoCarregado(0, 5, 12) == 5)
    assert(Regras.DanoCarregado(0.5, 5, 12) == 8.5)
    assert(Regras.DanoCarregado(1, 5, 12) == 12)
    assert(Regras.DanoCarregado(9, 5, 12) == 12)

    local guardado = Regras.GuardarCombo(3, 101, 100.25)
    local etapa, prazo = Regras.RestaurarCombo(guardado, 150)
    assert(etapa == 3 and prazo == 150.75, "Z deve pausar a janela, sem avançar o M1")
    local expirado = Regras.GuardarCombo(3, 100, 100.25)
    etapa, prazo = Regras.RestaurarCombo(expirado, 150)
    assert(etapa == 0 and prazo == 0, "Z não ressuscita combo expirado")
    assert(not Regras.InterrompeSequencia({ Basico = true }), "M1 comum não interrompe Z")
    assert(not Regras.InterrompeSequencia({ Habilidade = "CorteRapido" }), "X não interrompe Z")
    assert(Regras.InterrompeSequencia({ Finalizador = true }), "Finalizador interrompe Z")
    assert(Regras.InterrompeSequencia({ InterrupcaoForte = true }), "C interrompe Z")
    assert(not Regras.PodeAtingir(true, "OndaCortes"))
    assert(not Regras.PodeAtingir(true, "CorteRapido"))
    assert(Regras.PodeAtingir(true, "CorteVendaval"))

    local espada = Armas.ObterPorId("StarterSword")
    local danoBasico = 0
    for _, golpe in espada.Combo.Hits do
        assert(golpe.Damage == 4)
        danoBasico += golpe.Damage
    end
    assert(
        danoBasico
                + conjunto.OndaCortes.Cortes * conjunto.OndaCortes.Dano
                + conjunto.CorteRapido.DanoMaximo
                + conjunto.CorteVendaval.Dano
            == 55
    )
    assert(
        conjunto.OndaCortes.Recarga == 12
            and conjunto.CorteRapido.Recarga == 10
            and conjunto.CorteVendaval.Recarga == 8,
        "Recargas independentes"
    )
    assert(Armas.ObterPorId("UpgradedSword").Damage == 28, "Espada Aprimorada preservada")
end

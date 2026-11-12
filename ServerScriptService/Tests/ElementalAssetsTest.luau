--!strict

return function()
    local catalogo = require(game.ReplicatedStorage.Shared.Config.CatalogoElemental)
    local configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental)
    local modelo = game.ServerStorage.Content.Props.Creatures.CaveGuardian
    assert(modelo.PrimaryPart == modelo:FindFirstChild("HumanoidRootPart"))
    assert(
        math.abs(modelo:GetScale() - 1) < 0.000001,
        "Escala residual do FBX reduz as animações publicadas em studs"
    )
    assert(modelo:FindFirstChildOfClass("Humanoid") and modelo:GetAttribute("VersaoElemental") == 1)
    local ossos = 0
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("Bone") then
            ossos += 1
        end
    end
    assert(ossos == 145)
    for lado, nome in configuracao.ClipesDash do
        local curva = catalogo.Deslocamentos[nome]
        local deslocamento = curva[#curva].Posicao[1]
        assert(
            (lado == "Esquerda" and deslocamento < 0) or (lado == "Direita" and deslocamento > 0),
            "Eixo lateral do dash invertido"
        )
    end
    for _, nome in configuracao.Clipes do
        local animacao =
            game.ReplicatedStorage.Shared.Animations.Monsters.CaveGuardian:FindFirstChild(nome) :: Animation?
        assert(animacao and animacao.AnimationId == catalogo.Identificadores[nome], nome)
    end
    for indice, etapa in configuracao.Combo do
        assert(catalogo.Duracoes[etapa.Nome] == (if indice == 4 then 1.5 else 1))
        local trajetoria = catalogo.Trajetorias[etapa.Nome]
        assert(#trajetoria == math.round(etapa.Duracao * 30) + 1)
        assert(etapa.Aceleracao < etapa.Impacto and etapa.Impacto < etapa.Duracao)
    end
    local definicao =
        require(game.ReplicatedStorage.Shared.Definitions.EnemyDefinitions).ObterPorId(
            "CaveGuardian"
        )
    assert(
        definicao.MaxHealth == 1000 and definicao.Damage == 15 and definicao.LootTableId == "Tier3"
    )
end

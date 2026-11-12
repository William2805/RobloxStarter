--!strict

return function(catalogoInformado: any?)
    local catalogo = catalogoInformado
        or require(game.ReplicatedStorage.Shared.Config.CatalogoElemental)
    local fontes = game.ServerStorage.AnimacoesFonte.ElementalReacoes
    local animacoes = game.ReplicatedStorage.Shared.Animations.Monsters.CaveGuardian
    local modelo = game.ServerStorage.Content.Props.Creatures.CaveGuardian
    local malha = modelo:FindFirstChild("Rocha_Elemental", true)
    assert(malha)

    for _, nome in { "Reacao_Golpe_Leve", "Reacao_Golpe_Forte", "Guarda_Combate" } do
        local sequencia = fontes:FindFirstChild(nome) :: KeyframeSequence
        local animacao = animacoes:FindFirstChild(nome) :: Animation
        assert(sequencia and animacao)
        assert(animacao.AnimationId == catalogo.Identificadores[nome])
        assert(sequencia.Priority == Enum.AnimationPriority.Action2)
        assert(sequencia.Loop == (nome == "Guarda_Combate"))
        local quadros = sequencia:GetKeyframes()
        table.sort(quadros, function(primeiro, segundo)
            return primeiro.Time < segundo.Time
        end)
        assert(#quadros == math.round(catalogo.Duracoes[nome] * 30) + 1)
        assert(math.abs(quadros[#quadros].Time - catalogo.Duracoes[nome]) < 0.00001)
        local primeiro = quadros[1]
        local ultimo = quadros[#quadros]
        for _, osso in malha:GetDescendants() do
            if osso:IsA("Bone") then
                local entrada = primeiro:FindFirstChild(osso.Name, true) :: Pose
                local saida = ultimo:FindFirstChild(osso.Name, true) :: Pose
                assert(entrada and saida, nome .. ": osso ausente " .. osso.Name)
                assert((entrada.CFrame.Position - saida.CFrame.Position).Magnitude < 0.0001)
            end
        end
        for indice, quadro in quadros do
            local raiz = quadro:FindFirstChild("Root", true) :: Pose
            assert(raiz and raiz.CFrame.Position.Magnitude < 0.0001, "Nao duplicar recuo visual")
            if indice % 6 == 0 then
                task.wait()
            end
        end
        if nome ~= "Guarda_Combate" then
            local curva = catalogo.Deslocamentos[nome]
            assert(#curva == #quadros and curva[1].Posicao[3] == 0)
            assert(curva[#curva].Posicao[3] > 0, "O servidor precisa da curva de recuo")
            for indice = 2, #curva do
                assert(curva[indice].Posicao[3] >= curva[indice - 1].Posicao[3])
            end
        end
    end
end

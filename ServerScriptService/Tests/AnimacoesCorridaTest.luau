--!strict

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)

return function()
    local fontes = game.ServerStorage.AnimacoesFonte.CorridaR6
    local catalogo = game.ReplicatedStorage.Shared.Animations.Player.CorridaR6
    for nome, chave in
        {
            Corrida_Livre = "corrida_livre",
            Corrida_Espada = "corrida_espada",
            Corrida_Bau = "corrida_bau",
        }
    do
        local perfil = Configuracao.Movimento[chave]
        local sequencia = fontes[nome]
        assert(catalogo[chave].AnimationId == perfil.Id)
        assert(
            sequencia.Loop
                and sequencia.Priority
                    == (if nome == "Corrida_Bau"
                        then Enum.AnimationPriority.Action
                        else Enum.AnimationPriority.Movement)
        )
        local quadros = sequencia:GetKeyframes()
        table.sort(quadros, function(a, b)
            return a.Time < b.Time
        end)
        assert(#quadros >= 3 and math.abs(quadros[#quadros].Time - perfil.Duracao) < 0.00001)
        for _, quadro in quadros do
            local raiz = quadro:FindFirstChild("HumanoidRootPart") :: Pose
            assert(raiz and raiz.Weight == 0)
            assert(not quadro:FindFirstChild("Handle", true), "A espada deve seguir a mao")
            for _, nomeParte in
                { "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
            do
                local pose = quadro:FindFirstChild(nomeParte, true) :: Pose
                assert(
                    pose and pose.Weight == 1,
                    "Locomocao precisa manter os seis canais corporais"
                )
            end
        end
        for _, pose in quadros[1]:GetDescendants() do
            if pose:IsA("Pose") then
                local ultima = quadros[#quadros]:FindFirstChild(pose.Name, true) :: Pose
                assert(
                    (pose.CFrame.Position - ultima.CFrame.Position).Magnitude < 0.02,
                    "Loop sem salto de posicao"
                )
                local _, angulo = pose.CFrame:ToObjectSpace(ultima.CFrame):ToAxisAngle()
                assert(math.abs(angulo) < 0.02, "Loop sem salto de rotacao")
            end
        end
        if nome == "Corrida_Bau" then
            assert(
                perfil.Duracao == 0.75 and #quadros == 19,
                "Transporte preserva o clipe aprovado"
            )
        else
            assert(math.abs(perfil.Duracao - 8 / 15) < 0.00001, "Corrida conserva a cadencia do R6")
            local inicio = quadros[1]:FindFirstChild("Right Leg", true) :: Pose
            local oposta =
                quadros[math.ceil(#quadros / 2)]:FindFirstChild("Right Leg", true) :: Pose
            local _, angulo = inicio.CFrame:ToObjectSpace(oposta.CFrame):ToAxisAngle()
            assert(math.abs(angulo) > math.rad(60), "Passada deve ter amplitude")
        end
    end
end

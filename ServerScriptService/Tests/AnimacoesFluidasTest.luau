--!strict

return function()
    local fontes = game.ServerStorage.AnimacoesFonte.CombateFluidoR6
    local avanco = fontes.Dash_Avanco:GetKeyframes()
    local golpe = fontes.Dash_Golpe:GetKeyframes()
    table.sort(avanco, function(a, b)
        return a.Time < b.Time
    end)
    table.sort(golpe, function(a, b)
        return a.Time < b.Time
    end)
    for _, pose in avanco[#avanco]:GetDescendants() do
        if pose:IsA("Pose") then
            local proxima = golpe[1]:FindFirstChild(pose.Name, true) :: Pose
            assert(proxima, "Frontal deve manter os mesmos canais entre fases")
            local diferenca = pose.CFrame:ToObjectSpace(proxima.CFrame)
            local _, angulo = diferenca:ToAxisAngle()
            assert(
                diferenca.Position.Magnitude < 0.001 and math.abs(angulo) < 0.001,
                "Frontal nao deve saltar de pose no contato"
            )
        end
    end
    for _, nome in { "walk", "walk_espada", "corrida_livre", "corrida_espada" } do
        local sequencia = fontes[nome]
        assert(sequencia.Loop and sequencia.Priority == Enum.AnimationPriority.Movement)
    end
    local costas = fontes.Dash_Tras:GetKeyframes()
    local raizRig = game.StarterPlayer.StarterCharacter.HumanoidRootPart.RootJoint
    for _, quadro in costas do
        local torso = quadro:FindFirstChild("Torso", true) :: Pose
        local mundo = raizRig.C0 * torso.CFrame * raizRig.C1:Inverse()
        assert(mundo.UpVector:Dot(Vector3.yAxis) > 0.9, "Backdash nao deve rolar")
        assert(
            mundo.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.9,
            "Backdash deve continuar olhando para frente"
        )
    end
end

--!strict

-- Regressao das frestas triangulares e do piso coplanar mostrado na revisao visual.

return function()
    local caverna = workspace.RUM_MVP.CaveSector
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { caverna }
    parametros.RespectCanCollide = true
    for _, inicio in
        { Vector3.new(0, -12, -304), Vector3.new(66, -24, -366), Vector3.new(66, -12, -330) }
    do
        for z = -2, 2, 0.5 do
            for _, altura in { 0.5, 2, 4, 8, 14 } do
                for _, lado in { -1, 1 } do
                    local ponto = origem * (inicio + Vector3.new(0, altura, z))
                    local parede =
                        workspace:Raycast(ponto, origem.RightVector * lado * 16, parametros)
                    assert(parede, `Fresta na transicao da escada: {inicio}, {z}, {altura}, {lado}`)
                end
            end
        end
    end
    for _, sala in caverna.RedeExploracao:GetChildren() do
        if sala:IsA("Model") and sala:FindFirstChild("PisoCircular") then
            local piso = sala.PisoCircular :: BasePart
            for _, boca in sala:GetChildren() do
                if boca:IsA("BasePart") and boca.Name == "PisoDaBoca" then
                    local topoPiso = piso.Position.Y + piso.Size.X / 2
                    local topoBoca = boca.Position.Y + boca.Size.Y / 2
                    assert(topoBoca - topoPiso >= 0.02, "Piso da boca coplanar com a camara")
                    assert(topoBoca - topoPiso < 0.11, "Desnivel excessivo na boca")
                end
            end
        end
    end
    local paredes = {}
    for _, peca in caverna.MinaAbandonada:GetDescendants() do
        if peca:IsA("BasePart") and peca.Name == "ParedeCorredor" then
            local chave = tostring(peca.CFrame) .. tostring(peca.Size)
            assert(not paredes[chave], "Parede identica duplicada")
            paredes[chave] = true
        end
    end
    if game:GetService("RunService"):IsRunning() then
        assert(
            not workspace:FindFirstChild("PreviaSalasMina"),
            "Previa coexistindo com salas reais"
        )
    else
        -- PreviaSalasMina foi removida de propósito (PreparadorNevoaChefe.MontarPrevia):
        -- salas antigas existem só nas arenas afastadas. A prévia válida é PreviaPortasChefes.
        local previa = workspace:FindFirstChild("PreviaPortasChefes")
        -- Uma previa por socket dentro da caverna; a quantidade acompanha o mapa.
        local sockets = 0
        for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
            if ponto:IsA("BasePart") and ponto:IsDescendantOf(caverna) then
                sockets += 1
            end
        end
        assert(
            previa and sockets >= 5 and #previa:GetChildren() == sockets,
            "Arenas sem previa no editor"
        )
    end
end

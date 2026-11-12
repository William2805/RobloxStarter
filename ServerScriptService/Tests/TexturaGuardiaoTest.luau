--!strict

return function()
    local modelo = game.ServerStorage.Content.Props.Creatures.CaveGuardian
    local quantidade = 0
    for _, malha in modelo:GetDescendants() do
        if malha:IsA("MeshPart") then
            assert(
                not malha:FindFirstChildOfClass("SurfaceAppearance"),
                "Guardiao sem mapas fisicos nao pode depender do TexturePack PBR que ocultava sua cor"
            )
            assert(malha:GetAttribute("MaterialCorDireta") == true)
            local catalogo = require(game.ReplicatedStorage.Shared.Config.CatalogoElemental)
            assert(
                malha.TextureID == malha:GetAttribute("TexturaCorOriginal")
                    and malha.TextureID == catalogo.Identificadores.Atlas_Elemental,
                "Atlas revisado do elemental ausente"
            )
            quantidade += 1
        end
    end
    assert(quantidade > 0)
end

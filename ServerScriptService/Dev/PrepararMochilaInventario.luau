--!strict

-- Aplicação em Edit após importar o GLB; não modifica objetos do mapa.
local Preparador = {}

local cores = {
    ["Corpo/Cube"] = Vector3.new(0.085, 0.031, 0.014),
    ["Corpo/Cube2"] = Vector3.new(0.16, 0.065, 0.026),
    ["Corpo/Cube3"] = Vector3.new(0.52, 0.35, 0.17),
    ["Corpo/Cube4"] = Vector3.new(0.46, 0.25, 0.07),
    ["Tampa/Cube.030"] = Vector3.new(0.46, 0.25, 0.07),
    ["Tampa/Cube.0302"] = Vector3.new(0.16, 0.065, 0.026),
    ["Tampa/Cube.0303"] = Vector3.new(0.085, 0.031, 0.014),
    ["Alca/Cube.025"] = Vector3.new(0.085, 0.031, 0.014),
}

local function converterCanal(valor: number): number
    return if valor <= 0.0031308 then valor * 12.92 else 1.055 * valor ^ (1 / 2.4) - 0.055
end

function Preparador.Aplicar(): any
    local modelo = game.ReplicatedStorage:FindFirstChild("MochilaInventario") :: Model
    assert(modelo and modelo:IsA("Model"), "Importe a mochila antes de preparar")
    local quadro, tamanho = modelo:GetBoundingBox()
    modelo.WorldPivot = quadro
    modelo:PivotTo(CFrame.identity)
    modelo:ScaleTo(modelo:GetScale() * 1.37 / tamanho.Y)

    local quantidade = 0
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("BasePart") then
            local chave = (objeto.Parent :: Instance).Name .. "/" .. objeto.Name
            local cor = cores[chave]
            assert(cor, "Material sem correspondência: " .. chave)
            objeto.Color =
                Color3.new(converterCanal(cor.X), converterCanal(cor.Y), converterCanal(cor.Z))
            objeto.Material = if chave:find("Cube4") or chave == "Tampa/Cube.030"
                then Enum.Material.Metal
                else Enum.Material.Fabric
            objeto.Anchored = true
            objeto.CanCollide = false
            objeto.CanTouch = false
            objeto.CanQuery = false
            quantidade += 1
        end
    end
    modelo:SetAttribute("PreparadaInventario", true)
    game:GetService("ChangeHistoryService"):SetWaypoint("Preparar mochila do inventário")
    local _, dimensoes = modelo:GetBoundingBox()
    return { Pecas = quantidade, Tamanho = tostring(dimensoes) }
end

return Preparador

--!strict

-- Aplicacao explicita no editor. Nao reconstrui bases, borda ou caverna.
local armazenamento = game:GetService("ServerStorage")

local PaisagismoExterior = {}

local function criarPeca(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    cor: Color3,
    material: Enum.Material
): Part
    local peca = Instance.new("Part")
    peca.Name, peca.Size, peca.CFrame = nome, tamanho, quadro
    peca.Color, peca.Material = cor, material
    peca.Anchored, peca.CanTouch = true, false
    peca.TopSurface, peca.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    peca.Parent = pai
    return peca
end

local function clonarVegetacao(
    fonte: Model,
    pai: Instance,
    origem: CFrame,
    posicao: Vector3,
    altura: number,
    giro: number,
    nome: string
): Model
    local copia = fonte:Clone()
    copia.Name = nome
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("LuaSourceContainer") then
            objeto:Destroy()
        elseif objeto:IsA("BasePart") then
            objeto.Anchored, objeto.CanCollide, objeto.CanTouch = true, false, false
            objeto.CanQuery = false
            if objeto.Name:find("Canopy") then
                objeto.Color = Color3.fromRGB(146, 185, 111)
            end
        end
    end
    local _, tamanho = copia:GetBoundingBox()
    copia:ScaleTo(copia:GetScale() * altura / tamanho.Y)
    copia:PivotTo(origem * CFrame.new(posicao) * CFrame.Angles(0, giro, 0))
    local quadro, dimensoes = copia:GetBoundingBox()
    local fundo = origem:PointToObjectSpace(quadro.Position).Y - dimensoes.Y / 2
    copia:PivotTo(copia:GetPivot() + origem.UpVector * (posicao.Y - fundo - 0.12))
    copia.Parent = pai
    return copia
end

function PaisagismoExterior.Aplicar()
    assert(not game:GetService("RunService"):IsRunning(), "Aplique o paisagismo somente no editor")
    local mundo = workspace:FindFirstChild("RUM_MVP") :: Model
    assert(mundo, "Mundo ausente")
    local origem = require(script.Parent.HubLayout).ResolverOrigem(mundo)
    local catalogo = armazenamento:FindFirstChild("CatalogoArvoresExterior") :: any
    assert(catalogo, "Importe o catalogo 79689531752352 para ServerStorage")
    -- Translada os modelos inteiros: spawns, pedestais, zonas e rotulos acompanham cada base.
    for _, base in mundo.Bases:GetChildren() do
        if base:IsA("Model") then
            local identificador = base:GetAttribute("BaseSlotId")
            if typeof(identificador) == "number" and identificador >= 1 and identificador <= 10 then
                if not base:GetAttribute("QuadroAntesPaisagismo") then
                    base:SetAttribute("QuadroAntesPaisagismo", base:GetPivot())
                end
                local x: number
                local z: number
                if identificador <= 8 then
                    x = if identificador <= 4 then -142 else 142
                    z = -112 + ((identificador - 1) % 4) * 78
                else
                    x, z = if identificador == 9 then -62 else 62, 181
                end
                local pivo = base:GetPivot()
                local atual = origem:PointToObjectSpace(pivo.Position)
                base:PivotTo(
                    pivo + origem:VectorToWorldSpace(Vector3.new(x - atual.X, 0, z - atual.Z))
                )
            end
        end
    end
    local anterior = mundo:FindFirstChild("ExteriorPaisagismo")
    if anterior then
        anterior:Destroy()
    end
    local exterior = Instance.new("Model")
    exterior.Name = "ExteriorPaisagismo"
    exterior:SetAttribute("VersaoPaisagismo", 1)
    exterior.Parent = mundo
    local vegetacao = Instance.new("Folder")
    vegetacao.Name, vegetacao.Parent = "Vegetacao", exterior
    local detalhes = Instance.new("Folder")
    detalhes.Name, detalhes.Parent = "Detalhes", exterior
    local aleatorio = Random.new(2601026)
    local pontos = {}
    for _, lado in { -1, 1 } do
        for _, z in { -148, -73, 5, 83, 156, 191 } do
            table.insert(pontos, Vector3.new(lado * aleatorio:NextNumber(181, 187), 0, z))
        end
        for _, z in { -146, -73, 5, 83, 145 } do
            table.insert(pontos, Vector3.new(lado * 64, 0, z))
        end
    end
    for _, x in { -128, -16, 112 } do
        table.insert(pontos, Vector3.new(x, 0, 198))
    end
    local substituidor = require(script.Parent.SubstituidorArvoresExterior)
    for indice, ponto in pontos do
        substituidor.CriarArvore(
            vegetacao,
            origem,
            ponto,
            aleatorio:NextNumber(24, 37),
            aleatorio:NextNumber(0, math.pi * 2),
            "Arvore_" .. indice,
            indice
        )
        if indice % 6 == 0 then
            task.wait()
        end
    end

    local function podeDecorar(x: number, z: number): boolean
        if math.abs(x) < 12 or Vector2.new(x, z + 15).Magnitude < 38 then
            return false
        end
        for _, faixa in { -112, -34, 44, 122 } do
            if math.abs(z - faixa) < 8 and math.abs(x) < 125 then
                return false
            end
        end
        for _, faixa in { -112, -34, 44, 122 } do
            if math.abs(x) > 115 and math.abs(x) < 170 and math.abs(z - faixa) < 24 then
                return false
            end
        end
        if math.abs(x) < 88 and math.abs(x) > 34 and z > 156 and z < 205 then
            return false
        end
        if math.abs(x) < 70 and math.abs(z - 170) < 8 then
            return false
        end
        if z < -115 and math.abs(x) < 60 then
            return false
        end
        return true
    end
    for indice = 1, 70 do
        local x, z = aleatorio:NextNumber(-192, 192), aleatorio:NextNumber(-160, 190)
        if podeDecorar(x, z) then
            if indice % 2 == 0 then
                clonarVegetacao(
                    catalogo.Models_Bushes.Models.Bush_03,
                    vegetacao,
                    origem,
                    Vector3.new(x, 0, z),
                    aleatorio:NextNumber(2.5, 4.5),
                    aleatorio:NextNumber(0, 6.28),
                    "Arbusto"
                )
            else
                local pedra = criarPeca(
                    detalhes,
                    "PedraMusgosa",
                    Vector3.new(
                        aleatorio:NextNumber(2, 5),
                        aleatorio:NextNumber(0.7, 2),
                        aleatorio:NextNumber(2, 4)
                    ),
                    origem
                        * CFrame.new(x, 0.3, z)
                        * CFrame.Angles(0.1, aleatorio:NextNumber(0, 6.28), 0.2),
                    Color3.fromRGB(103, 113, 96),
                    Enum.Material.Rock
                )
                pedra.CanCollide, pedra.CanQuery = false, false
            end
        end
    end
    -- O acabamento concentra os caminhos, postes autorais, grama realista e vento.
    local acabamento = require(script.Parent.AcabamentoExterior).Aplicar(mundo, origem)
    substituidor.AdicionarArvores(mundo, origem)
    return {
        Arvores = #pontos,
        MacicosGrama = acabamento.MacicosGrama,
        PostesCristal = acabamento.PostesCristal,
        Instancias = #exterior:GetDescendants(),
    }
end

return PaisagismoExterior

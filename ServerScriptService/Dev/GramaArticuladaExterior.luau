--!strict

local armazenamento = game:GetService("ServerStorage")
local etiquetas = game:GetService("CollectionService")

local GramaArticuladaExterior = {}

function GramaArticuladaExterior.PodeReceberFolhagem(x: number, z: number): boolean
    if x < -197 or x > 193 or z < -165 or z > 204 then
        return false
    end
    if math.abs(x) < 9 and z < 164 then
        return false
    end
    if Vector2.new(x, z + 15).Magnitude < 35 then
        return false
    end
    for _, faixa in { -112, -34, 44, 122 } do
        if math.abs(z - faixa) < 6 and math.abs(x) < 124 then
            return false
        end
        if math.abs(math.abs(x) - 142) < 25 and math.abs(z - faixa) < 21 then
            return false
        end
    end
    if math.abs(z - 156) < 7 and math.abs(x) < 68 then
        return false
    end
    if math.abs(math.abs(x) - 62) < 26 and z > 150 and z < 203 then
        return false
    end
    if z < -119 and math.abs(x) < 61 then
        return false
    end
    return true
end

function GramaArticuladaExterior.Aplicar(exteriorFornecido: Model?, origemFornecida: CFrame?)
    assert(not game:GetService("RunService"):IsRunning(), "Aplique a grama somente no editor")
    local mundo = workspace.RUM_MVP
    local exterior = exteriorFornecido or mundo.ExteriorPaisagismo
    local origem = origemFornecida or require(script.Parent.HubLayout).ResolverOrigem(mundo)
    -- GrassCard fica a direita no recurso original. A variante Studio nao e clonada.
    local catalogo = armazenamento:FindFirstChild("CatalogoGramaArticulada") :: any
    assert(catalogo, "Importe o recurso SkinnedGrass 87377915371959")
    local fonte = catalogo.SkinnedGrass.GrassCard.Models.Model :: Model
    local pasta = Instance.new("Folder")
    pasta.Name = "GramaArticuladaNova"
    pasta:SetAttribute("IdentificadorRecursoOrigem", 87377915371959)
    pasta:SetAttribute("VarianteSelecionada", "GrassCardDireita")
    pasta:SetAttribute("OrigemSuperficie", origem)
    pasta.Parent = exterior
    local aleatorio = Random.new(873779)
    local quantidade, ossosVisiveis, ossosOcultos = 0, 0, 0
    local lote = Instance.new("Folder")
    lote.Name = "Canteiro"
    for x = -191, 191, 12 do
        for z = -159, 198, 12 do
            local posicao = Vector3.new(x, 0, z)
            local pontosValidos = 0
            for _, deslocamento in
                {
                    Vector2.zero,
                    Vector2.new(-5, -5),
                    Vector2.new(-5, 5),
                    Vector2.new(5, -5),
                    Vector2.new(5, 5),
                }
            do
                if
                    GramaArticuladaExterior.PodeReceberFolhagem(
                        x + deslocamento.X,
                        z + deslocamento.Y
                    )
                then
                    pontosValidos += 1
                end
            end
            if pontosValidos == 0 then
                continue
            end
            local copia = fonte:Clone()
            copia.Name = "TapeteGramaArticulada"
            copia.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
            copia:ScaleTo(copia:GetScale() * 0.88)
            copia:PivotTo(
                origem
                    * CFrame.new(posicao + Vector3.new(0, -0.05, 0))
                    * CFrame.Angles(0, aleatorio:NextInteger(0, 3) * math.pi / 2, 0)
            )
            local malha = copia:FindFirstChildWhichIsA("MeshPart") :: MeshPart
            malha.Name = "FolhagemArticulada"
            malha.Anchored, malha.CanCollide, malha.CanTouch, malha.CanQuery =
                true, false, false, false
            malha.CastShadow = false
            local superficie = malha:FindFirstChildOfClass("SurfaceAppearance")
            if superficie then
                local variacao = aleatorio:NextNumber(0.92, 1.06)
                superficie.Color = Color3.fromRGB(84 * variacao, 147 * variacao, 83 * variacao)
            end
            local visiveisNoTapete = 0
            for _, objeto in copia:GetDescendants() do
                if objeto:IsA("LuaSourceContainer") then
                    objeto:Destroy()
                elseif objeto:IsA("Bone") then
                    objeto:SetAttribute("QuadroOriginalFolhagem", objeto.CFrame)
                    local ponto = origem:PointToObjectSpace(objeto.WorldPosition)
                    if GramaArticuladaExterior.PodeReceberFolhagem(ponto.X, ponto.Z) then
                        objeto.Transform = CFrame.identity
                        visiveisNoTapete += 1
                    else
                        objeto.CFrame = objeto.CFrame * CFrame.new(0, -40, 0)
                        objeto.Transform = CFrame.identity
                        objeto:SetAttribute("OcultoNoCaminho", true)
                        ossosOcultos += 1
                    end
                end
            end
            if visiveisNoTapete > 0 then
                ossosVisiveis += visiveisNoTapete
                copia:SetAttribute("CentroFolhagem", origem:PointToWorldSpace(posicao))
                etiquetas:AddTag(copia, "GramaArticuladaExterior")
                copia.Parent = lote
                quantidade += 1
            else
                copia:Destroy()
            end
            if quantidade > 0 and quantidade % 8 == 0 and #lote:GetChildren() > 0 then
                lote.Parent = pasta
                lote = Instance.new("Folder")
                lote.Name = "Canteiro"
                task.wait()
            end
        end
    end
    lote.Parent = pasta
    -- A substituicao so ocorre depois de preparar os novos tapetes.
    for _, nome in { "GramaRealista", "GramaArticulada" } do
        local anterior = exterior:FindFirstChild(nome)
        if anterior then
            anterior:Destroy()
        end
    end
    pasta.Name = "GramaArticulada"
    GramaArticuladaExterior.AjustarDensidade(exterior, origem)
    local previa = workspace:FindFirstChild("PreviaGramaArticulada")
    if previa then
        previa:Destroy()
    end
    return { Tapetes = quantidade, OssosVisiveis = ossosVisiveis, OssosOcultos = ossosOcultos }
end

local function distanciaRetangulo(
    x: number,
    z: number,
    centroX: number,
    centroZ: number,
    metadeX: number,
    metadeZ: number
): number
    return Vector2.new(
        math.max(math.abs(x - centroX) - metadeX, 0),
        math.max(math.abs(z - centroZ) - metadeZ, 0)
    ).Magnitude
end

local function distanciaCaminhos(x: number, z: number): number
    local distancia = math.min(
        distanciaRetangulo(x, z, 0, 16.5, 7, 143.5),
        math.max(Vector2.new(x, z + 15).Magnitude - 33, 0)
    )
    for _, lado in { -1, 1 } do
        for _, faixa in { -112, -34, 44, 122 } do
            distancia = math.min(distancia, distanciaRetangulo(x, z, lado * 64, faixa, 58, 4))
        end
        distancia = math.min(distancia, distanciaRetangulo(x, z, lado * 34, 156, 28, 4))
    end
    return distancia
end

-- Reduz somente as bordas e os entornos dos postes, sem recriar o terreno.
function GramaArticuladaExterior.AjustarDensidade(
    exteriorFornecido: Model?,
    origemFornecida: CFrame?
)
    assert(not game:GetService("RunService"):IsRunning(), "Ajuste a grama somente no editor")
    local mundo = workspace.RUM_MVP
    local exterior = exteriorFornecido or mundo.ExteriorPaisagismo
    local origem = origemFornecida or require(script.Parent.HubLayout).ResolverOrigem(mundo)
    local postes = {}
    for _, poste in exterior.PostesCristal:GetChildren() do
        local coluna = poste:FindFirstChild("EstruturaMadeira", true)
        if coluna and coluna:IsA("BasePart") then
            local ponto = origem:PointToObjectSpace(coluna.Position)
            table.insert(postes, Vector2.new(ponto.X, ponto.Z))
        end
    end
    local reduzidos, rebaixados, avaliados = 0, 0, 0
    for _, canteiro in exterior.GramaArticulada:GetChildren() do
        for _, objeto in canteiro:GetDescendants() do
            if not objeto:IsA("Bone") then
                continue
            end
            local original = objeto:GetAttribute("QuadroOriginalFolhagem")
            if typeof(original) ~= "CFrame" then
                original = objeto.CFrame
                objeto:SetAttribute("QuadroOriginalFolhagem", original)
            end
            if objeto:GetAttribute("OcultoNoCaminho") then
                objeto.CFrame = (original :: CFrame) * CFrame.new(0, -40, 0)
                objeto.Transform = CFrame.identity
            else
                local pai = objeto.Parent :: BasePart
                local ponto =
                    origem:PointToObjectSpace((pai.CFrame * (original :: CFrame)).Position)
                local distanciaPoste = math.huge
                for _, poste in postes do
                    distanciaPoste =
                        math.min(distanciaPoste, (Vector2.new(ponto.X, ponto.Z) - poste).Magnitude)
                end
                local pertoCaminho = distanciaCaminhos(ponto.X, ponto.Z) < 5
                local pertoPoste = distanciaPoste < 6.5
                local chance = if pertoPoste then 0.45 elseif pertoCaminho then 0.35 else 0
                local amostra = (math.sin(ponto.X * 12.9898 + ponto.Z * 78.233) * 43758.5453) % 1
                local ocultar = distanciaPoste < 2 or amostra < chance
                local rebaixo = if pertoPoste then 0.4 elseif pertoCaminho then 0.25 else 0
                objeto:SetAttribute("OcultoPorDensidade", if ocultar then true else nil)
                objeto:SetAttribute("RebaixoFolhagem", if rebaixo > 0 then rebaixo else nil)
                objeto.CFrame = (original :: CFrame)
                    * CFrame.new(0, if ocultar then -40 else -rebaixo, 0)
                objeto.Transform = CFrame.identity
                if ocultar then
                    reduzidos += 1
                elseif rebaixo > 0 then
                    rebaixados += 1
                end
                avaliados += 1
            end
        end
        task.wait()
    end
    return {
        FolhagensReduzidas = reduzidos,
        FolhagensRebaixadas = rebaixados,
        FolhagensAvaliadas = avaliados,
    }
end

return GramaArticuladaExterior

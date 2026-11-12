--!strict

local armazenamento = game:GetService("ServerStorage")
local etiquetas = game:GetService("CollectionService")

local AcabamentoExterior = {}

local function criarPiso(
    pai: Instance,
    origem: CFrame,
    nome: string,
    x: number,
    z: number,
    largura: number,
    comprimento: number,
    topo: number,
    material: Enum.Material,
    cor: Color3
): Part
    local peca = Instance.new("Part")
    peca.Name, peca.Size = nome, Vector3.new(largura, 0.12, comprimento)
    peca.CFrame = origem * CFrame.new(x, topo - 0.06, z)
    peca.Anchored, peca.CanTouch = true, false
    peca.Material, peca.Color = material, cor
    peca.TopSurface, peca.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    peca:SetAttribute("AlturaSuperficie", topo)
    peca.Parent = pai
    return peca
end

local function corrigirCaminhos(exterior: Model, origem: CFrame)
    local anterior = exterior:FindFirstChild("Caminhos")
    if anterior then
        anterior:Destroy()
    end
    local caminhos = Instance.new("Folder")
    caminhos.Name, caminhos.Parent = "Caminhos", exterior
    local cor = Color3.fromRGB(164, 140, 103)
    local borda = Color3.fromRGB(106, 108, 94)

    local function trecho(
        nome: string,
        x: number,
        z: number,
        largura: number,
        comprimento: number,
        topo: number
    )
        criarPiso(
            caminhos,
            origem,
            nome .. "Borda",
            x,
            z,
            largura + 0.8,
            comprimento + 0.4,
            topo - 0.07,
            Enum.Material.Cobblestone,
            borda
        )
        criarPiso(
            caminhos,
            origem,
            nome,
            x,
            z,
            largura,
            comprimento,
            topo,
            Enum.Material.Ground,
            cor
        )
    end
    -- Uma espinha continua elimina a abertura de dois studs diante da praca antiga.
    -- Os ramais penetram um stud na espinha, com quatro centimetros de separacao vertical.
    trecho("EixoCavernaPraca", 0, 16.5, 14, 287, 0.2)
    for _, z in { -112, -34, 44, 122 } do
        for _, lado in { -1, 1 } do
            trecho("RamalBases", lado * 64, z, 116, 8, 0.16)
        end
    end
    for _, lado in { -1, 1 } do
        trecho("RamalBasesFundo", lado * 34, 156, 56, 8, 0.16)
    end
    local contorno = criarPiso(
        caminhos,
        origem,
        "ContornoPraca",
        0,
        -15,
        0.12,
        66,
        0.25,
        Enum.Material.Cobblestone,
        borda
    )
    contorno.Shape = Enum.PartType.Cylinder
    contorno.Size = Vector3.new(0.12, 66, 66)
    contorno.CFrame = origem * CFrame.new(0, 0.19, -15) * CFrame.Angles(0, 0, math.pi / 2)
    local praca = criarPiso(
        caminhos,
        origem,
        "PracaCentral",
        0,
        -15,
        0.12,
        63,
        0.32,
        Enum.Material.Ground,
        cor
    )
    praca.Shape = Enum.PartType.Cylinder
    praca.Size = Vector3.new(0.12, 63, 63)
    praca.CFrame = origem * CFrame.new(0, 0.26, -15) * CFrame.Angles(0, 0, math.pi / 2)
    praca:SetAttribute("ReservadoParaBarracas", true)
    praca:SetAttribute("RaioLivre", 31.5)
    -- Pequenas rampas ligam o piso baixo aos pavimentos elevados das bases existentes.
    local mundo = exterior.Parent :: Model
    for _, base in mundo.Bases:GetChildren() do
        if base:IsA("Model") then
            local piso = base:FindFirstChild("Floor") :: BasePart
            local identificador = base:GetAttribute("BaseSlotId") :: number
            local posicao = origem:PointToObjectSpace(piso.Position)
            local altura = posicao.Y + piso.Size.Y / 2
            local inicio: Vector3
            local fim: Vector3
            if identificador <= 8 then
                local lado = math.sign(posicao.X)
                inicio = Vector3.new(lado * 115, 0.16, posicao.Z)
                fim = Vector3.new(lado * 121.2, altura + 0.04, posicao.Z)
            else
                inicio = Vector3.new(posicao.X, 0.16, 157)
                fim = Vector3.new(posicao.X, altura + 0.04, 165.2)
            end
            local centro = (inicio + fim) / 2
            local comprimento = (fim - inicio).Magnitude
            local rampa = criarPiso(
                caminhos,
                origem,
                "ConexaoBase_" .. identificador,
                centro.X,
                centro.Z,
                8,
                comprimento,
                centro.Y,
                Enum.Material.Ground,
                cor
            )
            rampa.CFrame = origem * CFrame.lookAt(centro, fim) * CFrame.new(0, -0.06, 0)
        end
    end
end

local function adensarGrama(exterior: Model, origem: CFrame): number
    local resultado = require(script.Parent.GramaArticuladaExterior).Aplicar(exterior, origem)
    return resultado.Tapetes
end

local function distribuirPostes(exterior: Model, origem: CFrame): number
    local fonte = armazenamento:FindFirstChild("PosteCristalReferencia") :: Model
    assert(fonte, "Poste autoral ausente")
    -- Substitui os balizadores antigos que o usuario pediu para retirar.
    for _, objeto in exterior.Detalhes:GetChildren() do
        if objeto.Name == "BalizadorPedra" or objeto.Name == "LanternaCaminho" then
            objeto:Destroy()
        end
    end
    local anterior = exterior:FindFirstChild("PostesCristal")
    if anterior then
        anterior:Destroy()
    end
    local pasta = Instance.new("Folder")
    pasta.Name, pasta.Parent = "PostesCristal", exterior
    local pontos = {}
    for _, z in { -117, -79, -46, 28, 64, 100, 139, 176 } do
        for _, lado in { -1, 1 } do
            table.insert(pontos, Vector3.new(lado * 11, 0, z))
        end
    end
    for indice = 0, 5 do
        local angulo = math.rad(30 + indice * 60)
        table.insert(pontos, Vector3.new(math.cos(angulo) * 36, 0, -15 + math.sin(angulo) * 36))
    end
    for _, lado in { -1, 1 } do
        for _, z in { -112, -34, 44, 122 } do
            for _, x in { 65, 112 } do
                table.insert(pontos, Vector3.new(lado * x, 0, z + 8))
            end
        end
        for _, z in { -149, -73, 5, 83, 159, 195 } do
            table.insert(pontos, Vector3.new(lado * 181, 0, z))
        end
        table.insert(pontos, Vector3.new(lado * 65, 0, 150))
    end
    local cores = {
        PedestalPedra = Color3.fromRGB(78, 92, 98),
        EstruturaMadeira = Color3.fromRGB(79, 48, 29),
        FerragensBronze = Color3.fromRGB(151, 107, 52),
        CristalEnergetico = Color3.fromRGB(101, 229, 255),
        RunasCristal = Color3.fromRGB(77, 196, 214),
    }
    for indice, ponto in pontos do
        local copia = fonte:Clone()
        copia.Name = "PosteCristal_" .. indice
        local _, tamanho = copia:GetBoundingBox()
        copia:ScaleTo(copia:GetScale() * 10.8 / tamanho.Y)
        -- Normaliza a rotacao do pacote importado e orienta a lanterna para o passeio.
        copia:PivotTo(
            origem * CFrame.new(ponto) * CFrame.Angles(0, if ponto.X > 0 then math.pi else 0, 0)
        )
        local quadro, dimensoes = copia:GetBoundingBox()
        local centro = origem:PointToObjectSpace(quadro.Position)
        copia:PivotTo(copia:GetPivot() + origem.UpVector * -(centro.Y - dimensoes.Y / 2))
        local cristal: BasePart? = nil
        for _, objeto in copia:GetDescendants() do
            if objeto:IsA("LuaSourceContainer") or objeto:IsA("PackageLink") then
                objeto:Destroy()
            elseif objeto:IsA("BasePart") then
                objeto.Anchored, objeto.CanCollide, objeto.CanTouch = true, false, false
                objeto.Color = cores[objeto.Name] or Color3.fromRGB(100, 100, 100)
                if objeto.Name == "CristalEnergetico" or objeto.Name == "RunasCristal" then
                    for _, filho in objeto:GetChildren() do
                        if filho:IsA("SurfaceAppearance") then
                            filho:Destroy()
                        end
                    end
                    objeto.Material = Enum.Material.Neon
                    if objeto.Name == "CristalEnergetico" then
                        cristal = objeto
                    end
                elseif objeto.Name == "FerragensBronze" then
                    objeto.Material = Enum.Material.Metal
                elseif objeto.Name == "EstruturaMadeira" then
                    objeto.Material = Enum.Material.Wood
                else
                    objeto.Material = Enum.Material.Slate
                end
            end
        end
        assert(cristal, "Cristal ausente na malha autoral")
        local luz = Instance.new("PointLight")
        luz.Name, luz.Color, luz.Brightness, luz.Range =
            "LuzCristal", Color3.fromRGB(205, 230, 255), 0.85, 31
        luz.Shadows = false
        luz:SetAttribute("IntensidadeNoturna", 0.85)
        etiquetas:AddTag(luz, "LuzCristalExterior")
        luz.Parent = cristal
        copia:SetAttribute("FonteEnergia", "CristalDaCaverna")
        copia.Parent = pasta
        if indice % 8 == 0 then
            task.wait()
        end
    end
    return #pontos
end

local function adicionarVento(exterior: Model, origem: CFrame): number
    local fonte = armazenamento.VentoSuperficieReferencia:FindFirstChildWhichIsA(
        "ParticleEmitter",
        true
    ) :: ParticleEmitter
    assert(fonte, "Emissor do asset Wind-particles ausente")
    local anterior = exterior:FindFirstChild("VentoSuperficie")
    if anterior then
        anterior:Destroy()
    end
    local pasta = Instance.new("Folder")
    pasta.Name, pasta.Parent = "VentoSuperficie", exterior
    pasta:SetAttribute("IdentificadorRecursoOrigem", 14377639117)
    pasta:SetAttribute("AlturaSuperficie", origem.Position.Y)
    pasta:SetAttribute("OrigemSuperficie", origem)
    for indice = 1, 6 do
        local peca = Instance.new("Part")
        peca.Name = "FaixaVento_" .. indice
        peca.Size = Vector3.new(2, 6, 52)
        peca.CFrame = origem * CFrame.new(-190, 9, -130 + (indice - 1) * 62)
        peca.Transparency = 1
        peca.Anchored, peca.CanCollide, peca.CanTouch, peca.CanQuery = true, false, false, false
        local emissor = fonte:Clone()
        emissor.Name = "VentoExterior"
        emissor.Rate = 0.7
        emissor.Lifetime = NumberRange.new(12, 16)
        emissor.Speed = NumberRange.new(22, 26)
        emissor.EmissionDirection = Enum.NormalId.Right
        emissor.SpreadAngle = Vector2.new(0, 0)
        emissor.Acceleration = Vector3.zero
        emissor.Drag = 0
        emissor.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.15, 0.9),
            NumberSequenceKeypoint.new(0.8, 0.9),
            NumberSequenceKeypoint.new(1, 1),
        })
        emissor.LightInfluence = 1
        emissor.LightEmission = 0.05
        emissor:SetAttribute("SomenteSuperficie", true)
        emissor.Parent = peca
        etiquetas:AddTag(emissor, "VentoExterior")
        peca.Parent = pasta
    end
    return 6
end

function AcabamentoExterior.Aplicar(mundo: Model?, origemFornecida: CFrame?)
    assert(not game:GetService("RunService"):IsRunning(), "Use o acabamento somente no editor")
    local alvo = (mundo or workspace.RUM_MVP) :: Model
    local origem = origemFornecida or require(script.Parent.HubLayout).ResolverOrigem(alvo)
    local exterior = alvo:FindFirstChild("ExteriorPaisagismo") :: Model
    assert(exterior, "Aplique primeiro PaisagismoExterior")
    corrigirCaminhos(exterior, origem)
    local grama = adensarGrama(exterior, origem)
    local postes = distribuirPostes(exterior, origem)
    local vento = adicionarVento(exterior, origem)
    exterior:SetAttribute("VersaoPaisagismo", 2)
    return { MacicosGrama = grama, PostesCristal = postes, EmissoresVento = vento }
end

return AcabamentoExterior

--!strict

local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local ExpansaoMina = {}
local COR_ROCHA = Color3.fromRGB(57, 66, 70)
local COR_PISO = Color3.fromRGB(78, 78, 70)
local COR_MADEIRA = Color3.fromRGB(89, 58, 38)
local COR_FERRO = Color3.fromRGB(41, 43, 44)
local COR_CRISTAL = Color3.fromRGB(67, 196, 184)

-- Cria peças estruturais no referencial local da construção.
local function criarPeca(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    cor: Color3,
    material: Enum.Material,
    solida: boolean
): Part
    local peca = Instance.new("Part")
    peca.Name = nome
    peca.Size = tamanho
    peca.CFrame = quadro
    peca.Color = cor
    peca.Material = material
    peca.Anchored = true
    peca.CanCollide = solida
    peca.CanQuery = solida
    peca.CanTouch = false
    peca.TopSurface = Enum.SurfaceType.Smooth
    peca.BottomSurface = Enum.SurfaceType.Smooth
    peca.Parent = pai
    return peca
end

-- Instancia adereços previamente revisados, com escala e pivô apoiado no chão.
local function colocarAdereco(pai: Instance, nome: string, quadro: CFrame, altura: number): Model
    local catalogo = ServerStorage.Content.Props.Cave.AderecosMina
    local original = catalogo:FindFirstChild(nome) :: Model
    assert(original and original:IsA("Model"), "Adereço da mina ausente: " .. nome)
    local copia = original:Clone()
    local _, tamanho = copia:GetBoundingBox()
    copia:ScaleTo(copia:GetScale() * altura / tamanho.Y)
    copia:PivotTo(quadro)
    copia.Parent = pai
    return copia
end

-- Monta um escoramento de madeira com ferragens e mãos francesas.
local function criarEscoramento(pai: Instance, quadro: CFrame, largura: number, altura: number)
    for _, lado in { -1, 1 } do
        criarPeca(
            pai,
            "EsteioMadeira",
            Vector3.new(1.3, altura, 1.5),
            quadro * CFrame.new(lado * largura / 2, altura / 2, 0),
            COR_MADEIRA,
            Enum.Material.Wood,
            true
        )
        for _, nivel in { 1.5, altura - 2 } do
            criarPeca(
                pai,
                "CintaFerro",
                Vector3.new(1.4, 0.35, 1.6),
                quadro * CFrame.new(lado * largura / 2, nivel, 0),
                COR_FERRO,
                Enum.Material.Metal,
                false
            )
        end
        criarPeca(
            pai,
            "MaoFrancesa",
            Vector3.new(0.75, 4, 0.9),
            quadro
                * CFrame.new(lado * (largura / 2 - 1.4), altura - 1.6, 0)
                * CFrame.Angles(0, 0, lado * math.rad(-40)),
            COR_MADEIRA,
            Enum.Material.Wood,
            false
        )
    end
    criarPeca(
        pai,
        "TravessaMadeira",
        Vector3.new(largura + 2.5, 1.5, 1.8),
        quadro * CFrame.new(0, altura, 0),
        COR_MADEIRA,
        Enum.Material.Wood,
        true
    )
end

-- Contrasta os escoramentos recentes com vestígios de arquitetura subterrânea antiga.
local function criarArcoRuina(pai: Instance, quadro: CFrame, largura: number)
    for _, lado in { -1, 1 } do
        criarPeca(
            pai,
            "BasePilastra",
            Vector3.new(3.8, 0.8, 4),
            quadro * CFrame.new(lado * largura / 2, 0.4, 0),
            COR_ROCHA,
            Enum.Material.Slate,
            true
        )
        criarPeca(
            pai,
            "PilastraRuina",
            Vector3.new(2.5, 12, 3),
            quadro * CFrame.new(lado * largura / 2, 6.8, 0),
            Color3.fromRGB(104, 107, 99),
            Enum.Material.Slate,
            true
        )
        criarPeca(
            pai,
            "CapitelRuina",
            Vector3.new(3.8, 1, 4),
            quadro * CFrame.new(lado * largura / 2, 13.3, 0),
            COR_ROCHA,
            Enum.Material.Slate,
            false
        )
        criarPeca(
            pai,
            "VeioPilastra",
            Vector3.new(0.12, 6, 0.15),
            quadro * CFrame.new(lado * largura / 2, 7, -1.6),
            COR_CRISTAL,
            Enum.Material.Neon,
            false
        )
    end
    criarPeca(
        pai,
        "LintelRuina",
        Vector3.new(largura + 4, 1.8, 3.8),
        quadro * CFrame.new(0, 14.5, 0),
        COR_ROCHA,
        Enum.Material.Slate,
        true
    )
end

-- Cria trilhos baixos e dormentes sem obstáculos de colisão na rota.
local function criarTrilhos(pai: Instance, quadro: CFrame, comprimento: number)
    for _, lado in { -1, 1 } do
        criarPeca(
            pai,
            "TrilhoFerro",
            Vector3.new(0.18, 0.16, comprimento),
            quadro * CFrame.new(lado * 2.3, 0.13, -comprimento / 2),
            COR_FERRO,
            Enum.Material.Metal,
            false
        )
    end
    for distancia = 3, comprimento - 2, 7 do
        criarPeca(
            pai,
            "Dormente",
            Vector3.new(6.5, 0.14, 0.7),
            quadro * CFrame.new(0, 0.07, -distancia),
            COR_MADEIRA,
            Enum.Material.Wood,
            false
        )
    end
end

-- Agrupa cristais facetados com uma fonte local de luz e uma base rochosa.
local function criarCristais(pai: Instance, quadro: CFrame, escala: number)
    criarPeca(
        pai,
        "BaseMineral",
        Vector3.new(4, 0.8, 3) * escala,
        quadro * CFrame.new(0, 0.25 * escala, 0) * CFrame.Angles(0, 0.4, 0),
        COR_ROCHA,
        Enum.Material.Slate,
        false
    )
    for indice = 1, 3 do
        local cristal = criarPeca(
            pai,
            "CristalAntigo",
            Vector3.new(0.6, 2.3 + indice * 0.4, 0.65) * escala,
            quadro
                * CFrame.new((indice - 2) * 0.7 * escala, (1.3 + indice * 0.2) * escala, 0)
                * CFrame.Angles(math.rad(12), indice, math.rad((indice - 2) * 18)),
            COR_CRISTAL,
            Enum.Material.Neon,
            false
        )
        local ponta = Instance.new("WedgePart")
        ponta.Name = "PontaCristal"
        ponta.Size = Vector3.new(cristal.Size.X, 0.75 * escala, cristal.Size.Z)
        ponta.CFrame = cristal.CFrame * CFrame.new(0, cristal.Size.Y / 2 + ponta.Size.Y / 2, 0)
        ponta.Color = COR_CRISTAL
        ponta.Material = Enum.Material.Neon
        ponta.Anchored = true
        ponta.CanCollide = false
        ponta.CanQuery = false
        ponta.CanTouch = false
        ponta.Parent = pai
        if indice == 2 then
            local luz = Instance.new("PointLight")
            luz.Color = COR_CRISTAL
            luz.Brightness = 0.65
            luz.Range = 18
            luz.Shadows = false
            luz.Parent = cristal
        end
    end
end

-- Acrescenta uma indicação curta que orienta o jogador nas bifurcações.
local function criarPlaca(pai: Instance, quadro: CFrame, texto: string)
    local placa = criarPeca(
        pai,
        "PlacaMadeira",
        Vector3.new(8, 2.4, 0.3),
        quadro,
        COR_MADEIRA,
        Enum.Material.Wood,
        false
    )
    local superficie = Instance.new("SurfaceGui")
    superficie.Face = Enum.NormalId.Front
    superficie.PixelsPerStud = 40
    superficie.Parent = placa
    local rotulo = Instance.new("TextLabel")
    rotulo.Name = "RotuloRota"
    rotulo.Size = UDim2.fromScale(1, 1)
    rotulo.BackgroundTransparency = 1
    rotulo.Font = Enum.Font.GothamBold
    rotulo.TextColor3 = Color3.fromRGB(239, 217, 171)
    rotulo.TextScaled = true
    rotulo.Text = texto
    rotulo.Parent = superficie
end

-- Monta um corredor fechado com piso contínuo e acesso livre nas extremidades.
local function criarCorredor(
    pai: Instance,
    quadro: CFrame,
    largura: number,
    comprimento: number,
    altura: number
)
    criarPeca(
        pai,
        "PisoCorredor",
        Vector3.new(largura + 4, 2, comprimento),
        quadro * CFrame.new(0, -1, -comprimento / 2),
        COR_PISO,
        Enum.Material.Slate,
        true
    )
    for _, lado in { -1, 1 } do
        criarPeca(
            pai,
            "ParedeCorredor",
            Vector3.new(2, altura, comprimento),
            quadro * CFrame.new(lado * (largura / 2 + 1), altura / 2, -comprimento / 2),
            COR_ROCHA,
            Enum.Material.Rock,
            true
        )
    end
    criarPeca(
        pai,
        "TetoCorredor",
        Vector3.new(largura + 4, 2, comprimento),
        quadro * CFrame.new(0, altura + 1, -comprimento / 2),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    for distancia = 9, comprimento - 5, 24 do
        criarEscoramento(pai, quadro * CFrame.new(0, 0, -distancia), largura - 2, altura - 1)
        colocarAdereco(
            pai,
            "LanternaEndorsed",
            quadro * CFrame.new(largura / 2 - 1.8, 8.5, -distancia),
            2.4
        )
    end
end

-- Gera degraus de até 0,67 stud e uma casca inclinada ao redor da descida.
local function criarEscadaria(pai: Instance, quadro: CFrame, nome: string)
    local escada = Instance.new("Model")
    escada.Name = nome
    escada:SetAttribute("Desnivel", 12)
    escada.Parent = pai
    for indice = 1, 18 do
        criarPeca(
            escada,
            "Degrau_" .. indice,
            Vector3.new(20, 1.2, 2.02),
            quadro * CFrame.new(0, -indice * 2 / 3 - 0.6, -(indice * 2 - 1)),
            COR_PISO,
            Enum.Material.Slate,
            true
        )
    end
    local inicio = quadro.Position
    local fim = quadro * Vector3.new(0, -12, -36)
    local inclinado = CFrame.lookAt((inicio + fim) / 2, fim, quadro.UpVector)
    for _, lado in { -1, 1 } do
        criarPeca(
            escada,
            "ParedeEscadaria",
            Vector3.new(2, 19, 40),
            inclinado * CFrame.new(lado * 11, 8.5, 0),
            COR_ROCHA,
            Enum.Material.Rock,
            true
        )
    end
    criarPeca(
        escada,
        "TetoEscadaria",
        Vector3.new(24, 2, 40),
        inclinado * CFrame.new(0, 18, 0),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    criarPeca(
        escada,
        "TetoTransicao",
        Vector3.new(24, 2, 10),
        quadro * CFrame.new(0, 18, -3),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    for indice = 1, 3 do
        local distancia = indice * 10
        local apoio = quadro * CFrame.new(0, -distancia / 3, -distancia)
        criarEscoramento(escada, apoio, 19, 15)
        colocarAdereco(escada, "LanternaEndorsed", apoio * CFrame.new(-8.5, 8, 0), 2.4)
    end
end

-- Define sockets de chefe usando somente os IDs já conhecidos pelo servidor.
local function criarPontoChefe(
    pai: Instance,
    quadro: CFrame,
    indice: number,
    inimigo: string,
    sala: string
)
    local ponto = criarPeca(
        pai,
        "EncounterSocket_0" .. indice,
        Vector3.new(3, 3, 3),
        quadro * CFrame.new(0, -1, 0),
        COR_ROCHA,
        Enum.Material.SmoothPlastic,
        false
    )
    ponto.Transparency = 1
    ponto:SetAttribute("SocketId", "Encounter_0" .. indice)
    ponto:SetAttribute("Level", 1)
    ponto:SetAttribute("IdInimigoFixo", inimigo)
    ponto:SetAttribute("ModeloSalaFixo", sala)
    CollectionService:AddTag(ponto, "EncounterSocket")
end

-- Aplica identidade de mina aos três templates sem alterar seus marcadores de combate.
local function decorarSalas()
    local salas = ServerStorage.Content.Props.Cave.EncounterRooms
    for _, sala in salas:GetChildren() do
        if not sala:IsA("Model") or sala:FindFirstChild("IdentidadeMina") then
            continue
        end
        local identidade = Instance.new("Model")
        identidade.Name = "IdentidadeMina"
        local quadro = sala:GetPivot()
        for _, objeto in sala:GetDescendants() do
            if
                objeto:IsA("BasePart") and (objeto.Name:find("Wall") or objeto.Name:find("Ceiling"))
            then
                objeto.Color = COR_ROCHA
            elseif objeto:IsA("BasePart") and objeto.Name:find("Floor") then
                objeto.Color = COR_PISO
                objeto.Material = Enum.Material.Slate
            end
        end
        criarEscoramento(identidade, quadro * CFrame.new(0, 1, -7), 17, 15)
        for _, lado in { -1, 1 } do
            for _, z in { -22, -49 } do
                colocarAdereco(
                    identidade,
                    "TochaParede",
                    quadro * CFrame.new(lado * 24, 6, z) * CFrame.Angles(0, lado * math.pi / 2, 0),
                    3
                )
            end
            colocarAdereco(identidade, "CaixaQuenty", quadro * CFrame.new(lado * 21, 1, -18), 3.5)
        end
        if sala.Name == "SmallGrotto" then
            colocarAdereco(identidade, "VagonetaCrocs", quadro * CFrame.new(-18, 1, -44), 3.5)
            criarTrilhos(identidade, quadro * CFrame.new(0, 1.02, -1), 28)
            criarPlaca(identidade, quadro * CFrame.new(0, 14, -13), "ESCAVAÇÃO ANTIGA")
        elseif sala.Name == "StoneArena" then
            for _, lado in { -1, 1 } do
                local fornalha = criarPeca(
                    identidade,
                    "FornalhaArruinada",
                    Vector3.new(5, 7, 5),
                    quadro * CFrame.new(lado * 19, 4.5, -48),
                    COR_FERRO,
                    Enum.Material.Brick,
                    false
                )
                local brasa = criarPeca(
                    identidade,
                    "Brasas",
                    Vector3.new(3, 0.4, 3),
                    fornalha.CFrame * CFrame.new(0, 3.55, 0),
                    Color3.fromRGB(229, 106, 37),
                    Enum.Material.Neon,
                    false
                )
                local luz = Instance.new("PointLight")
                luz.Color = brasa.Color
                luz.Brightness = 1.4
                luz.Range = 22
                luz.Parent = brasa
            end
            criarPlaca(identidade, quadro * CFrame.new(0, 14, -13), "FORNALHA EM RUÍNAS")
        else
            for _, lado in { -1, 1 } do
                criarCristais(identidade, quadro * CFrame.new(lado * 19, 1, -47), 1.8)
                criarPeca(
                    identidade,
                    "PilastraAncestral",
                    Vector3.new(2.7, 12, 2.7),
                    quadro * CFrame.new(lado * 20, 7, -29),
                    COR_ROCHA,
                    Enum.Material.Marble,
                    false
                )
            end
            criarPlaca(identidade, quadro * CFrame.new(0, 14, -13), "SANTUÁRIO DOS CRISTAIS")
        end
        identidade.Parent = sala
        task.wait()
    end
end

-- Recupera a fachada arquivada pela primeira aplicação sem modificar a galeria da mina.
function ExpansaoMina.RestaurarFrente(mundo: Model): number
    local caverna = mundo:FindFirstChild("CaveSector") :: Model
    local piso = caverna.MainGallery.GalleryFloor :: BasePart
    local origem = piso.CFrame * CFrame.new(0, piso.Size.Y / 2, 156)
    local detalhes = caverna:FindFirstChild("MinimalDetails")
    local restaurados = 0
    if not detalhes then
        local fonte: Instance? = nil
        for _, pasta in ServerStorage:GetChildren() do
            if pasta.Name:match("^BackupMina_") and pasta:FindFirstChild("MinimalDetails") then
                fonte = pasta.MinimalDetails
                break
            end
        end
        assert(fonte, "Backup da fachada original ausente")
        detalhes = Instance.new("Folder")
        detalhes.Name = "MinimalDetails"
        for _, objeto in fonte:GetChildren() do
            if objeto:IsA("BasePart") and origem:PointToObjectSpace(objeto.Position).Z > -45 then
                objeto:Clone().Parent = detalhes
                restaurados += 1
            end
        end
        detalhes.Parent = caverna
    end
    local mina = caverna:FindFirstChild("MinaAbandonada")
    local galeriaMina = mina and mina:FindFirstChild("GaleriaMineracao")
    if galeriaMina then
        local backup = ServerStorage:FindFirstChild("AdicoesFrenteMinaArquivadas")
            or Instance.new("Folder")
        backup.Name = "AdicoesFrenteMinaArquivadas"
        backup.Parent = ServerStorage
        for _, objeto in galeriaMina:GetChildren() do
            local posicao: Vector3? = nil
            if objeto:IsA("BasePart") then
                posicao = objeto.Position
            elseif objeto:IsA("Model") then
                local quadro = objeto:GetBoundingBox()
                posicao = quadro.Position
            end
            if posicao and origem:PointToObjectSpace(posicao).Z > -45 then
                objeto.Parent = backup
            end
        end
    end
    return restaurados
end

-- Expande a galeria existente em duas profundidades, preservando entrada e encontros anteriores.
function ExpansaoMina.Aplicar(mundo: Model): Model
    local caverna = mundo:FindFirstChild("CaveSector") :: Model
    assert(caverna, "Caverna ausente")
    local existente = caverna:FindFirstChild("MinaAbandonada")
    if existente then
        return existente :: Model
    end
    local galeria = caverna:FindFirstChild("MainGallery") :: Model
    local piso = galeria:FindFirstChild("GalleryFloor") :: BasePart
    local origem = piso.CFrame * CFrame.new(0, piso.Size.Y / 2, 156)
    local expansao = Instance.new("Model")
    expansao.Name = "MinaAbandonada"
    expansao:SetAttribute("VersaoMina", 1)
    expansao:SetAttribute("Identidade", "Mina abandonada com ruínas")
    expansao.WorldPivot = origem
    local primeiroTrecho = Instance.new("Model")
    primeiroTrecho.Name = "GaleriaMineracao"
    for _, z in { -58, -102, -144, -186, -224, -254 } do
        criarEscoramento(primeiroTrecho, origem * CFrame.new(0, 0, z), 28, 16)
        colocarAdereco(primeiroTrecho, "LanternaEndorsed", origem * CFrame.new(12.8, 10.5, z), 2.4)
    end
    criarTrilhos(primeiroTrecho, origem * CFrame.new(0, 0.02, -47), 210)
    for indice, z in { -66, -106, -148, -197, -238 } do
        local lado = if indice % 2 == 0 then -1 else 1
        colocarAdereco(primeiroTrecho, "CaixaQuenty", origem * CFrame.new(lado * 12, 0, z), 3.6)
        colocarAdereco(
            primeiroTrecho,
            "CaixaQuenty",
            origem * CFrame.new(lado * 12, 0, z - 4) * CFrame.Angles(0, 0.15, 0),
            2.7
        )
        criarCristais(primeiroTrecho, origem * CFrame.new(-lado * 13, 0, z + 4), 0.9)
    end
    colocarAdereco(
        primeiroTrecho,
        "VagonetaCrocs",
        origem * CFrame.new(-10.5, 0, -116) * CFrame.Angles(0, math.rad(12), 0),
        3.6
    )
    colocarAdereco(primeiroTrecho, "VagonetaCrocs", origem * CFrame.new(10, 0, -208), 3.6)
    criarPlaca(primeiroTrecho, origem * CFrame.new(0, 13, -255), "NÍVEL INFERIOR ↓")
    criarArcoRuina(primeiroTrecho, origem * CFrame.new(0, 0, -244), 25)
    primeiroTrecho.Parent = expansao
    task.wait()
    local inferior = Instance.new("Model")
    inferior.Name = "CorredoresProfundos"
    criarEscadaria(inferior, origem * CFrame.new(0, 0, -268), "EscadariaFornalha")
    criarPeca(
        inferior,
        "PatamarFornalha",
        Vector3.new(26, 2, 26),
        origem * CFrame.new(0, -13, -317),
        COR_PISO,
        Enum.Material.Slate,
        true
    )
    criarPeca(
        inferior,
        "TetoPatamar",
        Vector3.new(28, 2, 26),
        origem * CFrame.new(0, 6, -317),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    criarPeca(
        inferior,
        "ParedePatamarFundo",
        Vector3.new(26, 18, 2),
        origem * CFrame.new(0, -3, -330),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    -- Abertura lateral de 14 studs para a quarta sala.
    for _, z in { -306, -328 } do
        criarPeca(
            inferior,
            "OmbreiraFornalha",
            Vector3.new(2, 18, 4),
            origem * CFrame.new(-13, -3, z),
            COR_ROCHA,
            Enum.Material.Rock,
            true
        )
    end
    criarCorredor(
        inferior,
        origem * CFrame.new(12, -12, -317) * CFrame.Angles(0, -math.pi / 2, 0),
        18,
        42,
        18
    )
    criarPontoChefe(
        inferior,
        origem * CFrame.new(-13, -12, -317) * CFrame.Angles(0, math.pi / 2, 0),
        4,
        "StoneBrute",
        "StoneArena"
    )
    criarPlaca(inferior, origem * CFrame.new(0, -3, -329), "← FORNALHA     SANTUÁRIO →")
    criarPeca(
        inferior,
        "PatamarSantuario",
        Vector3.new(24, 2, 26),
        origem * CFrame.new(66, -13, -317),
        COR_PISO,
        Enum.Material.Slate,
        true
    )
    criarPeca(
        inferior,
        "TetoVirada",
        Vector3.new(26, 2, 26),
        origem * CFrame.new(66, 7, -317),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    criarPeca(
        inferior,
        "ParedeViradaFrente",
        Vector3.new(24, 18, 2),
        origem * CFrame.new(66, -3, -304),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    criarPeca(
        inferior,
        "ParedeViradaDireita",
        Vector3.new(2, 18, 26),
        origem * CFrame.new(78, -3, -317),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    colocarAdereco(inferior, "CaixaQuenty", origem * CFrame.new(70, -12, -309), 3.5)
    criarEscadaria(inferior, origem * CFrame.new(66, -12, -330), "EscadariaSantuario")
    criarCorredor(inferior, origem * CFrame.new(66, -24, -366), 26, 66, 18)
    criarTrilhos(inferior, origem * CFrame.new(66, -23.98, -367), 63)
    criarArcoRuina(inferior, origem * CFrame.new(66, -24, -426), 23)
    criarCristais(inferior, origem * CFrame.new(56, -24, -379), 1.4)
    criarCristais(inferior, origem * CFrame.new(76, -24, -413), 1.7)
    local salaGuardiao = if game.ServerStorage.Content.Props.Cave.EncounterRooms:FindFirstChild(
            "ArenaGuardiao"
        )
        then "ArenaGuardiao"
        else "CrystalDen"
    criarPontoChefe(inferior, origem * CFrame.new(66, -24, -432), 5, "CaveGuardian", salaGuardiao)
    criarPlaca(inferior, origem * CFrame.new(66, -11, -430), "GUARDIÃO DO SANTUÁRIO")
    inferior.Parent = expansao
    task.wait()
    local backup = Instance.new("Folder")
    backup.Name = "BackupMina_" .. tostring(os.time())
    backup.Parent = ServerStorage
    local fundo = galeria:FindFirstChild("GalleryBackWall")
    if fundo then
        fundo.Parent = backup
    end
    local detalhes = caverna:FindFirstChild("MinimalDetails")
    if detalhes then
        -- A mesma pasta contém a fachada: arquiva somente os detalhes da galeria subterrânea.
        local interiores = Instance.new("Folder")
        interiores.Name = "DetalhesInterioresAnteriores"
        interiores.Parent = backup
        for _, objeto in detalhes:GetChildren() do
            if objeto:IsA("BasePart") and origem:PointToObjectSpace(objeto.Position).Z <= -45 then
                objeto.Parent = interiores
            end
        end
    end
    for _, lado in { -1, 1 } do
        criarPeca(
            expansao,
            "OmbreiraDescida",
            Vector3.new(7, 22, 4),
            origem * CFrame.new(lado * 14.5, 10, -268),
            COR_ROCHA,
            Enum.Material.Rock,
            true
        )
    end
    criarPeca(
        expansao,
        "LintelDescida",
        Vector3.new(22, 4, 4),
        origem * CFrame.new(0, 17, -268),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    piso.Color = COR_PISO
    piso.Material = Enum.Material.Slate
    for _, objeto in galeria:GetChildren() do
        if objeto:IsA("BasePart") and objeto.CanCollide and objeto ~= piso then
            objeto.Color = COR_ROCHA
        end
    end
    decorarSalas()
    expansao.Parent = caverna
    return expansao
end

return ExpansaoMina

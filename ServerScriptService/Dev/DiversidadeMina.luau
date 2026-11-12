--!strict

-- Kit visual autoral no Blender; pisos e colisores simples permanecem no Studio.
local armazenamento = game:GetService("ServerStorage")

local DiversidadeMina = {}
local corRocha = Color3.fromRGB(62, 73, 76)
local corPiso = Color3.fromRGB(84, 83, 72)
local corRuina = Color3.fromRGB(113, 113, 96)
local corCristal = Color3.fromRGB(47, 153, 147)
local corAmbar = Color3.fromRGB(178, 125, 64)

local function criarPeca(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    visivel: boolean
): Part
    local peca = Instance.new("Part")
    peca.Name, peca.Size, peca.CFrame = nome, tamanho, quadro
    peca.Anchored, peca.CanCollide, peca.CanQuery, peca.CanTouch = true, true, true, false
    peca.Material, peca.Color = Enum.Material.Slate, corPiso
    peca.Transparency = if visivel then 0 else 1
    peca.TopSurface, peca.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    peca.Parent = pai
    return peca
end

local function colocarModulo(
    pai: Instance,
    nome: string,
    quadro: CFrame,
    altura: number,
    cor: Color3?
): Model
    local fonte = armazenamento.Content.Props.Cave.KitBlenderMina:FindFirstChild(nome) :: Model
    assert(fonte, "Modulo Blender ausente: " .. nome)
    local copia = fonte:Clone()
    local _, tamanho = copia:GetBoundingBox()
    copia:ScaleTo(copia:GetScale() * altura / tamanho.Y)
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("BasePart") then
            objeto.Color = cor or corRocha
            objeto.Material = if nome:find("Cristais")
                then Enum.Material.SmoothPlastic
                elseif nome:find("Madeira") or nome:find("Placa") then Enum.Material.Wood
                else Enum.Material.Slate
            if nome:find("Cristais") then
                objeto.Reflectance = 0.12
            end
        end
    end
    copia:PivotTo(quadro)
    copia.Parent = pai
    return copia
end

local function colocarLanterna(pai: Instance, quadro: CFrame)
    local copia = armazenamento.Content.Props.Cave.AderecosMina.LanternaEndorsed:Clone()
    local _, tamanho = copia:GetBoundingBox()
    copia:ScaleTo(copia:GetScale() * 2.3 / tamanho.Y)
    copia:PivotTo(quadro)
    copia.Parent = pai
end

local function colocarCristais(
    pai: Instance,
    quadro: CFrame,
    altura: number,
    ambar: boolean,
    iluminado: boolean
)
    local cor = if ambar then corAmbar else corCristal
    local copia = colocarModulo(
        pai,
        if ambar then "CristaisAmbar" else "CristaisTurquesa",
        quadro,
        altura,
        cor
    )
    colocarModulo(pai, "PedrasSoltas", quadro, math.max(0.6, altura * 0.12), corRocha)
    if iluminado then
        local luz = Instance.new("PointLight")
        luz.Name, luz.Color, luz.Brightness, luz.Range, luz.Shadows =
            "LuzMineral", cor, 2, 26, false
        luz.Parent = copia:FindFirstChildWhichIsA("BasePart", true)
    end
end

local function colocarPlaca(pai: Instance, quadro: CFrame, texto: string)
    colocarModulo(pai, "PlacaDirecional", quadro, 5.72, Color3.fromRGB(112, 73, 42))
    for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
        local painel = criarPeca(
            pai,
            "TextoDaPlaca",
            Vector3.new(7.1, 1.5, 0.03),
            quadro * CFrame.new(-0.3, 4.9, if face == Enum.NormalId.Front then -0.46 else 0.57),
            false
        )
        painel.CanCollide, painel.CanQuery = false, false
        local superficie = Instance.new("SurfaceGui")
        superficie.Name, superficie.Face, superficie.PixelsPerStud = "Indicacao", face, 48
        local rotulo = Instance.new("TextLabel")
        rotulo.Name, rotulo.Text, rotulo.TextScaled = "Destino", texto, true
        rotulo.Size, rotulo.BackgroundTransparency = UDim2.fromScale(1, 1), 1
        rotulo.TextColor3, rotulo.Font = Color3.fromRGB(245, 227, 187), Enum.Font.GothamBold
        rotulo.Parent, superficie.Parent = superficie, painel
    end
end

-- Casca visual reutilizada; extremidades abertas, piso inclinado continuo e vao central livre.
local function criarTrecho(
    pai: Instance,
    origem: CFrame,
    nome: string,
    inicio: Vector3,
    fim: Vector3,
    largura: number,
    altura: number
)
    local trecho = Instance.new("Model")
    trecho.Name = nome
    local distancia = (fim - inicio).Magnitude
    local quadro = origem * CFrame.lookAt((inicio + fim) / 2, fim)
    -- A fundacao ultrapassa a pele visual e se sobrepoe ao piso da proxima sala.
    criarPeca(
        trecho,
        "PisoTransitavel",
        Vector3.new(largura + 4, 2, distancia + 2),
        quadro * CFrame.new(0, -1, 0),
        true
    )
    for _, lado in { -1, 1 } do
        criarPeca(
            trecho,
            "ColisorLateral",
            Vector3.new(2, altura, distancia),
            quadro * CFrame.new(lado * (largura / 2 + 1), altura / 2, 0),
            true
        ).Color =
            corRocha
    end
    criarPeca(
        trecho,
        "ColisorTeto",
        Vector3.new(largura + 4, 2, distancia + 2),
        quadro * CFrame.new(0, altura + 1, 0),
        true
    ).Color =
        corRocha
    local quantidade = math.ceil(distancia / 15)
    for indice = 1, quantidade do
        local deslocamento = -distancia / 2 + (indice - 0.5) * distancia / quantidade
        local abobada = colocarModulo(
            trecho,
            "AbobadaGaleria",
            quadro * CFrame.new(0, 0, deslocamento),
            18.59,
            corRocha
        )
        local malha = abobada:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
        malha.Size = Vector3.new(largura + 0.3, altura, distancia / quantidade + 0.3)
        malha.CFrame = quadro * CFrame.new(0, altura / 2, deslocamento)
        if indice % 4 == 2 then
            if largura >= 14 then
                colocarModulo(
                    trecho,
                    if nome:find("Oeste") then "ArcoRuina" else "ArcoMadeira",
                    quadro * CFrame.new(0, 0, deslocamento),
                    math.min(altura - 1, 15),
                    if nome:find("Oeste") then corRuina else Color3.fromRGB(105, 69, 41)
                )
            end
            colocarLanterna(trecho, quadro * CFrame.new(largura / 2 - 1, 8, deslocamento - 2))
        end
    end
    trecho.Parent = pai
    task.wait()
end

-- Parede circular segmentada com aberturas reais; nao coloca decoracao sobre as bocas.
local function criarSala(
    pai: Instance,
    origem: CFrame,
    nome: string,
    centro: Vector3,
    raio: number,
    altura: number,
    aberturas: { number },
    ambar: boolean
)
    local sala = Instance.new("Model")
    sala.Name = nome
    sala:SetAttribute("RaioExploravel", raio)
    local quadro = origem * CFrame.new(centro)
    local piso = criarPeca(
        sala,
        "PisoCircular",
        Vector3.new(2, (raio + 3) * 2, (raio + 3) * 2),
        quadro * CFrame.new(0, -1, 0) * CFrame.Angles(0, 0, math.pi / 2),
        true
    )
    piso.Shape = Enum.PartType.Cylinder
    local teto = criarPeca(
        sala,
        "TetoCamara",
        Vector3.new(2, raio * 2 + 4, raio * 2 + 4),
        quadro * CFrame.new(0, altura + 1, 0) * CFrame.Angles(0, 0, math.pi / 2),
        true
    )
    teto.Shape, teto.Color, teto.Material = Enum.PartType.Cylinder, corRocha, Enum.Material.Rock
    for indice = 0, 31 do
        local angulo = indice * math.pi / 16
        local aberto = false
        for _, boca in aberturas do
            local diferenca = math.atan2(math.sin(angulo - boca), math.cos(angulo - boca))
            if math.abs(diferenca) < math.asin(math.min(0.9, 11 / raio)) then
                aberto = true
            end
        end
        if not aberto then
            local posicao = Vector3.new(math.sin(angulo) * raio, 0, math.cos(angulo) * raio)
            local parede = quadro * CFrame.lookAt(posicao, Vector3.zero)
            criarPeca(
                sala,
                "LimiteCamara",
                Vector3.new(raio * math.pi / 16 + 1, altura, 2),
                parede * CFrame.new(0, altura / 2, 0),
                true
            ).Color =
                corRocha
            local rocha = colocarModulo(
                sala,
                "ParedeEstratificada",
                parede * CFrame.Angles(0, math.pi / 2, 0),
                altura,
                corRocha
            )
            local malha = rocha:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
            malha.Size = Vector3.new(5, altura, raio * math.pi / 16 + 2)
            malha.CFrame = parede * CFrame.new(0, altura / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
            if indice % 5 == 0 then
                colocarCristais(
                    sala,
                    quadro * CFrame.new(posicao * 0.8),
                    4 + indice % 3,
                    ambar,
                    indice % 10 == 0
                )
            end
        end
    end
    for _, angulo in aberturas do
        local posicao = Vector3.new(math.sin(angulo) * raio, 0, math.cos(angulo) * raio)
        local boca = quadro * CFrame.lookAt(posicao, Vector3.zero)
        criarPeca(sala, "PisoDaBoca", Vector3.new(26, 2, 14), boca * CFrame.new(0, -1, 0), true)
        for _, lado in { -1, 1 } do
            criarPeca(
                sala,
                "VedacaoLateralBoca",
                Vector3.new(4, 16, 20),
                boca * CFrame.new(lado * 10, 8, 0),
                true
            ).Color =
                corRocha
        end
        if altura > 17 then
            criarPeca(
                sala,
                "FechoSobreBoca",
                Vector3.new(raio * 0.7 + 3, altura - 16, 4),
                boca * CFrame.new(0, (altura + 16) / 2, 0),
                true
            ).Color =
                corRocha
        end
        colocarModulo(sala, "ArcoRuina", boca, 16, corRuina)
    end
    if raio >= 30 then
        -- Marco central pequeno: as duas laterais permanecem livres para contornar perseguidores.
        colocarCristais(sala, quadro, if ambar then 9 else 12, ambar, true)
        local base = criarPeca(
            sala,
            "BaseDoMarcoCentral",
            Vector3.new(0.6, 11, 11),
            quadro * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
            true
        )
        base.Shape = Enum.PartType.Cylinder
        for indice = 0, 5 do
            local angulo = (indice + 0.5) * math.pi / 3
            local posicao =
                Vector3.new(math.sin(angulo) * (raio - 10), 0, math.cos(angulo) * (raio - 10))
            colocarModulo(
                sala,
                "PilastraRuina",
                quadro * CFrame.new(posicao),
                if ambar then 12 else 15,
                corRuina
            )
        end
        colocarPlaca(
            sala,
            quadro * CFrame.new(-9, 0, raio - 9),
            if ambar then "CAMARA DAS RUINAS" else "JARDIM DOS CRISTAIS"
        )
        if ambar then
            colocarModulo(
                sala,
                "ArcoRuina",
                quadro * CFrame.new(-13, 0, -12) * CFrame.Angles(0, 0.5, 0),
                14,
                corRuina
            )
        else
            for indice, posicao in
                { Vector3.new(-15, 0, -11), Vector3.new(16, 0, 8), Vector3.new(14, 0, -14) }
            do
                colocarCristais(
                    sala,
                    quadro * CFrame.new(posicao) * CFrame.Angles(0, indice, 0),
                    5 + indice,
                    false,
                    false
                )
            end
        end
        -- Reusa os mesmos modelos aprovados; conserva tambem os exemplares antigos.
        for indice, posicao in { Vector3.new(-raio + 9, 0, 11), Vector3.new(-raio + 11, 0, 16) } do
            local caixa = armazenamento.Content.Props.Cave.AderecosMina.CaixaQuenty:Clone()
            local _, tamanho = caixa:GetBoundingBox()
            caixa:ScaleTo(caixa:GetScale() * (3 + indice * 0.3) / tamanho.Y)
            caixa:PivotTo(quadro * CFrame.new(posicao) * CFrame.Angles(0, indice * 0.25, 0))
            caixa.Parent = sala
        end
    end
    sala.Parent = pai
    task.wait()
end

-- Abre apenas a casca interior: fachada, sockets e props aprovados permanecem intactos.
local function abrirConexoes(caverna: Model, origem: CFrame, arquivo: Folder)
    local especificacoes = {
        { pasta = caverna.MainGallery, nome = "GalleryWall", z = -50, meiaBoca = 5 },
        { pasta = caverna.MainGallery, nome = "GalleryWall", z = -235, meiaBoca = 10 },
    }
    for _, especificacao in especificacoes do
        for _, parede in especificacao.pasta:GetChildren() do
            if parede:IsA("BasePart") and parede.Name == especificacao.nome then
                local centro = origem:PointToObjectSpace(parede.Position)
                local minimo, maximo = centro.Z - parede.Size.Z / 2, centro.Z + parede.Size.Z / 2
                local inicio, fim =
                    especificacao.z - especificacao.meiaBoca,
                    especificacao.z + especificacao.meiaBoca
                if minimo < fim and maximo > inicio then
                    for _, limites in
                        { { minimo, math.max(minimo, inicio) }, { math.min(maximo, fim), maximo } }
                    do
                        local comprimento = limites[2] - limites[1]
                        if comprimento > 0.1 then
                            local copia = parede:Clone()
                            copia.Size = Vector3.new(parede.Size.X, parede.Size.Y, comprimento)
                            copia.CFrame = origem
                                * CFrame.new(centro.X, centro.Y, (limites[1] + limites[2]) / 2)
                            copia.Parent = especificacao.pasta
                        end
                    end
                    parede.Parent = arquivo
                end
            end
        end
    end
    local inferior = caverna.MinaAbandonada.CorredoresProfundos
    for _, objeto in caverna.MinaAbandonada:GetDescendants() do
        if
            objeto:IsA("BasePart")
            and (
                objeto.Name == "BaseMineral"
                or objeto.Name == "CristalAntigo"
                or objeto.Name == "PontaCristal"
            )
        then
            objeto.Parent = arquivo
        end
    end
    -- Abre a extremidade subterranea da rampa, mantendo sua frente e um lintel superior.
    for _, parede in caverna:GetChildren() do
        if
            parede:IsA("BasePart")
            and parede.Name:match("^RampWall")
            and not parede:GetAttribute("BocaRetornoAberta")
        then
            local comprimento = parede.Size.Z
            local corte = -27
            local frente = parede:Clone()
            frente.Size = Vector3.new(parede.Size.X, parede.Size.Y, comprimento / 2 - corte)
            frente.CFrame = parede.CFrame * CFrame.new(0, 0, (comprimento / 2 + corte) / 2)
            frente:SetAttribute("BocaRetornoAberta", true)
            frente.Parent = caverna
            local lintel = parede:Clone()
            lintel.Name = "LintelRetornoRampa"
            lintel.Size = Vector3.new(parede.Size.X, 6, comprimento / 2 + corte)
            lintel.CFrame = parede.CFrame
                * CFrame.new(0, parede.Size.Y / 2 - 3, (-comprimento / 2 + corte) / 2)
            lintel.Parent = caverna
            parede.Parent = arquivo
        end
    end
    for _, parede in inferior:GetChildren() do
        if
            parede:IsA("BasePart")
            and (parede.Name == "ParedePatamarFundo" or parede.Name == "ParedeViradaDireita")
        then
            parede.Parent = arquivo
        end
    end
    -- Um esteio da versao anterior ocupa exatamente a boca do novo atalho.
    for _, objeto in inferior:GetChildren() do
        if objeto:IsA("BasePart") then
            local posicao = origem:PointToObjectSpace(objeto.Position)
            if
                posicao.X > 75
                and math.abs(posicao.Z + 399) < 2
                and (
                    objeto.Name == "EsteioMadeira"
                    or objeto.Name == "CintaFerro"
                    or objeto.Name == "MaoFrancesa"
                )
            then
                objeto.Parent = arquivo
            end
        end
    end
end

function DiversidadeMina.Aplicar(mundo: Model): Model
    local caverna = mundo.CaveSector :: Model
    local existente = caverna:FindFirstChild("RedeExploracao")
    if existente then
        require(script.Parent.AcabamentoConexoesMina).Aplicar(mundo)
        return existente :: Model
    end
    assert(
        armazenamento.Content.Props.Cave:FindFirstChild("KitBlenderMina"),
        "Importe o kit Blender antes de aplicar"
    )
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local rede = Instance.new("Model")
    rede.Name = "RedeExploracao"
    rede:SetAttribute("VersaoExploracao", 1)
    rede:SetAttribute("CaminhosRetorno", 3)
    rede.WorldPivot = origem
    local arquivo = Instance.new("Folder")
    arquivo.Name = "BackupConexoesMina_" .. os.time()
    arquivo.Parent = armazenamento
    abrirConexoes(caverna, origem, arquivo)
    local v = Vector3.new
    for _, lado in { -1, 1 } do
        local nome = if lado < 0 then "Oeste" else "Leste"
        local x = lado * 128
        local rota = Instance.new("Model")
        rota.Name = "Rota" .. nome
        rota.Parent = rede
        criarTrecho(
            rota,
            origem,
            "Acesso" .. nome,
            v(lado * 16, 0, -50),
            v(x - lado * 12, 0, -50),
            8,
            16
        )
        criarTrecho(
            rota,
            origem,
            "Galeria" .. nome,
            v(x, 0, -62),
            v(x, -8, if lado < 0 then -201 else -197),
            18,
            18
        )
        criarTrecho(
            rota,
            origem,
            "Ligacao" .. nome,
            v(lado * 16, 0, -235),
            v(x - lado * (if lado < 0 then 34 else 38), -8, -235),
            18,
            18
        )
        -- Patamar aberto na curva de acesso; paredes somente nas faces exteriores.
        local canto = origem * CFrame.new(x, 0, -50)
        criarPeca(rota, "PisoVirada", Vector3.new(24, 2, 20), canto * CFrame.new(0, -1, -3), true)
        criarPeca(rota, "TetoVirada", Vector3.new(24, 2, 22), canto * CFrame.new(0, 18, -3), true).Color =
            corRocha
        criarPeca(
            rota,
            "ParedeExternaVirada",
            Vector3.new(2, 18, 22),
            canto * CFrame.new(lado * 11, 9, -3),
            true
        ).Color =
            corRocha
        criarPeca(
            rota,
            "ParedeFrontalVirada",
            Vector3.new(24, 18, 2),
            canto * CFrame.new(0, 9, 7),
            true
        ).Color =
            corRocha
        colocarPlaca(rota, origem * CFrame.new(x - lado * 7, 0, -68), "ENTRADA ↑")
        criarSala(
            rede,
            origem,
            if lado < 0 then "CamaraDasRuinas" else "JardimDosCristais",
            v(x, -8, -235),
            if lado < 0 then 34 else 38,
            26,
            { 0, math.pi, -lado * math.pi / 2 },
            lado < 0
        )
        if lado < 0 then
            criarTrecho(rota, origem, "RampaOeste", v(x, -8, -269), v(x, -12, -351), 18, 20)
            criarTrecho(
                rota,
                origem,
                "RetornoOeste",
                v(x + 14, -12, -365),
                v(-14, -12, -365),
                18,
                20
            )
            criarTrecho(
                rota,
                origem,
                "LigacaoProfundaOeste",
                v(0, -12, -330),
                v(0, -12, -353),
                18,
                20
            )
            criarSala(rede, origem, "CurvaOeste", v(x, -12, -365), 14, 20, { 0, math.pi / 2 }, true)
            criarSala(
                rede,
                origem,
                "EncruzilhadaProfunda",
                v(0, -12, -365),
                14,
                20,
                { 0, -math.pi / 2 },
                true
            )
        else
            criarTrecho(rota, origem, "RampaLeste", v(x, -8, -273), v(x, -12, -302), 18, 20)
            criarTrecho(
                rota,
                origem,
                "RetornoLeste",
                v(78, -12, -317),
                v(x - 15, -12, -317),
                18,
                20
            )
            criarSala(
                rede,
                origem,
                "RotundaLeste",
                v(x, -12, -317),
                15,
                22,
                { 0, -math.pi / 2, math.pi },
                false
            )
            criarTrecho(
                rota,
                origem,
                "RampaSantuarioLeste",
                v(x, -12, -332),
                v(x, -24, -385),
                18,
                20
            )
            criarTrecho(
                rota,
                origem,
                "AtalhoSantuario",
                v(80, -24, -399),
                v(x - 14, -24, -399),
                18,
                20
            )
            criarSala(
                rede,
                origem,
                "CurvaSantuario",
                v(x, -24, -399),
                14,
                20,
                { 0, -math.pi / 2 },
                false
            )
            -- Abre a parede lateral da galeria profunda somente no atalho.
            for _, parede in caverna.MinaAbandonada.CorredoresProfundos:GetChildren() do
                if parede:IsA("BasePart") and parede.Name == "ParedeCorredor" then
                    local posicao = origem:PointToObjectSpace(parede.Position)
                    if posicao.X > 79 and posicao.Z < -366 and parede.Size.Z > 40 then
                        for _, limites in { { -432, -409 }, { -389, -366 } } do
                            local copia = parede:Clone()
                            copia.Size = Vector3.new(2, parede.Size.Y, limites[2] - limites[1])
                            copia.CFrame = origem
                                * CFrame.new(posicao.X, posicao.Y, (limites[1] + limites[2]) / 2)
                            copia.Parent = parede.Parent
                        end
                        parede.Parent = arquivo
                    end
                end
            end
        end
    end
    local detalhes = Instance.new("Model")
    detalhes.Name = "DetalhesBlenderGaleria"
    for indice, z in { -70, -110, -145, -190, -217, -253 } do
        colocarCristais(
            detalhes,
            origem * CFrame.new(if indice % 2 == 0 then -13 else 13, 0, z),
            3 + indice % 3,
            indice % 3 == 0,
            false
        )
    end
    colocarPlaca(detalhes, origem * CFrame.new(8, 0, -58), "ENTRADA ↑  |  3 ROTAS")
    colocarPlaca(detalhes, origem * CFrame.new(8, 0, -228), "RUINAS ←  |  CRISTAIS →")
    colocarModulo(detalhes, "ArcoRuina", origem * CFrame.new(0, 0, -235), 16, corRuina)
    colocarCristais(detalhes, origem * CFrame.new(56, -24, -379), 5, false, false)
    colocarCristais(detalhes, origem * CFrame.new(76, -24, -413), 6, false, false)
    detalhes.Parent = rede
    rede.Parent = caverna
    require(script.Parent.AcabamentoConexoesMina).Aplicar(mundo)
    return rede
end

return DiversidadeMina

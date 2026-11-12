--!strict

local Deposito = game:GetService("ServerStorage")
local Colecao = game:GetService("CollectionService")

local Importador = {}

local function criarParte(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    colide: boolean
): Part
    local parte = Instance.new("Part")
    parte.Name, parte.Size, parte.CFrame = nome, tamanho, quadro
    parte.Anchored, parte.Transparency = true, 1
    parte.CanCollide, parte.CanQuery, parte.CanTouch = colide, colide, false
    parte.Parent = pai
    return parte
end

function Importador.CriarCobertura(sala: Model): Model
    local existente = sala:FindFirstChild("CoberturaSolida")
    if existente and existente:IsA("Model") then
        return existente
    end
    local cobertura = Instance.new("Model")
    cobertura.Name = "CoberturaSolida"
    local quadro = sala:GetPivot()

    local function criarBloco(nome: string, tamanho: Vector3, posicao: CFrame)
        local bloco = criarParte(cobertura, nome, tamanho, quadro * posicao, true)
        bloco.Transparency, bloco.CastShadow = 0, true
        bloco.Material, bloco.Color = Enum.Material.Slate, Color3.fromRGB(29, 31, 42)
    end
    criarBloco("LajeOpaca", Vector3.new(266, 6, 286), CFrame.new(0, 87, -130))
    for indice = 1, 31 do
        local angulo = indice * math.pi * 2 / 32
        criarBloco(
            "FechamentoSuperior_" .. indice,
            Vector3.new(26, 25, 12),
            CFrame.new(math.sin(angulo) * 111, 75.5, -130 + math.cos(angulo) * 117)
                * CFrame.Angles(0, angulo, 0)
        )
    end
    criarBloco("FechamentoSobreEntrada", Vector3.new(32, 53.5, 12), CFrame.new(0, 61.25, -13))
    criarBloco("LateralVestibuloEsquerda", Vector3.new(3, 90, 32), CFrame.new(-13.5, 42, -7))
    criarBloco("LateralVestibuloDireita", Vector3.new(3, 90, 32), CFrame.new(13.5, 42, -7))
    criarBloco("FundoVestibulo", Vector3.new(30, 90, 4), CFrame.new(0, 42, 10))
    local malhas = sala:FindFirstChild("MalhasBlender")
    local teto = if malhas then malhas:FindFirstChild("Teto_Basalto") else nil
    if teto and teto:IsA("MeshPart") then
        teto.DoubleSided, teto.CastShadow = true, true
    end
    cobertura.Parent = sala
    sala:SetAttribute("VersaoArena", 6)
    return cobertura
end

function Importador.CriarModelo(original: Model): Model
    local piso = original:FindFirstChild("Piso_Basalto", true)
    assert(piso and piso:IsA("MeshPart"), "FBX sem piso de referencia")
    local escala = 220 / piso.Size.X
    local sala = Instance.new("Model")
    sala.Name = "ArenaGuardiao"
    sala:SetAttribute("OrigemModelo", "Blender 5.2")
    sala:SetAttribute("VersaoArena", 6)
    local visual = Instance.new("Folder")
    visual.Name, visual.Parent = "MalhasBlender", sala
    for _, objeto in original:GetDescendants() do
        if objeto:IsA("MeshPart") then
            local malha = objeto:Clone()
            malha:ClearAllChildren()
            malha.Size = objeto.Size * escala
            malha.CFrame = CFrame.Angles(0, math.pi, 0)
                * (CFrame.new(objeto.Position * escala) * objeto.CFrame.Rotation)
            malha.Anchored, malha.CanCollide, malha.CanQuery, malha.CanTouch =
                true, false, false, false
            malha.Color = Color3.new(1, 1, 1)
            if string.find(malha.Name, "Cristal") then
                malha.Color = if string.find(malha.Name, "Azul")
                    then Color3.fromRGB(68, 91, 128)
                    else Color3.fromRGB(126, 65, 173)
                malha.Material, malha.Transparency = Enum.Material.Glass, 0.04
            elseif string.find(malha.Name, "Ouro") then
                malha.Color, malha.Material = Color3.fromRGB(174, 126, 58), Enum.Material.Metal
            elseif string.find(malha.Name, "Entalhe") then
                malha.Color, malha.Material = Color3.fromRGB(13, 24, 32), Enum.Material.Slate
            else
                malha.Material = Enum.Material.Slate
            end
            malha.Parent = visual
        end
    end
    local colisores = Instance.new("Folder")
    colisores.Name, colisores.Parent = "Colisores", sala
    criarParte(colisores, "PisoContinuo", Vector3.new(220, 2, 232), CFrame.new(0, 0, -130), true)
    criarParte(colisores, "PisoVestibulo", Vector3.new(24, 2, 30), CFrame.new(0, 0, -7), true)
    for indice = 1, 31 do
        local angulo = indice * math.pi * 2 / 32
        criarParte(
            colisores,
            "Parede_" .. indice,
            Vector3.new(24, 64, 10),
            CFrame.new(math.sin(angulo) * 111, 32, -130 + math.cos(angulo) * 117)
                * CFrame.Angles(0, angulo, 0),
            true
        )
    end
    for _, lado in { -1, 1 } do
        criarParte(
            colisores,
            "Umbral",
            Vector3.new(6, 32, 10),
            CFrame.new(lado * 15, 16, -14),
            true
        )
        for _, z in { -55, -100, -145, -190 } do
            local x = lado * (if z == -55 or z == -190 then 52 else 78)
            criarParte(colisores, "Contraforte", Vector3.new(7, 44, 10), CFrame.new(x, 23, z), true)
            criarParte(
                colisores,
                "BaseContraforte",
                Vector3.new(11, 4, 14),
                CFrame.new(x, 3, z),
                true
            )
            criarParte(colisores, "Capitel", Vector3.new(12, 3, 15), CFrame.new(x, 44, z), true)
            for _, deslocamento in { -4, 0, 4 } do
                criarParte(
                    colisores,
                    "CristalLateral",
                    Vector3.new(1.8, 7, 1.8),
                    CFrame.new(x - lado * 8, 4.5, z + deslocamento),
                    true
                )
            end
        end
        criarParte(
            colisores,
            "BracoTrono",
            Vector3.new(4, 10, 15),
            CFrame.new(lado * 10, 10, -229),
            true
        )
        criarParte(
            colisores,
            "PilarTrono",
            Vector3.new(4, 34, 5),
            CFrame.new(lado * 11, 20, -235),
            true
        )
        for _, cristal in
            { { 24, -226, 28, 4 }, { 33, -234, 19, 3 }, { 20, -239, 34, 3 }, { 30, -214, 12, 2.5 } }
        do
            criarParte(
                colisores,
                "CristalTrono",
                Vector3.new(cristal[4] * 1.2, cristal[3] * 0.7, cristal[4] * 1.2),
                CFrame.new(lado * cristal[1], 1 + cristal[3] * 0.35, cristal[2]),
                true
            )
        end
    end
    criarParte(colisores, "Lintel", Vector3.new(36, 6, 10), CFrame.new(0, 32, -14), true)
    criarParte(colisores, "Teto", Vector3.new(220, 2, 232), CFrame.new(0, 84, -130), true)
    for indice = 0, 3 do
        criarParte(
            colisores,
            "DegrauTrono",
            Vector3.new(46 - indice * 4, 1.6, 32 - indice * 3),
            CFrame.new(0, 1 + indice * 0.8, -218 - indice * 2),
            true
        )
    end
    criarParte(colisores, "AssentoTrono", Vector3.new(16, 5, 12), CFrame.new(0, 8, -229), true)
    criarParte(colisores, "EncostoTrono", Vector3.new(17, 26, 4), CFrame.new(0, 21, -235), true)
    local conector = criarParte(sala, "Connector", Vector3.new(2, 2, 2), CFrame.identity, false)
    sala.PrimaryPart = conector
    criarParte(sala, "EnemyAnchor", Vector3.new(3, 1, 3), CFrame.new(0, 1.5, -138), false)
    criarParte(sala, "LootAnchor", Vector3.new(3, 1, 3), CFrame.new(0, 1.5, -130), false)
    criarParte(sala, "RoomBounds", Vector3.new(218, 80, 252), CFrame.new(0, 40, -119), false)
    criarParte(sala, "ReturnPoint", Vector3.new(4, 4, 4), CFrame.new(0, 3, 5), false)
    local luzes = Instance.new("Folder")
    luzes.Name, luzes.Parent = "Iluminacao", sala
    for indice, posicao in
        {
            Vector3.new(-55, 22, -75),
            Vector3.new(55, 22, -75),
            Vector3.new(-65, 24, -150),
            Vector3.new(65, 24, -150),
            Vector3.new(-24, 22, -222),
            Vector3.new(24, 22, -222),
            Vector3.new(0, 30, -222),
            Vector3.new(0, 32, -65),
            Vector3.new(0, 32, -130),
            Vector3.new(0, 32, -185),
        }
    do
        local apoio =
            criarParte(luzes, "ApoioLuz_" .. indice, Vector3.one, CFrame.new(posicao), false)
        local luz = Instance.new("PointLight")
        luz.Name = "LuzAncestral"
        luz.Color = if indice <= 6
            then Color3.fromRGB(191, 153, 222)
            else Color3.fromRGB(222, 211, 230)
        luz.Range = if indice <= 6 then 42 else 60
        luz.Brightness = if indice <= 6 then 0.85 else 1.5
        luz.Shadows = false
        luz.Parent = apoio
    end
    require(game.ReplicatedStorage.Shared.Ambiente.IluminacaoElemental).AplicarSala(sala)
    Importador.CriarCobertura(sala)
    return sala
end

function Importador.Aplicar(identificador: number): Model
    assert(not game:GetService("RunService"):IsRunning(), "Importacao somente em edicao")
    local original = game:GetService("InsertService"):LoadAsset(identificador)
    original.Name = "ArenaGuardiaoBlenderOriginalV5"
    local sala = Importador.CriarModelo(original)
    sala:SetAttribute("IdentificadorAsset", tostring(identificador))
    local catalogo = Deposito.Content.Props.Cave.EncounterRooms
    local anterior = catalogo:FindFirstChild(sala.Name)
    if anterior then
        local arquivo = Instance.new("Folder")
        arquivo.Name = "BackupArenaGuardiao_" .. os.time()
        arquivo.Parent = Deposito
        anterior.Parent = arquivo
    end
    original.Parent = Deposito
    sala.Parent = catalogo
    for _, ponto in Colecao:GetTagged("EncounterSocket") do
        if
            ponto:IsDescendantOf(workspace)
            and ponto:GetAttribute("IdInimigoFixo") == "CaveGuardian"
        then
            ponto:SetAttribute("ModeloSalaFixo", "ArenaGuardiao")
        end
    end
    local anteriorPrevia = workspace:FindFirstChild("PreviaArenaGuardiao")
    if anteriorPrevia then
        anteriorPrevia:Destroy()
    end
    local previa = sala:Clone()
    previa.Name = "PreviaArenaGuardiao"
    previa:PivotTo(CFrame.new(12000, 0, 12000))
    previa.Parent = workspace
    return sala
end

return Importador

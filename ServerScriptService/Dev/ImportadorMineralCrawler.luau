--!strict

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local InsertService = game:GetService("InsertService")

local ImportadorMineralCrawler = {}

local IDS_ANIMACOES = {
    Idle = "129739489959810",
    Walk = "89829219448641",
    Attack = "101680450035522",
    Death = "78284595207569",
}

-- Prepara os clipes publicados antes de alterar o catálogo usado pelo jogo.
function ImportadorMineralCrawler.ObterSequencias(): { [string]: KeyframeSequence }
    local sequencias = {}
    for nome, id in IDS_ANIMACOES do
        local sequencia = KeyframeSequenceProvider:GetKeyframeSequenceAsync("rbxassetid://" .. id)
        assert(#sequencia:GetKeyframes() > 0, `Sequência {nome} vazia`)
        sequencia.Name = "MineralCrawler_" .. nome
        sequencia:SetAttribute("VersaoRig", 1)
        sequencias[nome] = sequencia
    end
    return sequencias
end

-- Adapta uma cópia do pacote importado ao contrato Humanoid da IA existente.
function ImportadorMineralCrawler.PrepararModelo(origem: Model): Model
    local modelo = origem:Clone()
    modelo.Name = "CaveCrawler"
    local malha = modelo:FindFirstChildWhichIsA("MeshPart", true)
    assert(malha, "Malha do MineralCrawler ausente")
    local quantidadeOssos = 0
    for _, objeto in malha:GetDescendants() do
        if objeto:IsA("Bone") then
            quantidadeOssos += 1
        end
    end
    assert(quantidadeOssos == 22, "MineralCrawler precisa preservar os 22 bones")
    -- O pacote original permanece intacto; a cópia usa Humanoid e ajustes locais.
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("PackageLink") or objeto:IsA("AnimationController") then
            objeto:Destroy()
        end
    end
    modelo:ScaleTo(0.65)
    local ossoRaiz = malha:FindFirstChild("Root") :: Bone
    assert(ossoRaiz and ossoRaiz:IsA("Bone"), "Bone Root ausente")
    malha.CFrame = CFrame.new(-ossoRaiz.CFrame.Position)
    malha.Anchored = false
    malha.CanCollide = false
    malha.CanTouch = false
    malha.CanQuery = true
    malha.Massless = true
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Size = Vector3.new(2, 0.6, 2)
    raiz.CFrame = CFrame.new(0, 0.3, 0)
    raiz.Transparency = 1
    raiz.Anchored = false
    raiz.CanCollide = true
    raiz.RootPriority = 127
    raiz.Parent = modelo
    modelo.PrimaryPart = raiz
    local junta = Instance.new("Motor6D")
    junta.Name = "JuntaMalha"
    junta.Part0 = raiz
    junta.Part1 = malha
    junta.C0 = raiz.CFrame:ToObjectSpace(malha.CFrame)
    junta.C1 = CFrame.identity
    junta.Parent = raiz
    local humanoide = Instance.new("Humanoid")
    humanoide.Name = "Humanoid"
    humanoide.HipHeight = 0
    humanoide.RequiresNeck = false
    humanoide.BreakJointsOnDeath = false
    humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoide.Parent = modelo
    local animador = Instance.new("Animator")
    animador.Parent = humanoide
    modelo:SetAttribute("OrigemModelo", "BlenderMineralCrawler")
    modelo:SetAttribute("IdAssetModelo", "74721478802050")
    modelo:SetAttribute("VersaoRig", 1)
    modelo:SetAttribute("PropContract", "CreatureV1")
    return modelo
end

-- Instala o template e o catálogo, mantendo backups do modelo e dos clipes anteriores.
function ImportadorMineralCrawler.Instalar(origem: Model?): Model
    local criaturas = ServerStorage.Content.Props.Creatures
    local anterior = criaturas:FindFirstChild("CaveCrawler")
    assert(
        not anterior or anterior:GetAttribute("OrigemModelo") ~= "BlenderMineralCrawler",
        "MineralCrawler já instalado"
    )
    local sequencias = ImportadorMineralCrawler.ObterSequencias()
    local pacote: Model? = nil
    if not origem then
        pacote = InsertService:LoadAsset(74721478802050)
        local malha = pacote:FindFirstChildWhichIsA("MeshPart", true)
        assert(
            malha and malha.Parent:IsA("Model"),
            "Pacote publicado não contém o modelo esperado"
        )
        origem = malha.Parent :: Model
    end
    local modelo = ImportadorMineralCrawler.PrepararModelo(origem :: Model)
    if pacote then
        pacote:Destroy()
    end
    local backup = Instance.new("Folder")
    backup.Name = "BackupMineralCrawler_" .. tostring(os.time())
    backup.Parent = ServerStorage
    if anterior then
        anterior.Parent = backup
    end
    local monstros = ReplicatedStorage.Shared.Animations.Monsters
    local catalogoAnterior = monstros:FindFirstChild("CaveCrawler")
    if catalogoAnterior then
        catalogoAnterior.Parent = backup
        catalogoAnterior.Name = "AnimacoesCaveCrawlerAnteriores"
    end
    local catalogo = Instance.new("Folder")
    catalogo.Name = "CaveCrawler"
    for nome, id in IDS_ANIMACOES do
        local animacao = Instance.new("Animation")
        animacao.Name = nome
        animacao.AnimationId = "rbxassetid://" .. id
        animacao:SetAttribute("VersaoRig", 1)
        animacao.Parent = catalogo
    end
    catalogo.Parent = monstros
    modelo.Parent = criaturas
    local pastaSequencias = ServerStorage:FindFirstChild("AnimacoesMineralCrawler")
    if pastaSequencias then
        pastaSequencias.Parent = backup
    end
    pastaSequencias = Instance.new("Folder")
    pastaSequencias.Name = "AnimacoesMineralCrawler"
    for _, sequencia in sequencias do
        sequencia.Parent = pastaSequencias
    end
    pastaSequencias.Parent = ServerStorage
    return modelo
end

return ImportadorMineralCrawler

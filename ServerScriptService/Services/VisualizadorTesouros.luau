--!strict

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local NumberFormat = require(ReplicatedStorage.Shared.Utils.NumberFormat)
local TreasureEconomy = require(ReplicatedStorage.Shared.Loot.TreasureEconomy)

local Types = require(ReplicatedStorage.Shared.Types)

local VisualizadorTesouros = {}

type DadosCarga = {
    Identificador: string,
    Recompensa: string,
    Tipo: Types.CargoKind,
    Nivel: number,
    Raridade: Types.Rarity,
    RendaPorSegundo: number,
}

local function obterPartePrimaria(model: Model): BasePart?
    local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
    if primary then
        model.PrimaryPart = primary
    end
    return primary
end

-- Localiza no catálogo privado de props a pasta da categoria solicitada.
local function obterPastaObjetos(category: string): Folder?
    local content = ServerStorage:FindFirstChild("Content")
    local props = if content then content:FindFirstChild("Props") else nil
    local folder = if props then props:FindFirstChild(category) else nil
    return if folder and folder:IsA("Folder") then folder else nil
end

-- Resolve o template de baú ou tesouro pelo tipo e recompensa, priorizando uma variante específica de raridade.
local function obterModelo(kind: string, rewardId: string, rarity: string?): Model?
    local treasures = obterPastaObjetos("Treasures")
    local reward = TreasureDefinitions.ObterPorId(rewardId)
    if not treasures or not reward then
        return nil
    end
    local propName = if kind == "Chest" then TreasureConfig.ChestPropName else reward.ModelId
    local rarityTemplateName = if kind == "Chest" and rarity
        then `{propName}_{rarity}`
        else propName
    local template = treasures:FindFirstChild(rarityTemplateName)
        or treasures:FindFirstChild(propName)
    return if template and template:IsA("Model") then template else nil
end

local function configurarFisicaMundo(model: Model)
    local primary = obterPartePrimaria(model)
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = descendant == primary
            descendant.CanTouch = true
            descendant.Massless = false
        end
    end
end

-- Remove do Player os atributos replicados que representam uma carga vulnerável atualmente transportada.
local function limparAtributosCarga(player: Player)
    player:SetAttribute("CarryingTreasure", false)
    player:SetAttribute("CarryingVulnerableCargo", false)
    player:SetAttribute("CargoKind", "")
    player:SetAttribute("CargoTier", 0)
    player:SetAttribute("TreasureName", "")
    player:SetAttribute("TreasureRarity", "")
    player:SetAttribute("CargoWeightClass", "")
    player:SetAttribute("CargoIncomePerSecond", 0)
end

-- Espelha no Player a identidade, raridade, peso e renda da carga transportada para interface e regras de movimento.
local function atualizarAtributosCarga(player: Player, state: DadosCarga)
    local reward =
        assert(TreasureDefinitions.ObterPorId(state.Recompensa), "recompensa de carga desconhecida")
    player:SetAttribute("CarryingTreasure", true)
    player:SetAttribute("CarryingVulnerableCargo", true)
    player:SetAttribute("CargoKind", state.Tipo)
    player:SetAttribute("CargoTier", state.Nivel)
    player:SetAttribute(
        "TreasureName",
        if state.Tipo == "Chest" then `Baú Vulnerável T{state.Nivel}` else reward.DisplayName
    )
    player:SetAttribute("TreasureRarity", state.Raridade)
    player:SetAttribute("CargoWeightClass", reward.WeightClass)
    player:SetAttribute("CargoIncomePerSecond", state.RendaPorSegundo)
end

-- Clona do catálogo o modelo correspondente ao estado da carga e grava nele os atributos necessários para identificação.
local function criarModeloMundo(state: DadosCarga): Model
    local template = obterModelo(state.Tipo, state.Recompensa, state.Raridade)
    assert(template, `RUM: template de carga ausente para {state.Tipo}/{state.Recompensa}`)
    local model = template:Clone()
    model.Name = `{state.Tipo}_{state.Identificador}`
    model:SetAttribute("CargoInstanceId", state.Identificador)
    model:SetAttribute("CargoSecurity", "Vulnerable")
    model:SetAttribute("CargoKind", state.Tipo)
    model:SetAttribute("CargoTier", state.Nivel)
    model:SetAttribute("Rarity", state.Raridade)
    model:SetAttribute("IncomePerSecond", state.RendaPorSegundo)
    if state.Tipo == "Treasure" then
        model:SetAttribute("DefinitionId", state.Recompensa)
    end
    CollectionService:AddTag(model, "CargoPickup")
    return model
end

local function aplicarVisualRaridade(model: Model, reward: Types.TreasureDefinition)
    local primary = obterPartePrimaria(model)
    if not primary then
        return
    end
    local visual = reward.VisualConfig
    if not model:GetAttribute("RarityVisualApplied") then
        model:ScaleTo(visual.Scale)
        model:SetAttribute("RarityVisualApplied", true)
    end
    if visual.GlowBrightness > 0 and not primary:FindFirstChild("RarityGlow") then
        local light = Instance.new("PointLight")
        light.Name, light.Color, light.Brightness, light.Range, light.Shadows =
            "RarityGlow", visual.Color, visual.GlowBrightness, visual.GlowRange, false
        light.Parent = primary
    end
    if visual.ParticleRate > 0 and not primary:FindFirstChild("RarityParticles") then
        local attachment = Instance.new("Attachment")
        attachment.Name, attachment.Parent = "RarityParticles", primary
        local particles = Instance.new("ParticleEmitter")
        particles.Texture, particles.Color, particles.LightEmission, particles.Rate =
            "rbxasset://textures/particles/sparkles_main.dds",
            ColorSequence.new(visual.Color),
            0.8,
            visual.ParticleRate
        particles.Lifetime, particles.Speed, particles.SpreadAngle =
            NumberRange.new(0.5, 1.1), NumberRange.new(0.5, 1.5), Vector2.new(180, 180)
        particles.Parent = attachment
    end
end

-- Monta sobre um baú o painel de contagem regressiva e devolve os elementos atualizados durante sua abertura.
local function criarPainelAbertura(primary: BasePart, color: Color3): (TextLabel, Frame)
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "OpeningTimer"
    billboard.Size = UDim2.fromScale(5, 1.6)
    billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
    billboard.AlwaysOnTop = false
    billboard.MaxDistance = 20
    billboard.Adornee = primary
    billboard.Parent = primary

    local label = Instance.new("TextLabel")
    label.Name = "OpeningTime"
    label.Size = UDim2.fromScale(1, 0.68)
    label.BackgroundTransparency = 1
    label.TextColor3 = color
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.TextStrokeTransparency = 1
    label.TextScaled = true
    label.Font = Enum.Font.GothamBlack
    label.Parent = billboard
    local labelOutline = Instance.new("UIStroke")
    labelOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    labelOutline.Color = Color3.new(0, 0, 0)
    labelOutline.Thickness = 2
    labelOutline.Parent = label

    local track = Instance.new("Frame")
    track.Name = "OpeningProgressTrack"
    track.Position = UDim2.fromScale(0.1, 0.8)
    track.Size = UDim2.fromScale(0.8, 0.08)
    track.BackgroundColor3 = Color3.new(1, 1, 1)
    track.BackgroundTransparency = 0.72
    track.ClipsDescendants = true
    track.Parent = billboard
    local trackCorner = Instance.new("UICorner")
    trackCorner.CornerRadius = UDim.new(0.5, 0)
    trackCorner.Parent = track

    local fill = Instance.new("Frame")
    fill.Name = "OpeningProgress"
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = color
    fill.BorderSizePixel = 0
    fill.Parent = track
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = fill
    return label, fill
end

-- Cria um BillboardGui textual reutilizável sobre a peça, com cor e conteúdo definidos pelo chamador.
local function criarPainelFlutuante(
    primary: BasePart,
    name: string,
    text: string,
    color: Color3
): TextLabel
    local billboard = Instance.new("BillboardGui")
    billboard.Name, billboard.Size, billboard.StudsOffsetWorldSpace, billboard.AlwaysOnTop, billboard.MaxDistance, billboard.Adornee =
        name, UDim2.fromScale(4.8, 1.2), Vector3.new(0, 2.6, 0), false, 20, primary
    billboard.Parent = primary
    local label = Instance.new("TextLabel")
    label.Name, label.Size, label.BackgroundTransparency = "Value", UDim2.fromScale(1, 1), 1
    label.Text, label.TextColor3, label.TextStrokeTransparency, label.TextScaled, label.Font =
        text, color, 1, true, Enum.Font.GothamBlack
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.Parent = billboard
    local outline = Instance.new("UIStroke")
    outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    outline.Color = Color3.new(0, 0, 0)
    outline.Thickness = 2
    outline.Parent = label
    return label
end

function VisualizadorTesouros:LimparVisualPedestal(pedestal: BasePart)
    for _, name in { "DisplayedTreasure", "OpeningChest" } do
        local visual = pedestal:FindFirstChild(name)
        if visual then
            visual:Destroy()
        end
    end
end

-- Reconstrói o conteúdo visual do pedestal a partir do registro persistido, incluindo raridade, renda ou progresso de abertura.
function VisualizadorTesouros:RenderizarPedestal(
    pedestal: BasePart,
    record: Types.TreasureRecord?,
    agora: number
)
    self:LimparVisualPedestal(pedestal)
    if not record then
        return
    end
    local reward = TreasureDefinitions.ObterPorId(record.DefinitionId)
    local isOpening = record.State == "Opening"
    local template = if reward
        then obterModelo(
            if isOpening then "Chest" else "Treasure",
            record.DefinitionId,
            reward.Rarity
        )
        else nil
    if not template or not reward then
        return
    end
    local visual = template:Clone()
    visual.Name = if isOpening then "OpeningChest" else "DisplayedTreasure"
    visual.Parent = pedestal
    visual:PivotTo(pedestal.CFrame * CFrame.new(0, 2, 0))
    for _, descendant in visual:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
        end
    end
    aplicarVisualRaridade(visual, reward)
    local primary = obterPartePrimaria(visual)
    if primary then
        if isOpening then
            local label, fill = criarPainelAbertura(primary, reward.VisualConfig.Color)
            label.Text = `ABRINDO • {math.max(0, record.OpenCompleteAt - agora)}s`
            local duration = TreasureEconomy.calcularSegundosAbertura(
                record.DefinitionId,
                record.IncomePerSecond
            )
            fill.Size =
                UDim2.fromScale(math.clamp(1 - (record.OpenCompleteAt - agora) / duration, 0, 1), 1)
        else
            criarPainelFlutuante(
                primary,
                "IncomeBillboard",
                `+${NumberFormat.compactar(record.IncomePerSecond)}/s`,
                Color3.fromRGB(80, 255, 84)
            )
        end
    end
end

function VisualizadorTesouros:AtualizarAbertura(
    pedestal: BasePart,
    registro: Types.TreasureRecord,
    agora: number
)
    local restante = math.max(0, registro.OpenCompleteAt - agora)
    local texto = pedestal:FindFirstChild("OpeningTime", true)
    if texto and texto:IsA("TextLabel") then
        texto.Text = `ABRINDO • {restante}s`
    end
    local progresso = pedestal:FindFirstChild("OpeningProgress", true)
    if progresso and progresso:IsA("Frame") then
        local duracao = TreasureEconomy.calcularSegundosAbertura(
            registro.DefinitionId,
            registro.IncomePerSecond
        )
        progresso.Size = UDim2.fromScale(math.clamp(1 - restante / duracao, 0, 1), 1)
    end
end

VisualizadorTesouros.ObterModelo = obterModelo
VisualizadorTesouros.ObterPartePrimaria = obterPartePrimaria
VisualizadorTesouros.CriarModeloMundo = criarModeloMundo
VisualizadorTesouros.ConfigurarFisicaMundo = configurarFisicaMundo
VisualizadorTesouros.AtualizarAtributosCarga = atualizarAtributosCarga
VisualizadorTesouros.LimparAtributosCarga = limparAtributosCarga

return VisualizadorTesouros

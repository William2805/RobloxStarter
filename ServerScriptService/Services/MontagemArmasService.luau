--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local MontagemArmasService = {}

-- Referência da guarda aprovada: transforma o antigo ajuste do punho em
-- uma empunhadura fixa. Nenhuma trilha anima a espada separadamente.
local orientacaoFixaPunho = CFrame.new(
    0,
    0,
    0,
    0.30671319365501404,
    0.1781870573759079,
    0.934973955154419,
    0.6083942651748657,
    0.718738853931427,
    -0.33655744791030884,
    -0.731972336769104,
    0.6720594763755798,
    0.11203869432210922
):Inverse()

-- Prepara uma peça visual da espada para ser leve, não colidível e opcionalmente usar o material definido pela arma.
local function configurarParte(parte: BasePart, materialSubstituto: Enum.Material?)
    parte.Anchored = false
    parte.CanCollide = false
    parte.CanTouch = false
    parte.CanQuery = false
    parte.Massless = true
    if materialSubstituto then
        parte.Material = materialSubstituto
    end
end

-- Identifica o eixo local correspondente ao maior comprimento do modelo para orientar cabo, trilha e empunhadura.
local function obterEixoDominante(tamanho: Vector3): Vector3
    if tamanho.X >= tamanho.Y and tamanho.X >= tamanho.Z then
        return Vector3.xAxis
    elseif tamanho.Y >= tamanho.Z then
        return Vector3.yAxis
    end
    return Vector3.zAxis
end

-- Reutiliza um Attachment nomeado na peça ou cria um novo ponto para efeitos visuais da lâmina.
local function garantirAnexo(pai: BasePart, nome: string): Attachment
    local existente = pai:FindFirstChild(nome)
    if existente and existente:IsA("Attachment") then
        return existente
    end
    local anexo = Instance.new("Attachment")
    anexo.Name = nome
    anexo.Parent = pai
    return anexo
end

-- Calcula a rotação de 180 graus ao redor do eixo longo usada por modelos cujo cabo foi exportado invertido.
local function calcularEmpunhaduraInvertida(visual: Model, cabo: BasePart): CFrame
    local referencialLimites, tamanhoLimites = visual:GetBoundingBox()
    local eixoLocal = obterEixoDominante(tamanhoLimites)
    local direcaoLongitudinal = referencialLimites:VectorToWorldSpace(eixoLocal).Unit
    local perpendicular = direcaoLongitudinal:Cross(cabo.CFrame.UpVector)
    if perpendicular.Magnitude < 0.001 then
        perpendicular = direcaoLongitudinal:Cross(cabo.CFrame.RightVector)
    end
    local eixoLocalCabo = cabo.CFrame:VectorToObjectSpace(perpendicular.Unit)
    return CFrame.fromAxisAngle(eixoLocalCabo, math.pi)
end

-- Desloca o visual para alinhar a extremidade configurada da lâmina ao Handle invisível, aplicando uma pequena inserção no cabo.
local function posicionarExtremidadeNoCabo(visual: Model, cabo: BasePart, recuo: number)
    local referencialLimites, tamanhoLimites = visual:GetBoundingBox()
    local eixo = obterEixoDominante(tamanhoLimites)
    local comprimento = math.max(tamanhoLimites.X, tamanhoLimites.Y, tamanhoLimites.Z)
    local metadeComprimento = comprimento * 0.5
    local extremidadePositiva = referencialLimites:PointToWorldSpace(eixo * metadeComprimento)
    local extremidadeNegativa = referencialLimites:PointToWorldSpace(-eixo * metadeComprimento)
    local posicaoPivo = visual:GetPivot().Position

    -- O pivô de alguns FBXs fica na ponta da lâmina. Nesses casos, o extremo
    -- oposto é o cabo que deve coincidir com o Handle invisível da Tool.
    local extremidadeEmpunhadura = if (extremidadePositiva - posicaoPivo).Magnitude
            > (extremidadeNegativa - posicaoPivo).Magnitude
        then extremidadePositiva
        else extremidadeNegativa
    local recuoSeguro = math.clamp(recuo, 0, metadeComprimento * 0.9)
    local pontoEmpunhadura =
        extremidadeEmpunhadura:Lerp(referencialLimites.Position, recuoSeguro / metadeComprimento)
    local deslocamento = cabo.Position - pontoEmpunhadura
    visual:PivotTo(CFrame.new(deslocamento) * visual:GetPivot())
end

-- Alinha a lâmina real ao braço R6, compensando os -90 graus do RightGrip.
local function calcularEmpunhaduraR6(visual: Model, cabo: BasePart): CFrame
    local caixa, tamanho = visual:GetBoundingBox()
    local eixo = caixa:VectorToWorldSpace(obterEixoDominante(tamanho)).Unit
    if (caixa.Position - cabo.Position):Dot(eixo) < 0 then
        eixo = -eixo
    end
    local direcao = cabo.CFrame:VectorToObjectSpace(eixo)
    local referencia = if math.abs(direcao:Dot(Vector3.zAxis)) < 0.95
        then Vector3.zAxis
        else Vector3.xAxis
    return CFrame.lookAt(Vector3.zero, direcao, referencia) * orientacaoFixaPunho
end

-- Aplica à espada os efeitos definidos de destaque, trilha, partículas e luz sem criar componentes desativados desnecessários.
local function garantirEfeitos(
    visual: Model,
    partePrincipal: BasePart,
    definicao: Types.WeaponDefinition
)
    local efeitos = definicao.Effects
    if not visual:FindFirstChild("SwordHighlight") then
        local destaque = Instance.new("Highlight")
        destaque.Name = "SwordHighlight"
        destaque.Adornee = visual
        destaque.FillColor = efeitos.AccentColor
        destaque.FillTransparency = efeitos.HighlightFillTransparency
        destaque.OutlineColor = efeitos.AccentColor
        destaque.OutlineTransparency = efeitos.HighlightOutlineTransparency
        destaque.DepthMode = Enum.HighlightDepthMode.Occluded
        destaque.Parent = visual
    end

    local anexoEfeito = garantirAnexo(partePrincipal, "SwordEffectAttachment")

    if efeitos.ParticleRate > 0 and not anexoEfeito:FindFirstChild("SwordParticles") then
        local particulas = Instance.new("ParticleEmitter")
        particulas.Name = "SwordParticles"
        particulas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        particulas.Color = ColorSequence.new(efeitos.AccentColor)
        particulas.LightEmission = 0.8
        particulas.Rate = efeitos.ParticleRate
        particulas.Lifetime = NumberRange.new(0.25, 0.55)
        particulas.Speed = NumberRange.new(0.15, 0.6)
        particulas.SpreadAngle = Vector2.new(35, 35)
        particulas.Parent = anexoEfeito
    end

    if efeitos.LightBrightness > 0 and not partePrincipal:FindFirstChild("SwordGlow") then
        local luz = Instance.new("PointLight")
        luz.Name = "SwordGlow"
        luz.Color = efeitos.AccentColor
        luz.Brightness = efeitos.LightBrightness
        luz.Range = efeitos.LightRange
        luz.Shadows = false
        luz.Parent = partePrincipal
    end

    if efeitos.TrailEnabled and not partePrincipal:FindFirstChild("SwordTrail") then
        local referencialLimites, tamanhoLimites = visual:GetBoundingBox()
        local eixo = obterEixoDominante(tamanhoLimites)
        local metadeComprimento = math.max(tamanhoLimites.X, tamanhoLimites.Y, tamanhoLimites.Z)
            * 0.48
        local baseMundo = referencialLimites:PointToWorldSpace(-eixo * metadeComprimento)
        local pontaMundo = referencialLimites:PointToWorldSpace(eixo * metadeComprimento)

        local anexoBase = garantirAnexo(partePrincipal, "SwordTrailBase")
        anexoBase.Position = partePrincipal.CFrame:PointToObjectSpace(baseMundo)
        local anexoPonta = garantirAnexo(partePrincipal, "SwordTrailTip")
        anexoPonta.Position = partePrincipal.CFrame:PointToObjectSpace(pontaMundo)

        local trilha = Instance.new("Trail")
        trilha.Name = "SwordTrail"
        trilha.Attachment0 = anexoBase
        trilha.Attachment1 = anexoPonta
        trilha.Color = ColorSequence.new(efeitos.AccentColor)
        trilha.Lifetime = efeitos.TrailLifetime
        trilha.LightEmission = 0.65
        trilha.FaceCamera = true
        trilha.Parent = partePrincipal
    end
end

-- Monta a Tool de arma com orientação e efeitos da definição, sem entregá-la ao jogador.
function MontagemArmasService.MontarArma(
    definicao: Types.WeaponDefinition,
    modelo: Model,
    identificadorProprietario: number,
    tipoRigue: Enum.HumanoidRigType?
): Tool
    assert(modelo:IsA("Model"), "MontagemArmasService.MontarArma requer um modelo Model")
    local visual = modelo:Clone()
    visual.Name = "Visual"
    local partePrincipal = visual.PrimaryPart or visual:FindFirstChildWhichIsA("BasePart", true)
    if not partePrincipal then
        visual:Destroy()
    end
    assert(partePrincipal, `Template de arma {definicao.TemplateName} não possui BasePart`)
    visual.PrimaryPart = partePrincipal

    local ferramenta = Instance.new("Tool")
    ferramenta.Name = definicao.DisplayName
    ferramenta.ToolTip = definicao.ToolTip
    ferramenta.CanBeDropped = false
    ferramenta.RequiresHandle = true
    ferramenta:SetAttribute("ItemType", "Weapon")
    ferramenta:SetAttribute("WeaponId", definicao.Id)
    ferramenta:SetAttribute("WeaponLevel", definicao.Level)
    ferramenta:SetAttribute("InventoryOwnerUserId", identificadorProprietario)

    local cabo = Instance.new("Part")
    cabo.Name = "Handle"
    cabo.Size = Vector3.new(0.6, 2.6, 0.6)
    cabo.Transparency = 1
    configurarParte(cabo, nil)
    cabo.Parent = ferramenta
    visual.Parent = ferramenta
    visual:PivotTo(cabo.CFrame * definicao.VisualOffset)
    local pontoEmpunhadura = visual:FindFirstChild("RUM_GripAttachment", true)
    if pontoEmpunhadura and pontoEmpunhadura:IsA("Attachment") then
        local deslocamento = cabo.Position - pontoEmpunhadura.WorldPosition
        visual:PivotTo(CFrame.new(deslocamento) * visual:GetPivot())
    elseif definicao.GripAtOppositeLongAxisEnd then
        posicionarExtremidadeNoCabo(visual, cabo, definicao.GripInset)
    end
    if definicao.FlipGripLongAxis then
        ferramenta.Grip = calcularEmpunhaduraInvertida(visual, cabo)
    end

    local empunhaduraOriginal = ferramenta.Grip
    local empunhaduraR6 = CFrame.new(empunhaduraOriginal.Position)
        * calcularEmpunhaduraR6(visual, cabo)
    if tipoRigue == Enum.HumanoidRigType.R6 then
        ferramenta.Grip = empunhaduraR6
    end
    ferramenta.Equipped:Connect(function()
        local personagem = ferramenta.Parent
        local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
        ferramenta.Grip = if humanoide and humanoide.RigType == Enum.HumanoidRigType.R6
            then empunhaduraR6
            else empunhaduraOriginal
        -- O RightGrip padrão do Roblox mantém a Tool rígida em relação
        -- ao braço. Mudanças de direção vêm somente da pose do braço.
    end)

    for _, descendente in visual:GetDescendants() do
        if descendente:IsA("BasePart") then
            configurarParte(descendente, definicao.Effects.MaterialOverride)
            local solda = Instance.new("WeldConstraint")
            solda.Name = "SwordWeld"
            solda.Part0 = cabo
            solda.Part1 = descendente
            solda.Parent = descendente
        end
    end
    garantirEfeitos(visual, partePrincipal, definicao)
    CollectionService:AddTag(ferramenta, "WeaponTool")

    return ferramenta
end

return MontagemArmasService

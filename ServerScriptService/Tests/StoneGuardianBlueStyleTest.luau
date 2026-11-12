--!strict

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local STONE_DEEP = Color3.fromRGB(45, 54, 65)
local EYE_BLUE = Color3.fromRGB(65, 210, 255)

local REQUIRED_BODY_PARTS = {
    "ChestPlate",
    "BellyStone",
    "ChestBevel_L",
    "ChestBevel_R",
    "ChestGem3D",
    "ChestGemGlowCore",
    "ShoulderPlate_L",
    "ShoulderPlate_R",
    "ShoulderCrystal_L_Core",
    "ShoulderCrystal_R_Core",
    "ForearmShield_L",
    "ForearmShield_R",
    "Fist_L",
    "Fist_R",
    "KneePlate_L",
    "KneePlate_R",
    "Foot_L",
    "Foot_R",
    "WaistCenter",
}

local ACTIVE_HEAD_PARTS = {
    "HeadStoneTop_Center",
    "HeadStoneTop_L",
    "HeadStoneTop_R",
    "HeadCheek_L",
    "HeadCheek_R",
    "FaceSlit",
    "Eye_L",
    "Eye_R",
    "ForeheadGemRecess",
    "ForeheadGem3D",
    "HeadCrack",
    "HeadHighlight",
    "HeadChip",
}

local REMOVED_HEAD_PARTS = {
    "HoodTop",
    "HoodSide_L",
    "HoodSide_R",
    "HoodVoid",
    "Head_Edge",
}

-- Calcula no espaço local da Head a caixa total ocupada pelas peças ativas do novo estilo facial.
local function obterLimitesVisuais(head: BasePart, style: Folder): Vector3
    local minPoint = Vector3.new(math.huge, math.huge, math.huge)
    local maxPoint = Vector3.new(-math.huge, -math.huge, -math.huge)

    for _, name in ACTIVE_HEAD_PARTS do
        local part = style:FindFirstChild(name)
        assert(part and part:IsA("BasePart"), `{style.Parent.Name}: detalhe {name} ausente`)
        local halfSize = part.Size / 2
        for _, xSign in { -1, 1 } do
            for _, ySign in { -1, 1 } do
                for _, zSign in { -1, 1 } do
                    local worldPoint = part.CFrame:PointToWorldSpace(
                        Vector3.new(halfSize.X * xSign, halfSize.Y * ySign, halfSize.Z * zSign)
                    )
                    local point = head.CFrame:PointToObjectSpace(worldPoint)
                    minPoint = Vector3.new(
                        math.min(minPoint.X, point.X),
                        math.min(minPoint.Y, point.Y),
                        math.min(minPoint.Z, point.Z)
                    )
                    maxPoint = Vector3.new(
                        math.max(maxPoint.X, point.X),
                        math.max(maxPoint.Y, point.Y),
                        math.max(maxPoint.Z, point.Z)
                    )
                end
            end
        end
    end

    return maxPoint - minPoint
end

-- Confirma que cada detalhe facial está unido diretamente à Head por uma WeldConstraint válida.
local function validarSoldaCabeca(part: BasePart, head: BasePart)
    local weld = part:FindFirstChildOfClass("WeldConstraint")
    assert(weld, `{part.Name}: detalhe sem WeldConstraint`)
    assert(
        (weld.Part0 == head and weld.Part1 == part) or (weld.Part0 == part and weld.Part1 == head),
        `{part.Name}: detalhe não está soldado diretamente ao Head`
    )
end

-- Valida contrato, física, composição, materiais e proporções do estilo azul em um modelo de runtime ou rig de edição.
-- Retorna a pasta e seus limites para que o teste confirme paridade entre as duas representações.
local function validarEstilo(
    model: Model,
    expectedHeadSize: Vector3,
    expectedStylePartCount: number
)
    assert(model:GetAttribute("VisualVersion") == 6, `{model.Name}: versão visual incorreta`)
    assert(
        model:GetAttribute("StyleName") == "StoneGuardianBlueGemHood",
        `{model.Name}: estilo azul V6 ausente`
    )
    assert(
        model:GetAttribute("HeadStyleName") == "AngularStoneSlitV1",
        `{model.Name}: estilo angular da cabeça ausente`
    )
    assert(
        model:GetAttribute("HeadStoneCount") == 5,
        `{model.Name}: quantidade de pedras da cabeça incorreta`
    )
    assert(
        model:GetAttribute("HeadFaceProfile") == "NarrowAngularSlitV1",
        `{model.Name}: perfil facial incorreto`
    )
    assert(
        model.PrimaryPart and model.PrimaryPart.Name == "HumanoidRootPart",
        `{model.Name}: PrimaryPart inválida`
    )

    local head = model:FindFirstChild("Head")
    assert(head and head:IsA("BasePart"), `{model.Name}: Head ausente`)
    assert(
        head.Size:FuzzyEq(expectedHeadSize, 0.001),
        `{model.Name}: tamanho da Head estrutural foi alterado`
    )
    assert(head.Transparency == 1, `{model.Name}: Head estrutural deveria continuar invisível`)
    assert(
        not head.Anchored and not head.CanCollide and not head.CanTouch and not head.CanQuery,
        `{model.Name}: física da Head foi alterada`
    )

    local headJoint = model.Torso:FindFirstChild("HeadJoint")
    assert(headJoint and headJoint:IsA("Motor6D"), `{model.Name}: HeadJoint ausente`)
    assert(
        headJoint.Part0 == model.Torso and headJoint.Part1 == head,
        `{model.Name}: HeadJoint desconectado`
    )

    local style = model:FindFirstChild("GuardianBlueStyleV6")
    assert(style and style:IsA("Folder"), `{model.Name}: pasta GuardianBlueStyleV6 ausente`)

    local stylePartCount = 0
    for _, descendant in style:GetDescendants() do
        if descendant:IsA("BasePart") then
            stylePartCount += 1
            assert(not descendant.Anchored, `{descendant.Name}: detalhe ancorado`)
            assert(not descendant.CanCollide, `{descendant.Name}: detalhe com colisão`)
            assert(not descendant.CanTouch, `{descendant.Name}: detalhe com toque`)
            assert(not descendant.CanQuery, `{descendant.Name}: detalhe consultável`)
            assert(descendant.Massless, `{descendant.Name}: detalhe precisa ser Massless`)
            assert(
                descendant:FindFirstChildOfClass("WeldConstraint"),
                `{descendant.Name}: detalhe sem solda`
            )
        end
    end
    assert(
        stylePartCount == expectedStylePartCount,
        `{model.Name}: quantidade de detalhes incorreta: {stylePartCount}`
    )

    for _, name in REQUIRED_BODY_PARTS do
        assert(style:FindFirstChild(name), `{model.Name}: detalhe corporal {name} ausente`)
    end
    for _, name in REMOVED_HEAD_PARTS do
        assert(not style:FindFirstChild(name), `{model.Name}: detalhe antigo {name} ainda existe`)
    end
    for _, name in ACTIVE_HEAD_PARTS do
        local part = style:FindFirstChild(name)
        assert(part and part:IsA("BasePart"), `{model.Name}: detalhe novo {name} ausente`)
        validarSoldaCabeca(part, head)
        if part:IsA("Part") then
            assert(
                part.Shape ~= Enum.PartType.Ball,
                `{model.Name}: {name} ainda usa forma arredondada`
            )
        end
    end

    local faceSlit = style.FaceSlit :: BasePart
    assert(
        faceSlit.Size:FuzzyEq(Vector3.new(2.20, 0.45, 0.18), 0.001),
        `{model.Name}: dimensões da fenda incorretas`
    )
    assert(
        faceSlit.Material == Enum.Material.SmoothPlastic and faceSlit.Color == STONE_DEEP,
        `{model.Name}: acabamento da fenda incorreto`
    )
    assert(faceSlit.Reflectance == 0, `{model.Name}: fenda não deve ter Reflectance`)

    for _, eyeName in { "Eye_L", "Eye_R" } do
        local eye = style:FindFirstChild(eyeName) :: BasePart
        assert(
            eye.Size:FuzzyEq(Vector3.new(0.40, 0.28, 0.12), 0.001),
            `{model.Name}: tamanho de {eyeName} incorreto`
        )
        assert(
            eye.Material == Enum.Material.Neon and eye.Color == EYE_BLUE,
            `{model.Name}: acabamento de {eyeName} incorreto`
        )
        local light = eye:FindFirstChildOfClass("PointLight")
        assert(light, `{model.Name}: PointLight existente de {eyeName} não foi preservado`)
        assert(
            math.abs(light.Brightness - 0.4) < 0.001,
            `{model.Name}: Brightness de {eyeName} incorreto`
        )
        assert(math.abs(light.Range - 3.5) < 0.001, `{model.Name}: Range de {eyeName} incorreto`)
    end

    assert(
        style.ForeheadGem3D:IsA("UnionOperation"),
        `{model.Name}: gema da testa deixou de usar a geometria existente`
    )
    assert(
        style.ForeheadGem3D.Size:FuzzyEq(Vector3.new(0.50, 0.65, 0.25), 0.001),
        `{model.Name}: tamanho da gema da testa incorreto`
    )
    assert(
        style.ForeheadGemRecess.Size:FuzzyEq(Vector3.new(0.59, 0.77, 0.30), 0.001),
        `{model.Name}: encaixe da gema incorreto`
    )

    local bounds = obterLimitesVisuais(head, style)
    assert(
        bounds.X >= 3.2 and bounds.X <= 3.8,
        `{model.Name}: largura visual fora do intervalo: {bounds.X}`
    )
    assert(
        bounds.Y >= 1.8 and bounds.Y <= 2.3,
        `{model.Name}: altura visual fora do intervalo: {bounds.Y}`
    )
    assert(
        bounds.Z >= 2.2 and bounds.Z <= 2.7,
        `{model.Name}: profundidade visual fora do intervalo: {bounds.Z}`
    )
    assert(
        faceSlit.Size.X / bounds.X >= 0.55 and faceSlit.Size.X / bounds.X <= 0.65,
        `{model.Name}: proporção horizontal da fenda incorreta`
    )
    assert(
        faceSlit.Size.Y / bounds.Y >= 0.20 and faceSlit.Size.Y / bounds.Y <= 0.25,
        `{model.Name}: proporção vertical da fenda incorreta`
    )

    local motorCount = 0
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("Motor6D") then
            motorCount += 1
            assert(descendant.Part0 and descendant.Part1, `{descendant.Name}: Motor6D desconectado`)
        end
    end
    assert(motorCount == 11, `{model.Name}: quantidade de Motor6D incorreta: {motorCount}`)

    return style, bounds
end

-- Confirma que template e rig compartilham o mesmo estilo angular azul sem alterar estrutura, física ou articulações.

return function()
    local runtime = ServerStorage.Content.Props.Creatures:FindFirstChild("StoneBrute")
    assert(runtime and runtime:IsA("Model"), "template StoneBrute ausente")
    assert(runtime:GetAttribute("PropContract") == "CreatureV1", "contrato do StoneBrute inválido")
    local humanoid = runtime:FindFirstChildOfClass("Humanoid")
    assert(
        humanoid and humanoid:FindFirstChildOfClass("Animator"),
        "Humanoid/Animator do StoneBrute ausente"
    )

    local rigFolder = Workspace:FindFirstChild("RUM_AnimationImportRigs")
    local rig = rigFolder and rigFolder:FindFirstChild("AnimationRig_StoneBrute")
    assert(rig and rig:IsA("Model"), "rig visível do StoneBrute ausente")

    -- O rig já não possuía ChestGemRecess antes deste refinamento; mantemos o corpo intacto.
    assert(
        runtime.GuardianBlueStyleV6:FindFirstChild("ChestGemRecess"),
        "encaixe corporal do template ausente"
    )
    local runtimeStyle, runtimeBounds = validarEstilo(runtime, Vector3.new(2.25, 1.55, 1.70), 56)
    local rigStyle, rigBounds = validarEstilo(rig, Vector3.new(1.8111249, 1.2476637, 1.3684056), 55)
    assert(
        runtimeBounds:FuzzyEq(rigBounds, 0.001),
        "dimensões visuais da cabeça divergem entre rig e runtime"
    )

    for _, name in ACTIVE_HEAD_PARTS do
        local runtimePart = runtimeStyle:FindFirstChild(name) :: BasePart
        local rigPart = rigStyle:FindFirstChild(name) :: BasePart
        assert(runtimePart and rigPart, `{name}: paridade de cabeça ausente`)
        assert(
            rigPart.Size:FuzzyEq(runtimePart.Size, 0.001),
            `{name}: tamanho divergente entre rig e runtime`
        )
        assert(rigPart.Color == runtimePart.Color, `{name}: cor divergente entre rig e runtime`)
        assert(
            rigPart.Material == runtimePart.Material,
            `{name}: material divergente entre rig e runtime`
        )
        local runtimeLocal = runtime.Head.CFrame:ToObjectSpace(runtimePart.CFrame)
        local rigLocal = rig.Head.CFrame:ToObjectSpace(rigPart.CFrame)
        assert(
            rigLocal:FuzzyEq(runtimeLocal, 0.001),
            `{name}: posição local divergente entre rig e runtime`
        )
    end
end

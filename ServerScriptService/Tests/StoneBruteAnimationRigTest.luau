--!strict

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local EXPECTED_POSES = {
    HumanoidRootPart = true,
    Torso = true,
    Head = true,
    Arm_L = true,
    Arm_R = true,
    Forearm_L = true,
    Forearm_R = true,
    Core = true,
    Crystal_L = true,
    Crystal_R = true,
    Leg_L = true,
    Leg_R = true,
}

-- Compara números de animação com tolerância para pequenas diferenças de ponto flutuante.
local function validarProximidade(actual: number, expected: number, message: string)
    assert(math.abs(actual - expected) < 0.001, `{message}: esperado {expected}, recebido {actual}`)
end

-- Obtém os Keyframes da sequência em ordem temporal para que início, fim e costuras possam ser validados deterministicamente.
local function ordenarQuadrosChave(sequence: KeyframeSequence): { Keyframe }
    local keyframes = sequence:GetKeyframes()
    table.sort(keyframes, function(a, b)
        return a.Time < b.Time
    end)
    return keyframes
end

-- Indexa os CFrames das poses de um Keyframe pelo nome da parte correspondente no rig.
local function mapearPoses(keyframe: Keyframe): { [string]: CFrame }
    local result = {}
    for _, descendant in keyframe:GetDescendants() do
        if descendant:IsA("Pose") then
            result[descendant.Name] = descendant.CFrame
        end
    end
    return result
end

-- Confirma que dois quadros contêm todas as poses obrigatórias e usam transformações iguais na emenda de um loop.
local function validarPosesCorrespondentes(first: Keyframe, last: Keyframe, message: string)
    local firstPoses = mapearPoses(first)
    local lastPoses = mapearPoses(last)
    for poseName in EXPECTED_POSES do
        assert(firstPoses[poseName], `{message}: pose inicial {poseName} ausente`)
        assert(lastPoses[poseName], `{message}: pose final {poseName} ausente`)
        assert(
            firstPoses[poseName]:FuzzyEq(lastPoses[poseName], 0.001),
            `{message}: costura divergente em {poseName}`
        )
    end
end

-- Verifica metadados, duração, quantidade de quadros, poses completas e ausência de root motion em uma animação do StoneBrute.
-- Retorna os quadros ordenados para validações específicas de costura e marcador de impacto.
local function validarSequencia(
    sequence: KeyframeSequence,
    looped: boolean,
    priority: Enum.AnimationPriority,
    duration: number,
    keyframeCount: number
): { Keyframe }
    assert(sequence.Loop == looped, `{sequence.Name}: configuração de loop incorreta`)
    assert(sequence.Priority == priority, `{sequence.Name}: prioridade incorreta`)

    local keyframes = ordenarQuadrosChave(sequence)
    assert(#keyframes == keyframeCount, `{sequence.Name}: quantidade de keyframes incorreta`)
    validarProximidade(keyframes[1].Time, 0, `{sequence.Name}: início`)
    validarProximidade(keyframes[#keyframes].Time, duration, `{sequence.Name}: duração`)

    for _, keyframe in keyframes do
        local found = {}
        local poseCount = 0
        for _, descendant in keyframe:GetDescendants() do
            if descendant:IsA("Pose") then
                found[descendant.Name] = true
                poseCount += 1
            end
        end
        assert(poseCount == 12, `{sequence.Name}@{keyframe.Time}: frame incompleto`)
        for poseName in EXPECTED_POSES do
            assert(found[poseName], `{sequence.Name}@{keyframe.Time}: pose {poseName} ausente`)
        end
        local rootPose = keyframe:FindFirstChild("HumanoidRootPart")
        assert(rootPose and rootPose:IsA("Pose"), `{sequence.Name}: root pose ausente`)
        assert(
            rootPose.CFrame:FuzzyEq(CFrame.identity, 0.001),
            `{sequence.Name}: root motion não permitido`
        )
    end

    return keyframes
end

-- Remove o prefixo do modelo do FullName para produzir uma chave estável da posição hierárquica da instância.
local function obterCaminhoRelativo(model: Model, instance: Instance): string
    return string.sub(instance:GetFullName(), #model:GetFullName() + 2)
end

-- Indexa todas as BaseParts do modelo por caminho relativo para comparar a estrutura do rig com o template de runtime.
local function mapearPartes(model: Model): { [string]: BasePart }
    local result = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            result[obterCaminhoRelativo(model, descendant)] = descendant
        end
    end
    return result
end

-- Compara rig e template do StoneBrute e valida suas sequências, poses, costuras e marcador único de impacto.

return function()
    local rigFolder = Workspace:FindFirstChild("RUM_AnimationImportRigs")
    local rig = rigFolder and rigFolder:FindFirstChild("AnimationRig_StoneBrute")
    assert(rig and rig:IsA("Model"), "rig de edição do StoneBrute ausente")

    local template = ServerStorage.Content.Props.Creatures:FindFirstChild("StoneBrute")
    assert(template and template:IsA("Model"), "template StoneBrute ausente")
    assert(
        template:GetAttribute("PropContract") == "CreatureV1",
        "contrato do StoneBrute inválido"
    )
    assert(
        template:GetAttribute("SyncedFromRig") == "AnimationRig_StoneBrute",
        "template não foi sincronizado do rig editado"
    )
    assert(template:GetAttribute("RigSyncVersion") == 1, "versão de sincronização incorreta")
    assert(
        template.PrimaryPart and template.PrimaryPart.Name == "HumanoidRootPart",
        "PrimaryPart inválida"
    )
    assert(
        not template:FindFirstChild("AnimSaves"),
        "template jogável não deve carregar AnimSaves"
    )

    local humanoid = template:FindFirstChildOfClass("Humanoid")
    assert(humanoid and humanoid:FindFirstChildOfClass("Animator"), "Humanoid/Animator ausente")
    assert(not humanoid.BreakJointsOnDeath, "morte quebraria o rig antes do clip Death")

    local runtimeParts = mapearPartes(template)
    local rigParts = mapearPartes(rig)
    local runtimePartCount = 0
    for path, runtimePart in runtimeParts do
        runtimePartCount += 1
        local rigPart = rigParts[path]
        assert(rigPart, `{path}: peça editada não foi sincronizada`)
        assert(runtimePart.Size:FuzzyEq(rigPart.Size, 0.001), `{path}: tamanho divergente`)
        assert(runtimePart.Color == rigPart.Color, `{path}: cor divergente`)
        assert(runtimePart.Material == rigPart.Material, `{path}: material divergente`)
        local runtimeLocal = template:GetPivot():ToObjectSpace(runtimePart.CFrame)
        local rigLocal = rig:GetPivot():ToObjectSpace(rigPart.CFrame)
        assert(runtimeLocal:FuzzyEq(rigLocal, 0.001), `{path}: posição local divergente`)
        assert(not runtimePart.Anchored, `{path}: peça jogável ancorada`)
        if runtimePart == template.PrimaryPart then
            assert(
                runtimePart.CanCollide and runtimePart.CanQuery and not runtimePart.Massless,
                "física do HumanoidRootPart incorreta"
            )
        else
            assert(
                not runtimePart.CanCollide and not runtimePart.CanTouch and not runtimePart.CanQuery,
                `{path}: detalhe físico indevido`
            )
            assert(runtimePart.Massless, `{path}: detalhe deveria ser Massless`)
        end
    end
    assert(
        runtimePartCount == 66,
        `quantidade de peças sincronizadas incorreta: {runtimePartCount}`
    )

    local motorCount = 0
    for _, descendant in template:GetDescendants() do
        if descendant:IsA("Motor6D") then
            motorCount += 1
            assert(descendant.Part0 and descendant.Part1, `{descendant.Name}: Motor6D desconectado`)
            assert(
                descendant.Transform:FuzzyEq(CFrame.identity, 0.001),
                `{descendant.Name}: template salvo fora da pose neutra`
            )
        end
    end
    assert(motorCount == 11, `quantidade de Motor6D incorreta: {motorCount}`)
    local headJoint = template.Torso:FindFirstChild("HeadJoint")
    assert(headJoint and headJoint:IsA("Motor6D"), "HeadJoint ausente")
    assert(
        headJoint.Part0 == template.Torso and headJoint.Part1 == template.Head,
        "HeadJoint inválido"
    )

    local animSaves = rig:FindFirstChild("AnimSaves")
    assert(
        animSaves and animSaves:IsA("ObjectValue") and animSaves.Value,
        "referência AnimSaves ausente"
    )
    local save = animSaves.Value
    assert(
        save:IsA("ObjectValue") and save.Value == rig,
        "contêiner de animações aponta para o rig errado"
    )

    local idle = save:FindFirstChild("StoneBrute_Idle") :: KeyframeSequence
    local walk = save:FindFirstChild("StoneBrute_Walk") :: KeyframeSequence
    local attack = save:FindFirstChild("StoneBrute_Attack") :: KeyframeSequence
    local death = save:FindFirstChild("StoneBrute_Death") :: KeyframeSequence
    assert(idle and walk and attack and death, "catálogo de animações do StoneBrute incompleto")

    local idleFrames = validarSequencia(idle, true, Enum.AnimationPriority.Idle, 2.40, 5)
    local walkFrames = validarSequencia(walk, true, Enum.AnimationPriority.Movement, 1.20, 5)
    local attackFrames = validarSequencia(attack, false, Enum.AnimationPriority.Action, 1.35, 6)
    local deathFrames = validarSequencia(death, false, Enum.AnimationPriority.Action4, 1.80, 6)
    validarPosesCorrespondentes(idleFrames[1], idleFrames[#idleFrames], "Idle")
    validarPosesCorrespondentes(walkFrames[1], walkFrames[#walkFrames], "Walk")
    validarPosesCorrespondentes(
        deathFrames[#deathFrames - 1],
        deathFrames[#deathFrames],
        "Death final"
    )

    local hitCount = 0
    local hitTime = -1
    for _, keyframe in attackFrames do
        for _, child in keyframe:GetChildren() do
            if child:IsA("KeyframeMarker") and child.Name == "Hit" then
                hitCount += 1
                hitTime = keyframe.Time
            end
        end
    end
    assert(hitCount == 1, `Attack precisa de um único Hit; recebeu {hitCount}`)
    validarProximidade(hitTime, 0.78, "instante do Hit")
end

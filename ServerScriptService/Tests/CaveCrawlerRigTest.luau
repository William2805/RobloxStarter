--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local ESPECIFICACOES = {
    Idle = { duracao = 3, quadros = 91, repeticao = true, prioridade = Enum.AnimationPriority.Idle },
    Walk = {
        duracao = 1.2,
        quadros = 37,
        repeticao = true,
        prioridade = Enum.AnimationPriority.Movement,
    },
    Attack = {
        duracao = 1.3,
        quadros = 40,
        repeticao = false,
        prioridade = Enum.AnimationPriority.Action,
    },
    Death = {
        duracao = 2.2,
        quadros = 67,
        repeticao = false,
        prioridade = Enum.AnimationPriority.Action4,
    },
}

-- Compara medidas e tempos sem depender de igualdade exata de ponto flutuante.
local function validarProximidade(valor: number, esperado: number, mensagem: string)
    assert(math.abs(valor - esperado) < 0.001, mensagem)
end

-- Verifica o contrato de skinning, física e clipes do MineralCrawler integrado à IA.

return function()
    local modelo = ServerStorage.Content.Props.Creatures.CaveCrawler
    assert(
        modelo:GetAttribute("OrigemModelo") == "BlenderMineralCrawler",
        "MineralCrawler não instalado"
    )
    assert(modelo:GetAttribute("PropContract") == "CreatureV1", "Contrato de criatura inválido")
    local raiz = modelo.PrimaryPart
    assert(raiz and raiz.Name == "HumanoidRootPart", "Raiz da IA ausente")
    assert(raiz.CanCollide and not raiz.Anchored, "Volume de colisão inválido")
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    assert(humanoide and humanoide:FindFirstChildOfClass("Animator"), "Animador da IA ausente")
    assert(not humanoide.RequiresNeck and not humanoide.BreakJointsOnDeath, "Morte quebraria o rig")
    local tamanho = modelo:GetExtentsSize()
    assert(tamanho.X < 8 and tamanho.Y < 4 and tamanho.Z < 4, "Criatura grande demais")
    local malha = modelo:FindFirstChild("MineralCrawlerMesh") :: MeshPart
    assert(malha and malha:IsA("MeshPart"), "Malha importada ausente")
    assert(
        not malha.Anchored and not malha.CanCollide and malha.Massless,
        "Física da malha inválida"
    )
    local superficie = malha:FindFirstChildOfClass("SurfaceAppearance")
    assert(superficie, "SurfaceAppearance ausente")
    -- Os IDs dos mapas exigem capacidade de plugin; o servidor valida sua presença estrutural.
    if not RunService:IsRunning() then
        assert(
            tostring(superficie.ColorMap) ~= "" and tostring(superficie.RoughnessMap) ~= "",
            "Texturas ausentes"
        )
    end
    local junta = raiz:FindFirstChildOfClass("Motor6D")
    assert(junta and junta.Part0 == raiz and junta.Part1 == malha, "Malha desconectada da raiz")
    local ossos: { [string]: Bone } = {}
    local quantidade = 0
    for _, objeto in malha:GetDescendants() do
        if objeto:IsA("Bone") then
            ossos[objeto.Name] = objeto
            quantidade += 1
        end
    end
    assert(
        quantidade == 22 and ossos.Root and ossos.Body and ossos.Head and ossos.Crown,
        "Esqueleto incompleto"
    )
    for _, lado in { "L", "R" } do
        for _, regiao in { "Front", "Middle", "Rear" } do
            local superior = ossos[regiao .. "_" .. lado .. "_Upper"]
            local inferior = ossos[regiao .. "_" .. lado .. "_Lower"]
            local pe = ossos[regiao .. "_" .. lado .. "_Foot"]
            assert(superior and inferior and pe, "Pata incompleta")
            assert(
                superior.Parent == ossos.Body
                    and inferior.Parent == superior
                    and pe.Parent == inferior,
                "Hierarquia da pata inválida"
            )
        end
    end
    local catalogo = ReplicatedStorage.Shared.Animations.Monsters.CaveCrawler
    for nome, especificacao in ESPECIFICACOES do
        local animacao = catalogo:FindFirstChild(nome) :: Animation
        assert(
            animacao
                and animacao:IsA("Animation")
                and animacao.AnimationId:match("^rbxassetid://%d+$"),
            nome .. ": publicação ausente"
        )
        local sequencia = ServerStorage.AnimacoesMineralCrawler:FindFirstChild(
            "MineralCrawler_" .. nome
        ) :: KeyframeSequence
        assert(sequencia and sequencia:IsA("KeyframeSequence"), nome .. ": sequência ausente")
        assert(
            sequencia.Loop == especificacao.repeticao
                and sequencia.Priority == especificacao.prioridade,
            nome .. ": reprodução incorreta"
        )
        local quadros = sequencia:GetKeyframes()
        assert(#quadros == especificacao.quadros, nome .. ": quadros perdidos na conversão")
        table.sort(quadros, function(primeiro, segundo)
            return primeiro.Time < segundo.Time
        end)
        validarProximidade(quadros[1].Time, 0, nome .. ": início incorreto")
        validarProximidade(
            quadros[#quadros].Time,
            especificacao.duracao,
            nome .. ": duração incorreta"
        )
        local impactos = 0
        for _, quadro in quadros do
            local poseRaiz = quadro:FindFirstChild("HumanoidRootPart") :: Pose
            assert(
                poseRaiz and poseRaiz.CFrame:FuzzyEq(CFrame.identity),
                "Animação move a raiz da IA"
            )
            local poseMalha = poseRaiz:FindFirstChild(malha.Name) :: Pose
            assert(
                poseMalha and poseMalha.CFrame:FuzzyEq(CFrame.identity),
                "Animação move a malha inteira"
            )
            local encontradas: { [string]: Pose } = {}
            for _, objeto in poseMalha:GetDescendants() do
                if objeto:IsA("Pose") then
                    encontradas[objeto.Name] = objeto
                end
            end
            for nomeOsso, osso in ossos do
                local pose = encontradas[nomeOsso]
                assert(
                    pose and pose.Parent and pose.Parent.Name == osso.Parent.Name,
                    nome .. ": pose não corresponde ao bone " .. nomeOsso
                )
            end
            for _, marcador in quadro:GetChildren() do
                if marcador:IsA("KeyframeMarker") and marcador.Name == "Hit" then
                    assert(nome == "Attack", "Hit fora do ataque")
                    impactos += 1
                    validarProximidade(quadro.Time, 19 / 30, "Impacto fora do quadro 20")
                end
            end
        end
        assert(impactos == (if nome == "Attack" then 1 else 0), "Quantidade de impactos incorreta")
    end
    local rig = workspace.RUM_AnimationImportRigs.AnimationRig_CaveCrawler
    assert(
        rig:GetAttribute("OrigemModelo") == "BlenderMineralCrawler" and rig.PrimaryPart.Anchored,
        "Rig de edição inválido"
    )
    local referencia = rig:FindFirstChild("AnimSaves") :: ObjectValue
    assert(
        referencia and referencia.Value and (referencia.Value :: ObjectValue).Value == rig,
        "Saves de edição desconectados"
    )
end

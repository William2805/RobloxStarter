--!strict

-- A grama articulada (~800 malhas com ossos) pesa demais no viewport do Studio em Edit.
-- `Preparar()` reduz a altura em 50% (uma vez) e guarda a pasta como molde em
-- ReplicatedStorage.CenarioRuntime, que o Studio não renderiza. Em jogo, o
-- ControladorGramaArticulada clona o molde para o Workspace só no cliente (é visual:
-- sem colisão, sem toque, sem consulta). `Restaurar()` devolve a pasta ao Workspace
-- para edição manual; rode `Preparar()` de novo ao terminar.

local Armazenamento = game:GetService("ReplicatedStorage")
local Execucao = game:GetService("RunService")
local Etiquetas = game:GetService("CollectionService")

local GramaRuntime = {}

local ESCALA_ALTURA = 0.5
local NOME_PASTA = "GramaArticulada"

local function obterRuntime(): Folder
    local runtime = Armazenamento:FindFirstChild("CenarioRuntime")
    if not runtime then
        runtime = Instance.new("Folder")
        runtime.Name = "CenarioRuntime"
        runtime.Parent = Armazenamento
    end
    return runtime :: Folder
end

local function localizarNoWorkspace(): Instance?
    for _, modelo in Etiquetas:GetTagged("GramaArticuladaExterior") do
        if modelo:IsDescendantOf(workspace) then
            local pasta = modelo:FindFirstAncestor(NOME_PASTA)
            if pasta then
                return pasta
            end
        end
    end
    return nil
end

-- Achata cada tufo no eixo vertical da malha mantendo a base apoiada no chão.
local function reduzirAltura(pasta: Instance): number
    local alterados = 0
    for _, malha in pasta:GetDescendants() do
        if malha:IsA("MeshPart") and malha.Name == "FolhagemArticulada" then
            local antes = malha.Size
            local reducao = antes.Y * (1 - ESCALA_ALTURA)
            -- Ossos ficam no espaço da peça: escala Y antes de mexer na peça.
            for _, osso in malha:GetDescendants() do
                if osso:IsA("Bone") then
                    local q = osso.CFrame
                    osso.CFrame = q - q.Position
                        + Vector3.new(q.Position.X, q.Position.Y * ESCALA_ALTURA, q.Position.Z)
                    local original = osso:GetAttribute("QuadroOriginalFolhagem")
                    if typeof(original) == "CFrame" then
                        osso:SetAttribute(
                            "QuadroOriginalFolhagem",
                            original - original.Position
                                + Vector3.new(
                                    original.Position.X,
                                    original.Position.Y * ESCALA_ALTURA,
                                    original.Position.Z
                                )
                        )
                    end
                end
            end
            malha.Size = Vector3.new(antes.X, antes.Y * ESCALA_ALTURA, antes.Z)
            malha.CFrame = malha.CFrame * CFrame.new(0, -reducao / 2, 0)
            alterados += 1
        end
    end
    return alterados
end

function GramaRuntime.Preparar(): { [string]: any }
    assert(not Execucao:IsRunning(), "Use em Edit")
    local runtime = obterRuntime()
    local pasta = localizarNoWorkspace()
    if not pasta then
        local existente = runtime:FindFirstChild(NOME_PASTA)
        return { jaPreparada = existente ~= nil }
    end
    local reduzidos = 0
    if pasta:GetAttribute("EscalaAlturaGrama") ~= ESCALA_ALTURA then
        reduzidos = reduzirAltura(pasta)
        pasta:SetAttribute("EscalaAlturaGrama", ESCALA_ALTURA)
    end
    local paiOriginal = pasta.Parent :: Instance
    pasta:SetAttribute("CaminhoOriginal", paiOriginal:GetFullName())
    local anterior = runtime:FindFirstChild(NOME_PASTA)
    if anterior then
        anterior:Destroy()
    end
    pasta.Parent = runtime
    return { movida = true, tufosReduzidos = reduzidos, origem = paiOriginal:GetFullName() }
end

function GramaRuntime.Restaurar(): boolean
    assert(not Execucao:IsRunning(), "Use em Edit")
    local pasta = obterRuntime():FindFirstChild(NOME_PASTA)
    if not pasta then
        return false
    end
    local caminho = pasta:GetAttribute("CaminhoOriginal")
    local destino: Instance = workspace
    if type(caminho) == "string" then
        local atual: Instance? = game
        for nome in string.gmatch(caminho, "[^%.]+") do
            atual = atual and atual:FindFirstChild(nome)
        end
        if atual then
            destino = atual
        end
    end
    pasta.Parent = destino
    return true
end

return GramaRuntime

--!strict

local Armazenamento = game:GetService("ServerStorage")

local Preparador = {}

function Preparador.Preparar(origem: Instance?): MeshPart
    local caverna = Armazenamento.Content.Props.Cave
    local existente = caverna:FindFirstChild("NevoaChefe")
    if existente and existente:IsA("MeshPart") then
        return existente
    end
    local importado = origem or game:GetService("InsertService"):LoadAsset(6566066361)
    local malha = if importado:IsA("MeshPart")
        then importado
        else importado:FindFirstChildWhichIsA("MeshPart", true)
    assert(malha and malha:IsA("MeshPart"), "Asset de nevoa sem MeshPart")
    local copia = malha:Clone()
    copia:ClearAllChildren() -- Nenhum script ou comportamento externo e importado.
    copia.Name = "NevoaChefe"
    copia.Anchored = true
    copia.CanCollide = false
    copia.CanTouch = false
    copia.CanQuery = false
    copia.CFrame = CFrame.identity
    copia.Parent = caverna
    if not origem then
        importado:Destroy()
    end
    return copia
end

function Preparador.MontarPrevia(): number
    assert(not game:GetService("RunService"):IsRunning(), "Previa somente em Edit")
    local malha = Preparador.Preparar()
    local anterior = workspace:FindFirstChild("PreviaSalasMina")
    if anterior then
        anterior:Destroy()
    end -- Salas antigas passam a existir apenas nas arenas afastadas.
    local previa = workspace:FindFirstChild("PreviaPortasChefes")
    if previa then
        previa:Destroy()
    end
    local pasta = Instance.new("Folder")
    pasta.Name = "PreviaPortasChefes"
    pasta.Parent = workspace
    local porta = require(script.Parent.Parent.Services.PortaNevoaChefe)
    local quantidade = 0
    for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
        if ponto:IsA("BasePart") and ponto:IsDescendantOf(workspace) then
            local modelo, prompt = porta.Criar(pasta, ponto.CFrame, malha)
            modelo.Name = tostring(ponto:GetAttribute("SocketId") or ponto.Name)
            prompt.Enabled = false
            quantidade += 1
        end
    end
    return quantidade
end

return Preparador
 
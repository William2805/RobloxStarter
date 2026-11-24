--!strict

-- Borrao de movimento (somente cliente): enquanto SequenciaOnda, DisparoRapido ou CorteVendaval
-- tocam em qualquer personagem visivel, deixa "fantasmas" do braco direito e da espada, com
-- contorno irregular, que somem por transparencia. Nao envia nada ao servidor.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local Catalogo = require(Config.ConfiguracaoHabilidadesEspadas)
local Visual = require(Config.ConfiguracaoVisualHabilidades)

local Borrao = {}

local DISTANCIA_MAXIMA = 140
local NOMES_BRACO = { "Right Arm", "RightUpperArm", "RightLowerArm", "RightHand" }

type Janela = { number }
type Ativo = {
    Track: AnimationTrack,
    Personagem: Model,
    Janelas: { Janela },
    Ultimo: number,
    Grupos: { Folder },
    Conexoes: { RBXScriptConnection },
}

local ativos: { [AnimationTrack]: Ativo } = {}
local conexoesGlobais: { RBXScriptConnection } = {}
local conexaoLoop: RBXScriptConnection? = nil
local pasta: Folder? = nil
local idsParaJanelas: { [string]: { Janela } } = {}
local rng = Random.new()
local iniciado = false

local function obterPasta(): Folder
    if pasta and pasta.Parent then
        return pasta
    end
    local nova = Instance.new("Folder")
    nova.Name = "BorraoMovimentoLocal"
    nova.Parent = workspace
    pasta = nova
    return nova
end

local function montarIds()
    local janelas = Visual.BorraoMovimento.Janelas
    for nome, id in Catalogo.StarterSword.Animacoes do
        local lista = (janelas :: any)[nome]
        if lista then
            idsParaJanelas[id] = lista
        end
    end
end

local function dentroDaJanela(janelas: { Janela }, tempo: number): boolean
    for _, janela in janelas do
        if tempo >= janela[1] and tempo <= janela[2] then
            return true
        end
    end
    return false
end

local function partesOrigem(personagem: Model): { BasePart }
    local lista = {}
    for _, nome in NOMES_BRACO do
        local parte = personagem:FindFirstChild(nome)
        if parte and parte:IsA("BasePart") then
            table.insert(lista, parte)
        end
    end
    local ferramenta = personagem:FindFirstChildOfClass("Tool")
    if ferramenta then
        for _, descendente in ferramenta:GetDescendants() do
            if descendente:IsA("BasePart") and descendente.Transparency < 1 then
                table.insert(lista, descendente)
            end
        end
    end
    return lista
end

local function copiarParte(origem: BasePart, cfg: any, deslocamento: CFrame): BasePart?
    local ok, copia = pcall(function()
        return origem:Clone()
    end)
    if not ok or not copia then
        return nil
    end
    for _, filho in copia:GetChildren() do
        if not filho:IsA("SpecialMesh") then
            filho:Destroy()
        end
    end
    copia.Name = "Fantasma"
    copia.Anchored = true
    copia.CanCollide = false
    copia.CanTouch = false
    copia.CanQuery = false
    copia.CastShadow = false
    copia.Massless = true
    copia.Material = Enum.Material.Neon
    copia.Color = cfg.Cor
    copia.Transparency = cfg.TransparenciaInicial
    copia.CFrame = origem.CFrame * deslocamento
    return copia
end

local function removerGrupo(ativo: Ativo, grupo: Folder)
    local indice = table.find(ativo.Grupos, grupo)
    if indice then
        table.remove(ativo.Grupos, indice)
    end
    grupo:Destroy()
end

local function criarGrupo(ativo: Ativo)
    local cfg = Visual.BorraoMovimento
    -- Limite por personagem: descarta o mais antigo.
    while #ativo.Grupos >= cfg.Fantasmas do
        removerGrupo(ativo, ativo.Grupos[1])
    end
    local origens = partesOrigem(ativo.Personagem)
    if #origens == 0 then
        return
    end
    local grupo = Instance.new("Folder")
    grupo.Name = "GrupoBorrao"
    local irregular = cfg.Irregularidade
    local tweens = {}
    for _, origem in origens do
        -- Copia exata e 2 copias deslocadas/rotacionadas para o contorno "rabiscado".
        for variante = 0, 2 do
            local deslocamento = CFrame.identity
            if variante > 0 then
                deslocamento = CFrame.new(
                    rng:NextNumber(-irregular, irregular),
                    rng:NextNumber(-irregular, irregular),
                    rng:NextNumber(-irregular, irregular)
                ) * CFrame.Angles(
                    math.rad(rng:NextNumber(-6, 6)),
                    math.rad(rng:NextNumber(-6, 6)),
                    math.rad(rng:NextNumber(-6, 6))
                )
            end
            local copia = copiarParte(origem, cfg, deslocamento)
            if copia then
                if variante > 0 then
                    copia.Transparency = math.min(1, cfg.TransparenciaInicial + 0.2)
                end
                copia.Parent = grupo
                table.insert(
                    tweens,
                    TweenService:Create(
                        copia,
                        TweenInfo.new(cfg.Duracao, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                        { Transparency = 1 }
                    )
                )
            end
        end
    end
    grupo.Parent = obterPasta()
    table.insert(ativo.Grupos, grupo)
    for _, tween in tweens do
        tween:Play()
    end
    Debris:AddItem(grupo, cfg.Duracao + 0.1)
    task.delay(cfg.Duracao + 0.05, function()
        if grupo.Parent then
            removerGrupo(ativo, grupo)
        else
            local indice = table.find(ativo.Grupos, grupo)
            if indice then
                table.remove(ativo.Grupos, indice)
            end
        end
    end)
end

local function visivel(personagem: Model): boolean
    local camera = workspace.CurrentCamera
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    if not camera or not raiz or not raiz:IsA("BasePart") then
        return false
    end
    if (camera.CFrame.Position - raiz.Position).Magnitude > DISTANCIA_MAXIMA then
        return false
    end
    local _, naTela = camera:WorldToViewportPoint(raiz.Position)
    return naTela
end

local function encerrar(track: AnimationTrack)
    local ativo = ativos[track]
    if not ativo then
        return
    end
    ativos[track] = nil
    for _, conexao in ativo.Conexoes do
        conexao:Disconnect()
    end
    for _, grupo in table.clone(ativo.Grupos) do
        grupo:Destroy()
    end
    table.clear(ativo.Grupos)
    if next(ativos) == nil and conexaoLoop then
        conexaoLoop:Disconnect()
        conexaoLoop = nil
    end
end

local function atualizar()
    local intervalo = Visual.BorraoMovimento.Intervalo
    local agora = os.clock()
    for track, ativo in ativos do
        if not ativo.Personagem.Parent then
            encerrar(track)
        elseif
            track.IsPlaying
            and agora - ativo.Ultimo >= intervalo
            and dentroDaJanela(ativo.Janelas, track.TimePosition)
            and visivel(ativo.Personagem)
        then
            ativo.Ultimo = agora
            criarGrupo(ativo)
        end
    end
end

local function acompanhar(animador: Animator, track: AnimationTrack)
    local janelas = idsParaJanelas[track.Animation and track.Animation.AnimationId or ""]
    if not janelas or ativos[track] then
        return
    end
    local personagem = animador:FindFirstAncestorOfClass("Model")
    if not personagem then
        return
    end
    local ativo: Ativo = {
        Track = track,
        Personagem = personagem,
        Janelas = janelas,
        Ultimo = 0,
        Grupos = {},
        Conexoes = {},
    }
    ativos[track] = ativo
    table.insert(ativo.Conexoes, track.Stopped:Connect(function()
        encerrar(track)
    end))
    table.insert(ativo.Conexoes, track.Ended:Connect(function()
        encerrar(track)
    end))
    table.insert(ativo.Conexoes, personagem.AncestryChanged:Connect(function(_, pai)
        if not pai then
            encerrar(track)
        end
    end))
    if not conexaoLoop then
        conexaoLoop = RunService.Heartbeat:Connect(atualizar)
    end
end

local function observar(animador: Animator)
    table.insert(
        conexoesGlobais,
        animador.AnimationPlayed:Connect(function(track)
            acompanhar(animador, track)
        end)
    )
    -- Tracks que ja estavam tocando quando o Animator foi observado.
    for _, track in animador:GetPlayingAnimationTracks() do
        acompanhar(animador, track)
    end
end

function Borrao.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    montarIds()
    for _, descendente in workspace:GetDescendants() do
        if descendente:IsA("Animator") then
            observar(descendente)
        end
    end
    table.insert(
        conexoesGlobais,
        workspace.DescendantAdded:Connect(function(descendente)
            if descendente:IsA("Animator") then
                observar(descendente)
            end
        end)
    )
end

function Borrao.Parar()
    iniciado = false
    for track in table.clone(ativos) do
        encerrar(track)
    end
    for _, conexao in conexoesGlobais do
        conexao:Disconnect()
    end
    table.clear(conexoesGlobais)
    if conexaoLoop then
        conexaoLoop:Disconnect()
        conexaoLoop = nil
    end
    if pasta then
        pasta:Destroy()
        pasta = nil
    end
end

return Borrao

--!strict
-- Tela de carregamento com pre-carregamento real. So apresentacao: nada aqui decide
-- estado de servidor. Unico LocalScript em ReplicatedFirst (autorizado), pois so
-- ReplicatedFirst executa antes do restante do jogo.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local TEMPO_TOTAL = 25
local TEMPO_ANIMACOES = 14
local TEMPO_AMBIENTE = 1.5
local TEMPO_ZONA = 5
local TAMANHO_LOTE = 25
local QUADROS_ESTABILIZACAO = 6
local DURACAO_ESMAECER = 0.6
local TITULO = "Roube uma Masmorra"
local DICAS = {
    "Explore a caverna com cuidado: os cristais iluminam o caminho.",
    "Esquive-se dos ataques para sobreviver aos guardiões.",
    "Prepare suas habilidades antes de enfrentar um chefe.",
    "Tesouros raros escondem-se nas profundezas da masmorra.",
    "Cada espada tem habilidades próprias: aprenda a usá-las.",
}
local COR_FUNDO = Color3.fromRGB(14, 11, 9)
local COR_OURO = Color3.fromRGB(169, 126, 61)
local COR_DESTAQUE = Color3.fromRGB(221, 190, 120)
local COR_TEXTO = Color3.fromRGB(244, 228, 190)
local COR_SUAVE = Color3.fromRGB(174, 155, 117)
local COR_CRISTAL = Color3.fromRGB(110, 150, 230)

local jogador = Players.LocalPlayer
jogador:SetAttribute("CarregamentoConcluido", false)
local inicio = os.clock()

-- Interface -------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "TelaCarregamento"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local raiz = Instance.new("CanvasGroup")
raiz.Name = "Raiz"
raiz.Size = UDim2.fromScale(1, 1)
raiz.BackgroundColor3 = COR_FUNDO
raiz.BorderSizePixel = 0
raiz.Active = true -- Absorve cliques durante o carregamento.
raiz.Parent = gui

local degrade = Instance.new("UIGradient")
degrade.Color = ColorSequence.new(Color3.fromRGB(30, 24, 36), Color3.fromRGB(8, 7, 6))
degrade.Rotation = 90
degrade.Parent = raiz

local cristais: { Frame } = {}
for indice, dados in
    {
        { 0.12, 0.72, 46 },
        { 0.22, 0.82, 30 },
        { 0.84, 0.76, 54 },
        { 0.74, 0.86, 28 },
        { 0.92, 0.9, 36 },
        { 0.06, 0.9, 34 },
    }
do
    local cristal = Instance.new("Frame")
    cristal.Name = "Cristal" .. indice
    cristal.AnchorPoint = Vector2.new(0.5, 0.5)
    cristal.Position = UDim2.fromScale(dados[1], dados[2])
    cristal.Size = UDim2.fromOffset(dados[3], dados[3] * 1.8)
    cristal.Rotation = 45
    cristal.BackgroundColor3 = COR_CRISTAL
    cristal.BackgroundTransparency = 0.7
    cristal.BorderSizePixel = 0
    cristal.Parent = raiz
    local contorno = Instance.new("UIStroke")
    contorno.Color = COR_CRISTAL
    contorno.Transparency = 0.4
    contorno.Parent = cristal
    table.insert(cristais, cristal)
end

local titulo = Instance.new("TextLabel")
titulo.Name = "Titulo"
titulo.AnchorPoint = Vector2.new(0.5, 0.5)
titulo.Position = UDim2.fromScale(0.5, 0.34)
titulo.Size = UDim2.fromScale(0.8, 0.14)
titulo.BackgroundTransparency = 1
titulo.Text = TITULO
titulo.TextColor3 = COR_DESTAQUE
titulo.Font = Enum.Font.Garamond
titulo.TextScaled = true
titulo.Parent = raiz
local limiteTitulo = Instance.new("UITextSizeConstraint")
limiteTitulo.MaxTextSize = 72
limiteTitulo.Parent = titulo

local etapaTexto = Instance.new("TextLabel")
etapaTexto.Name = "Etapa"
etapaTexto.AnchorPoint = Vector2.new(0.5, 0.5)
etapaTexto.Position = UDim2.fromScale(0.5, 0.56)
etapaTexto.Size = UDim2.fromScale(0.8, 0.05)
etapaTexto.BackgroundTransparency = 1
etapaTexto.Text = "Carregando mundo"
etapaTexto.TextColor3 = COR_TEXTO
etapaTexto.Font = Enum.Font.Garamond
etapaTexto.TextScaled = true
etapaTexto.Parent = raiz
local limiteEtapa = Instance.new("UITextSizeConstraint")
limiteEtapa.MaxTextSize = 28
limiteEtapa.Parent = etapaTexto

local trilho = Instance.new("Frame")
trilho.Name = "Barra"
trilho.AnchorPoint = Vector2.new(0.5, 0.5)
trilho.Position = UDim2.fromScale(0.5, 0.62)
trilho.Size = UDim2.fromScale(0.5, 0.022)
trilho.BackgroundColor3 = Color3.fromRGB(35, 27, 18)
trilho.BorderSizePixel = 0
trilho.Parent = raiz
local limiteTrilho = Instance.new("UISizeConstraint")
limiteTrilho.MinSize = Vector2.new(200, 12)
limiteTrilho.MaxSize = Vector2.new(720, 24)
limiteTrilho.Parent = trilho
local cantoTrilho = Instance.new("UICorner")
cantoTrilho.CornerRadius = UDim.new(0.5, 0)
cantoTrilho.Parent = trilho
local contornoTrilho = Instance.new("UIStroke")
contornoTrilho.Color = COR_OURO
contornoTrilho.Thickness = 1.5
contornoTrilho.Parent = trilho

local preenchimento = Instance.new("Frame")
preenchimento.Name = "Preenchimento"
preenchimento.Size = UDim2.fromScale(0, 1)
preenchimento.BackgroundColor3 = COR_DESTAQUE
preenchimento.BorderSizePixel = 0
preenchimento.Parent = trilho
local cantoPreenchimento = Instance.new("UICorner")
cantoPreenchimento.CornerRadius = UDim.new(0.5, 0)
cantoPreenchimento.Parent = preenchimento

local porcentagem = Instance.new("TextLabel")
porcentagem.Name = "Porcentagem"
porcentagem.AnchorPoint = Vector2.new(0.5, 0)
porcentagem.Position = UDim2.new(0.5, 0, 0.64, 8)
porcentagem.Size = UDim2.fromScale(0.3, 0.04)
porcentagem.BackgroundTransparency = 1
porcentagem.Text = "0%"
porcentagem.TextColor3 = COR_SUAVE
porcentagem.Font = Enum.Font.Garamond
porcentagem.TextScaled = true
porcentagem.Parent = raiz
local limitePorcentagem = Instance.new("UITextSizeConstraint")
limitePorcentagem.MaxTextSize = 22
limitePorcentagem.Parent = porcentagem

local dica = Instance.new("TextLabel")
dica.Name = "Dica"
dica.AnchorPoint = Vector2.new(0.5, 1)
dica.Position = UDim2.fromScale(0.5, 0.94)
dica.Size = UDim2.fromScale(0.8, 0.05)
dica.BackgroundTransparency = 1
dica.Text = DICAS[1]
dica.TextColor3 = COR_SUAVE
dica.Font = Enum.Font.Garamond
dica.TextScaled = true
dica.Parent = raiz
local limiteDica = Instance.new("UITextSizeConstraint")
limiteDica.MaxTextSize = 22
limiteDica.Parent = dica

local playerGui = jogador:WaitForChild("PlayerGui")
gui.Parent = playerGui

-- Progresso -------------------------------------------------------------------
local PESOS = { Mundo = 10, Personagem = 20, Recursos = 30, Animacoes = 25, Iluminacao = 15 }
local fracoes: { [string]: number } = {}
for nome in PESOS do
    fracoes[nome] = 0
end
local alvo = 0
local exibido = 0

local etapaAnterior = ""
local function definirEtapa(nome: string, texto: string, fracao: number?)
    if nome ~= etapaAnterior then
        etapaAnterior = nome
        print(string.format("[TelaCarregamento] %.2fs: %s", os.clock() - inicio, texto))
    end
    etapaTexto.Text = texto
    if fracao then
        fracoes[nome] = math.clamp(fracao, 0, 1)
    end
    local soma = 0
    for chave, peso in PESOS do
        soma += peso * fracoes[chave]
    end
    alvo = math.max(alvo, soma / 100)
end

local encerrado = false
local conexoes: { RBXScriptConnection } = {}
local indiceDica = 1
local tempoDica = 0
table.insert(
    conexoes,
    RunService.RenderStepped:Connect(function(delta)
        exibido += (alvo - exibido) * math.min(1, delta * 8)
        preenchimento.Size = UDim2.fromScale(exibido, 1)
        porcentagem.Text = string.format("%d%%", math.floor(exibido * 100 + 0.5))
        local agora = os.clock()
        for indice, cristal in cristais do
            cristal.BackgroundTransparency = 0.7 + 0.15 * math.sin(agora * 1.5 + indice)
        end
        tempoDica += delta
        if tempoDica >= 3.5 then
            tempoDica = 0
            indiceDica = indiceDica % #DICAS + 1
            dica.Text = DICAS[indiceDica]
        end
    end)
)

-- Controles bloqueados durante a tela (PlayerModule). Reativados ao final.
local controles: any = nil
task.spawn(function()
    local scripts = jogador:WaitForChild("PlayerScripts", 10)
    local modulo = scripts and scripts:WaitForChild("PlayerModule", 10)
    if not modulo or encerrado then
        return
    end
    local sucesso, resultado = pcall(function()
        return (require(modulo :: ModuleScript) :: any):GetControls()
    end)
    if sucesso and resultado then
        controles = resultado
        if encerrado then
            return
        end
        pcall(function()
            controles:Disable()
        end)
    end
end)

-- Utilidades ------------------------------------------------------------------
local function esperar(condicao: () -> boolean, limite: number): boolean
    local fim = os.clock() + limite
    while not condicao() do
        if os.clock() >= fim then
            return false
        end
        task.wait(0.05)
    end
    return true
end

local function coletar(raizes: { Instance }, filtro: (Instance) -> boolean): { Instance }
    local lista: { Instance } = {}
    local vistos: { [Instance]: boolean } = {}
    for _, origem in raizes do
        for _, objeto in origem:GetDescendants() do
            if not vistos[objeto] and filtro(objeto) then
                vistos[objeto] = true
                table.insert(lista, objeto)
            end
        end
    end
    return lista
end

local function preCarregar(objetos: { Instance }, etapa: string, texto: string, base: number, faixa: number)
    local total = #objetos
    if total == 0 then
        return
    end
    local feitos = 0
    for inicioLote = 1, total, TAMANHO_LOTE do
        local lote = {}
        for indice = inicioLote, math.min(inicioLote + TAMANHO_LOTE - 1, total) do
            table.insert(lote, objetos[indice])
        end
        local concluidosLote = 0
        local sucesso, erro = pcall(function()
            ContentProvider:PreloadAsync(lote, function()
                concluidosLote += 1
                definirEtapa(
                    etapa,
                    texto,
                    base + faixa * math.min(1, (feitos + concluidosLote) / total)
                )
            end)
        end)
        if not sucesso then
            warn("[TelaCarregamento] Falha no PreloadAsync:", erro)
        end
        feitos += #lote
        definirEtapa(etapa, texto, base + faixa * (feitos / total))
    end
end

local function carregarModulo(caminho: { string }): any?
    local atual: Instance = ReplicatedStorage
    for _, nome in caminho do
        local filho = atual:WaitForChild(nome, 10)
        if not filho then
            return nil
        end
        atual = filho
    end
    local sucesso, resultado = pcall(require, atual :: ModuleScript)
    if sucesso then
        return resultado
    end
    warn("[TelaCarregamento] Falha ao carregar modulo:", resultado)
    return nil
end

-- Pipeline --------------------------------------------------------------------
local function executar()
    -- a) Jogo carregado.
    definirEtapa("Mundo", "Carregando mundo", 0.1)
    if not game:IsLoaded() then
        game.Loaded:Wait()
    end
    definirEtapa("Mundo", "Carregando mundo", 1)

    -- b) Personagem e streaming ao redor do spawn.
    definirEtapa("Personagem", "Preparando personagem", 0.1)
    local personagem = jogador.Character or jogador.CharacterAdded:Wait()
    local raizPersonagem = personagem:WaitForChild("HumanoidRootPart", 15) :: BasePart?
    definirEtapa("Personagem", "Carregando o mapa ao redor", 0.5)
    if raizPersonagem and workspace.StreamingEnabled then
        local sucesso, erro = pcall(function()
            jogador:RequestStreamAroundAsync(raizPersonagem.Position, 6)
        end)
        if not sucesso then
            warn("[TelaCarregamento] RequestStreamAroundAsync falhou:", erro)
        end
    end
    definirEtapa("Personagem", "Carregando o mapa ao redor", 1)

    -- c) Recursos: UI, sons e todas as animacoes do projeto.
    definirEtapa("Recursos", "Carregando recursos", 0)
    local objetos: { Instance } = {}
    local function ehImagem(objeto: Instance): boolean
        return objeto:IsA("ImageLabel") or objeto:IsA("ImageButton") or objeto:IsA("Decal")
    end
    for _, imagem in coletar({ StarterGui, playerGui }, ehImagem) do
        if imagem ~= gui and not imagem:IsDescendantOf(gui) then
            table.insert(objetos, imagem)
        end
    end
    for _, som in
        coletar({ ReplicatedStorage, SoundService, StarterGui }, function(objeto)
            return objeto:IsA("Sound")
        end)
    do
        table.insert(objetos, som)
    end
    local compartilhado = ReplicatedStorage:WaitForChild("Shared", 10)
    local pastaAnimacoes = compartilhado and compartilhado:FindFirstChild("Animations")
    if pastaAnimacoes then
        for _, animacao in pastaAnimacoes:GetDescendants() do
            if animacao:IsA("Animation") then
                table.insert(objetos, animacao)
            end
        end
    end
    local preparador = carregarModulo({ "Client", "Controllers", "PreparadorAnimacoes" })
    local temporarias: { Instance } = {}
    if preparador then
        local sucesso, catalogo = pcall(preparador.ObterCatalogo)
        if sucesso and typeof(catalogo) == "table" then
            for identificador, nome in catalogo do
                local animacao = Instance.new("Animation")
                animacao.Name = tostring(nome)
                animacao.AnimationId = identificador
                table.insert(temporarias, animacao)
                table.insert(objetos, animacao)
            end
        end
    end
    preCarregar(objetos, "Recursos", "Carregando recursos", 0, 1)
    for _, animacao in temporarias do
        animacao:Destroy()
    end

    -- d) Animacoes do jogador carregadas no Animator (feito pelo PreparadorAnimacoes
    -- via CacheAnimacoes; aqui so aguardamos a conclusao, sem duplicar a logica).
    definirEtapa("Animacoes", "Preparando animações", 0)
    if preparador then
        local comeco = os.clock()
        local pronto = esperar(function()
            definirEtapa(
                "Animacoes",
                "Preparando animações",
                math.min(0.9, (os.clock() - comeco) / TEMPO_ANIMACOES)
            )
            local atual = jogador.Character
            local sucesso, resultado = pcall(preparador.EstaPronto, atual)
            return sucesso and resultado == true
        end, TEMPO_ANIMACOES)
        if not pronto then
            warn("[TelaCarregamento] Animações do jogador não ficaram prontas no prazo")
        end
    end
    definirEtapa("Animacoes", "Preparando animações", 1)

    -- e) Iluminacao: ambiente aplicado + quadros para o pipeline estabilizar.
    definirEtapa("Iluminacao", "Ajustando iluminação", 0.2)
    local ambiente = esperar(function()
        return typeof(workspace:GetAttribute("InicioCicloAmbiente")) == "number"
    end, TEMPO_AMBIENTE)
    if not ambiente then
        warn("[TelaCarregamento] InicioCicloAmbiente ausente; seguindo sem aguardar o ciclo")
    end
    definirEtapa("Iluminacao", "Ajustando iluminação", 0.4)
    -- Perfil da zona (Exterior/Caverna/Sala) aplicado pelo cliente: evita piscar exterior -> caverna.
    local zonaPronta = esperar(function()
        return jogador:GetAttribute("IluminacaoPronta") == true
    end, TEMPO_ZONA)
    if not zonaPronta then
        warn("[TelaCarregamento] IluminacaoPronta ausente; seguindo sem aguardar a zona")
    end
    definirEtapa("Iluminacao", "Ajustando iluminação", 0.5)
    for quadro = 1, QUADROS_ESTABILIZACAO do
        RunService.RenderStepped:Wait()
        definirEtapa("Iluminacao", "Ajustando iluminação", 0.5 + 0.5 * quadro / QUADROS_ESTABILIZACAO)
    end
end

local terminou = false
task.spawn(function()
    local sucesso, erro = pcall(executar)
    if not sucesso then
        warn("[TelaCarregamento] Falha no carregamento:", erro)
    end
    terminou = true
end)

if not esperar(function()
    return terminou
end, TEMPO_TOTAL) then
    warn(string.format("[TelaCarregamento] Tempo limite de %ds; liberando o jogo", TEMPO_TOTAL))
end

-- Libera: barra cheia e esmaece.
encerrado = true
alvo = 1
etapaTexto.Text = "Pronto"
task.wait(0.15)
if controles then
    pcall(function()
        controles:Enable()
    end)
end
local tween = TweenService:Create(
    raiz,
    TweenInfo.new(DURACAO_ESMAECER, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    { GroupTransparency = 1 }
)
tween:Play()
tween.Completed:Wait()
for _, conexao in conexoes do
    conexao:Disconnect()
end
gui:Destroy()
jogador:SetAttribute("CarregamentoConcluido", true)
print(string.format("[TelaCarregamento] Concluido em %.2fs", os.clock() - inicio))

--!strict

local Animacoes = game:GetService("TweenService")
local Ciclo = game:GetService("RunService")
local Entrada = game:GetService("UserInputService")
local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoInventario)
local Camera = require(script.Parent.Parent.Controllers.CameraInventario)
local Tema = require(script.Parent.TemaMedieval)

local Apresentacao = {}

local COR_FAIXA = Tema.Fundo
local COR_FAIXA_SELECIONADA = Tema.Texto
local PROPORCAO_FAIXA = 3.6
-- Perspectiva: altura da borda direita (perto do personagem) relativa a esquerda (longe).
-- Mesmo valor nos 3 cards = mesmo ponto de fuga e mesma inclinacao.
local RAZAO_BORDA_DIREITA = 0.6
local FATIAS = 32
local BORDA = 3
-- Tamanho da fonte do nome = altura do card * alturaEm(0.6) * esta fracao (cabe "MATERIAIS").
local FRACAO_FONTE = 0.34

local function alturaEm(x: number): number
    return 1 + (RAZAO_BORDA_DIREITA - 1) * math.clamp(x, 0, 1)
end
local ATRASO_ENTRADA = 0.16

-- Projeta um conteudo (texto/icone) no mesmo plano do trapezio: fatia em tiras verticais.
-- Cada tira mostra um pedaco do conteudo com escala uniforme alturaEm(x) (altura E largura
-- encolhem juntas), entao as bordas superior/inferior seguem a reta do card e as letras
-- comprimem para a direita. Coordenadas em fracao do botao (card).
local function fatiarPerspectiva(
    pai: Instance,
    xInicio: number,
    larguraFonte: number,
    alturaFonte: number,
    n: number,
    criar: () -> GuiObject
): { GuiObject }
    local objetos: { GuiObject } = {}
    local passo = larguraFonte / n
    local x = xInicio
    for i = 0, n - 1 do
        local s = alturaEm(x + passo * alturaEm(x) * 0.5)
        local w = passo * s
        local recorte = Instance.new("Frame")
        recorte.Name = "Fatia"
        recorte.BackgroundTransparency = 1
        recorte.BorderSizePixel = 0
        recorte.ClipsDescendants = true
        recorte.Active = false
        recorte.Position = UDim2.fromScale(x, 0)
        recorte.Size = UDim2.fromScale(w, 1)
        recorte.Parent = pai

        local objeto = criar()
        objeto.AnchorPoint = Vector2.new(0, 0.5)
        -- Fonte inteira tem largura n (em fracoes da tira); a tira i mostra o pedaco i.
        objeto.Position = UDim2.fromScale(-i, 0.5)
        objeto.Size = UDim2.fromScale(n, alturaFonte * s)
        objeto.Active = false
        objeto.Parent = recorte
        table.insert(objetos, objeto)
        x += w
    end
    return objetos
end

local function configurarMoldura(imagem: ImageLabel | ImageButton, escala: number)
    -- A textura publicada tem 1024 px. Só o miolo estica; cantos e bordas são preservados.
    imagem.Image = Configuracao.ImagemPainel
    imagem.ScaleType = Enum.ScaleType.Slice
    imagem.SliceCenter = Rect.new(192, 192, 832, 832)
    imagem.SliceScale = escala
    imagem.ResampleMode = Enum.ResamplerMode.Pixelated
end

function Apresentacao.Criar(
    tela: ScreenGui,
    jogador: Player,
    quadro: Frame,
    aoSelecionar: (string) -> (),
    aoFechar: () -> ()
): any
    local camera = Camera.Criar(jogador)
    local controlador = { Ativo = false, Pronto = false, Versao = 0, NosCards = false }
    local animacoes: { [Instance]: Tween } = {}
    local conexoes: { RBXScriptConnection } = {}
    local cards: { any } = {}
    local selecionado = 1

    local progressoCards = Instance.new("NumberValue")
    progressoCards.Name = "ProgressoCardsInventario"
    progressoCards.Parent = tela

    local popup = Instance.new("CanvasGroup")
    popup.Name = "PopupInventario"
    popup.AnchorPoint = Vector2.new(0.5, 0.5)
    popup.BackgroundTransparency = 1
    popup.Size = UDim2.fromOffset(720, 520)
    popup.ZIndex = 10
    popup.Visible = false
    popup.Parent = tela

    local escalaPopup = Instance.new("UIScale")
    escalaPopup.Parent = popup

    local imagemPainel = Instance.new("ImageLabel")
    imagemPainel.Name = "MolduraCouroBronze"
    imagemPainel.BackgroundTransparency = 1
    imagemPainel.Size = UDim2.fromScale(1, 1)
    configurarMoldura(imagemPainel, 0.3)
    imagemPainel.Parent = popup

    quadro.Parent = popup
    quadro.BackgroundTransparency = 1
    quadro.Position = UDim2.fromScale(0.5, 0.5)
    quadro.Size = UDim2.fromScale(1, 1)
    quadro.ZIndex = 2
    for _, objeto in quadro:GetChildren() do
        if objeto:IsA("UIStroke") then
            objeto.Enabled = false
        end
    end

    local voltar =
        Tema.Botao(popup, "Voltar", "VOLTAR", UDim2.fromOffset(56, 108), UDim2.fromOffset(100, 28))
    voltar.ZIndex = 3

    local fecharCards = Tema.Botao(
        tela,
        "FecharInventarioImersivo",
        "FECHAR  [I]",
        UDim2.new(0.5, -65, 1, -70),
        UDim2.fromOffset(130, 30)
    )
    fecharCards.Visible = false
    fecharCards.ZIndex = 10

    -- Indice 0 fica perto do personagem (menor); o ultimo fica longe (maior).
    local configuracoesCards = {
        { Nome = "Espadas", Indice = 0 },
        { Nome = "Materiais", Indice = 1 },
        { Nome = "Cargas", Indice = 2 },
    }

    local function animar(objeto: Instance, propriedades: any)
        if animacoes[objeto] then
            animacoes[objeto]:Cancel()
        end
        local animacao =
            Animacoes:Create(objeto, TweenInfo.new(Configuracao.DuracaoPopup), propriedades)
        animacoes[objeto] = animacao
        animacao:Play()
    end

    local function ajustar()
        local tamanho = tela.AbsoluteSize
        local retrato = tamanho.X < tamanho.Y
        local larguraDisponivel = tamanho.X * (if retrato then 0.94 else 0.54) - 24
        local alturaDisponivel = if retrato then tamanho.Y * 0.4 - 40 else tamanho.Y - 80
        local fator = math.max(0.1, math.min(larguraDisponivel / 720, alturaDisponivel / 520, 1))
        popup.Position = UDim2.new(0, 12 + 360 * fator, if retrato then 0.24 else 0.53, 0)
        escalaPopup.Scale = fator
    end

    local function origemMochila(): Vector3?
        local personagem = jogador.Character
        local mochila = personagem and personagem:FindFirstChild("MochilaInventarioAtiva")
        local raiz = mochila and mochila:FindFirstChild("RaizMochila")
        if raiz and raiz:IsA("BasePart") then
            return raiz.Position + Vector3.new(0, 0.5, 0)
        end
        return nil
    end

    -- O loop de frame so fica conectado com o inventario aberto (Abrir -> Fechar imediato/Destruir).
    local atualizarCards: (passo: number) -> ()
    local conexaoCards: RBXScriptConnection? = nil

    local function desconectarCards()
        if conexaoCards then
            conexaoCards:Disconnect()
            conexaoCards = nil
        end
    end

    local function exibirCards(exibir: boolean)
        controlador.NosCards = exibir
        for _, card in cards do
            card.Grupo.Visible = exibir
        end
        fecharCards.Visible = exibir
    end

    function controlador.MostrarCards()
        if not controlador.Ativo then
            return
        end
        controlador.Pronto = true
        quadro.Visible = false
        popup.Visible = false
        camera.DefinirCategoria(false)
        progressoCards.Value = 0
        exibirCards(true)
        animar(progressoCards, { Value = 1 })
    end

    function controlador.MostrarCategoria()
        if not controlador.Pronto then
            return
        end
        exibirCards(false)
        popup.Visible = true
        quadro.Visible = true
        popup.GroupTransparency = 1
        camera.DefinirCategoria(true)
        ajustar()
        local escalaFinal = escalaPopup.Scale
        escalaPopup.Scale = escalaFinal * 0.85
        animar(escalaPopup, { Scale = escalaFinal })
        animar(popup, { GroupTransparency = 0 })
    end

    function controlador.Abrir()
        controlador.Versao += 1
        local versao = controlador.Versao
        controlador.Ativo = true
        controlador.Pronto = false
        quadro.Visible = false
        ajustar()
        camera.Iniciar()
        if not conexaoCards then
            conexaoCards = Ciclo.RenderStepped:Connect(function(passo)
                atualizarCards(passo)
            end)
        end
        task.delay(Configuracao.DuracaoAbertura, function()
            if controlador.Ativo and controlador.Versao == versao then
                controlador.MostrarCards()
            end
        end)
    end

    function controlador.Fechar(imediato: boolean)
        controlador.Versao += 1
        local versao = controlador.Versao
        controlador.Pronto = false
        if imediato then
            controlador.Ativo = false
            quadro.Visible = false
            popup.Visible = false
            exibirCards(false)
            desconectarCards()
            camera.Encerrar()
            return
        end
        fecharCards.Visible = false
        local propriedadesPopup: any = { GroupTransparency = 1 }
        local origem = origemMochila()
        local cameraAtual = workspace.CurrentCamera
        if origem and cameraAtual then
            local ponto = cameraAtual:WorldToScreenPoint(origem)
            propriedadesPopup.Position = UDim2.fromOffset(
                math.clamp(ponto.X - tela.AbsolutePosition.X, 0, tela.AbsoluteSize.X),
                math.clamp(ponto.Y - tela.AbsolutePosition.Y, 0, tela.AbsoluteSize.Y)
            )
        end
        animar(escalaPopup, { Scale = 0.05 })
        animar(popup, propriedadesPopup)
        animar(progressoCards, { Value = 0 })
        task.delay(Configuracao.DuracaoPopup, function()
            if controlador.Versao == versao and controlador.Ativo then
                camera.PrepararRetorno()
            end
        end)
        task.delay(Configuracao.DuracaoFechamento, function()
            if controlador.Versao == versao then
                controlador.Fechar(true)
            end
        end)
    end

    function controlador.Destruir()
        controlador.Fechar(true)
        desconectarCards()
        for _, animacao in animacoes do
            animacao:Cancel()
        end
        for _, conexao in conexoes do
            conexao:Disconnect()
        end
        for _, card in cards do
            card.Grupo:Destroy()
        end
        progressoCards:Destroy()
        fecharCards:Destroy()
        popup:Destroy()
    end

    for posicao, definicao in configuracoesCards do
        local grupo = Instance.new("CanvasGroup")
        grupo.Name = "CardInventario" .. definicao.Nome
        grupo.AnchorPoint = Vector2.new(1, 0.5)
        grupo.BackgroundTransparency = 1
        grupo.ZIndex = 10
        grupo.Visible = false
        grupo.Parent = tela

        -- Faixa angular: fundo escuro/claro, tira vermelha e losango, estilo cartaz.
        local botao = Instance.new("TextButton")
        botao.Name = definicao.Nome
        botao.Size = UDim2.fromScale(1, 1)
        botao.Text = ""
        botao.AutoButtonColor = false
        botao.BackgroundTransparency = 1
        botao.BorderSizePixel = 0
        botao.Parent = grupo

        -- Trapezio feito de fatias verticais: contorno vermelho por baixo, miolo por cima.
        -- A altura de cada fatia cai linearmente da esquerda (alta) para a direita (baixa).
        local fatiasMiolo: { Frame } = {}
        for i = 0, FATIAS - 1 do
            local x0 = i / FATIAS
            local h = alturaEm((i + 0.5) / FATIAS)
            local contorno = Instance.new("Frame")
            contorno.Name = "Contorno"
            contorno.AnchorPoint = Vector2.new(0, 0.5)
            contorno.Position = UDim2.new(x0, 0, 0.5, 0)
            contorno.Size = UDim2.new(1 / FATIAS, 1, h, 0)
            contorno.BackgroundColor3 = Tema.Vermelho
            contorno.BorderSizePixel = 0
            contorno.Active = false
            contorno.Parent = botao

            local miolo = Instance.new("Frame")
            miolo.Name = "Miolo"
            miolo.AnchorPoint = Vector2.new(0, 0.5)
            local recuoEsq = if i == 0 then BORDA else 0
            local recuoDir = if i == FATIAS - 1 then BORDA else 0
            miolo.Position = UDim2.new(x0, recuoEsq, 0.5, 0)
            miolo.Size = UDim2.new(1 / FATIAS, 1 - recuoEsq - recuoDir, h, -BORDA * 2)
            miolo.BackgroundColor3 = if x0 < 0.07 then Tema.Vermelho else COR_FAIXA
            miolo.BorderSizePixel = 0
            miolo.Active = false
            miolo.Parent = botao
            if x0 >= 0.07 then
                table.insert(fatiasMiolo, miolo)
            end
        end

        local losango = Instance.new("Frame")
        losango.Name = "Losango"
        losango.AnchorPoint = Vector2.new(0.5, 0.5)
        losango.Position = UDim2.fromScale(0.07, 0.5)
        losango.Size = UDim2.fromScale(0.09, 0.09)
        losango.SizeConstraint = Enum.SizeConstraint.RelativeXX
        losango.Rotation = 45
        losango.BackgroundColor3 = Tema.Vermelho
        losango.BorderSizePixel = 0
        losango.Parent = botao

        -- Icone: fonte quadrada em pixels (altura 0.7 do card), projetada em tiras.
        local alturaIcone = 0.7
        fatiarPerspectiva(botao, 0.14, alturaIcone / PROPORCAO_FAIXA, alturaIcone, 12, function()
            local tira = Instance.new("ImageLabel")
            tira.Name = "IconeCategoria"
            tira.BackgroundTransparency = 1
            tira.Image = Configuracao.ImagemIcones
            tira.ImageRectOffset = Vector2.new(definicao.Indice * Configuracao.TamanhoIcone, 0)
            tira.ImageRectSize = Vector2.one * Configuracao.TamanhoIcone
            tira.ScaleType = Enum.ScaleType.Stretch
            return tira
        end)

        -- Nome: um unico TextLabel (sem fatiar), centrado verticalmente. O tamanho da fonte e
        -- definido no loop a partir da altura local do trapezio (ver FRACAO_FONTE).
        local rotulo = Instance.new("TextLabel")
        rotulo.Name = "Nome"
        rotulo.BackgroundTransparency = 1
        rotulo.Text = definicao.Nome:upper()
        rotulo.Font = Enum.Font.GothamBlack
        rotulo.TextScaled = false
        rotulo.TextSize = 14
        rotulo.TextWrapped = false
        rotulo.TextColor3 = COR_FAIXA_SELECIONADA
        rotulo.TextXAlignment = Enum.TextXAlignment.Left
        rotulo.TextYAlignment = Enum.TextYAlignment.Center
        rotulo.AnchorPoint = Vector2.new(0, 0.5)
        rotulo.Position = UDim2.fromScale(0.35, 0.5)
        rotulo.Size = UDim2.fromScale(0.55, 0.5)
        rotulo.Active = false
        rotulo.Parent = botao
        local nome = { rotulo }

        local card = {
            Grupo = grupo,
            Botao = botao,
            Fatias = fatiasMiolo,
            Nome = nome,
            Definicao = definicao,
            Posicao = posicao,
            Selecao = 0, -- 0..1, suavizado
        }
        table.insert(cards, card)
        table.insert(
            conexoes,
            botao.Activated:Connect(function()
                if controlador.Pronto then
                    selecionado = posicao
                    aoSelecionar(definicao.Nome)
                end
            end)
        )
        table.insert(
            conexoes,
            botao.MouseEnter:Connect(function()
                selecionado = posicao
            end)
        )
    end

    table.insert(
        conexoes,
        Entrada.InputBegan:Connect(function(entrada, processada)
            if processada or not controlador.NosCards or not controlador.Pronto then
                return
            end
            local tecla = entrada.KeyCode
            if
                tecla == Enum.KeyCode.Up
                or tecla == Enum.KeyCode.W
                or tecla == Enum.KeyCode.DPadUp
            then
                selecionado = math.max(1, selecionado - 1)
            elseif
                tecla == Enum.KeyCode.Down
                or tecla == Enum.KeyCode.S
                or tecla == Enum.KeyCode.DPadDown
            then
                selecionado = math.min(#cards, selecionado + 1)
            elseif tecla == Enum.KeyCode.Return or tecla == Enum.KeyCode.ButtonA then
                aoSelecionar(configuracoesCards[selecionado].Nome)
            end
        end)
    )

    atualizarCards = function(passo: number)
            if not controlador.NosCards then
                return
            end
            local personagem = jogador.Character
            local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
            local cameraAtual = workspace.CurrentCamera
            if not raiz or not cameraAtual then
                return
            end
            local progresso = progressoCards.Value
            local origem = origemMochila() or raiz.Position
            local pontoOrigem = cameraAtual:WorldToScreenPoint(origem)
            local pontoPersonagem = cameraAtual:WorldToScreenPoint(raiz.Position)
            local pixelsPorStud = cameraAtual.ViewportSize.Y
                / (
                    2
                    * math.tan(math.rad(cameraAtual.FieldOfView / 2))
                    * math.max(0.1, pontoPersonagem.Z)
                )
            local tamanhoTela = tela.AbsoluteSize
            local bordaPersonagem =
                math.min(tamanhoTela.X - 12, pontoPersonagem.X - tela.AbsolutePosition.X - pixelsPorStud * 0.85)
            local direita = math.max(120, bordaPersonagem)
            local largura0 = math.max(
                60,
                math.min(tamanhoTela.X * 0.3, 380, (direita - 12 - 20) / 1.6)
            )
            local abertura = math.min(largura0, tamanhoTela.Y * 0.5)
            local centroY = pontoPersonagem.Y - tela.AbsolutePosition.Y
            local origemTela = Vector2.new(pontoOrigem.X, pontoOrigem.Y) - tela.AbsolutePosition
            local total = #cards
            local suavizar = 1 - math.exp(-14 * passo)

            -- Espacamento vertical identico: todos os cards tem a mesma altura e o mesmo
            -- passo entre centros; o bloco inteiro e deslocado (nunca cada card) para caber.
            local alturaCard = largura0 / PROPORCAO_FAIXA
            local minimoY = 12 + alturaCard / 2
            local maximoY = tamanhoTela.Y - 60 - alturaCard / 2
            local passoY = if total > 1 then abertura * 1.1 / (total - 1) else 0
            if total > 1 then
                passoY = math.max(0, math.min(passoY, (maximoY - minimoY) / (total - 1)))
            end
            local meioBloco = (total - 1) * passoY / 2
            local centroBloco = math.clamp(centroY, minimoY + meioBloco, math.max(minimoY + meioBloco, maximoY - meioBloco))

            for _, card in cards do
                local t = if total > 1 then (card.Posicao - 1) / (total - 1) else 0
                local alvoSelecao = if card.Posicao == selecionado then 1 else 0
                card.Selecao += (alvoSelecao - card.Selecao) * suavizar
                local sel: number = card.Selecao

                -- Entrada escalonada: cada faixa usa uma janela do mesmo progresso.
                local janela = math.clamp((progresso - t * ATRASO_ENTRADA * 2) / (1 - ATRASO_ENTRADA * 2), 0, 1)
                local suave = 1 - (1 - janela) ^ 3

                -- Todos os cards com o mesmo tamanho; so a forma (trapezio) da a profundidade.
                local largura = largura0
                local altura = largura / PROPORCAO_FAIXA
                local deslocar = sel * 16
                local destinoTela = Vector2.new(
                    math.clamp(direita - deslocar, 12 + largura, tamanhoTela.X - 12),
                    centroBloco + (card.Posicao - 1) * passoY - meioBloco
                )
                local posicao = origemTela:Lerp(destinoTela, suave)

                card.Grupo.Visible = pontoPersonagem.Z > 0.1 and progresso > 0
                card.Grupo.Position = UDim2.fromOffset(posicao.X, posicao.Y)
                card.Grupo.Size = UDim2.fromOffset(largura * suave, altura * suave)
                card.Grupo.Rotation = 0
                card.Grupo.GroupTransparency = 1 - suave
                card.Grupo.ZIndex = 10 + (if card.Posicao == selecionado then 1 else 0)

                -- Cor invertida na selecao.
                local corFaixa = COR_FAIXA:Lerp(COR_FAIXA_SELECIONADA, sel)
                for _, fatia in card.Fatias do
                    fatia.BackgroundColor3 = corFaixa
                end
                local corNome = COR_FAIXA_SELECIONADA:Lerp(COR_FAIXA, sel)
                -- Fonte estavel: proporcional a altura do card na altura media do texto (x ~0.6).
                local tamanhoFonte = math.max(8, math.floor(altura * alturaEm(0.6) * FRACAO_FONTE))
                for _, rotulo in card.Nome do
                    (rotulo :: TextLabel).TextColor3 = corNome;
                    (rotulo :: TextLabel).TextSize = tamanhoFonte
                end
            end
    end
    table.insert(
        conexoes,
        voltar.Activated:Connect(function()
            if controlador.Pronto then
                aoSelecionar("Cards")
                controlador.MostrarCards()
            end
        end)
    )
    table.insert(conexoes, fecharCards.Activated:Connect(aoFechar))
    table.insert(conexoes, tela:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar))
    ajustar()
    return controlador
end

return Apresentacao

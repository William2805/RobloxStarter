--!strict

local Animacoes = game:GetService("TweenService")
local Ciclo = game:GetService("RunService")
local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoInventario)
local Camera = require(script.Parent.Parent.Controllers.CameraInventario)
local Tema = require(script.Parent.TemaMedieval)

local Apresentacao = {}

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

    local configuracoesCards = {
        { Nome = "Espadas", Distancia = 2.4, Altura = 1.05, Proporcao = 0.9, Indice = 0 },
        { Nome = "Materiais", Distancia = 2.55, Altura = -0.25, Proporcao = 1, Indice = 1 },
        { Nome = "Cargas", Distancia = 2.7, Altura = -1.7, Proporcao = 1.1, Indice = 2 },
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

    for _, definicao in configuracoesCards do
        -- A projeção mantém o card perpendicular à câmera sem depender de adornos 3D.
        local grupo = Instance.new("CanvasGroup")
        grupo.Name = "CardInventario" .. definicao.Nome
        grupo.AnchorPoint = Vector2.new(0.5, 0.5)
        grupo.BackgroundTransparency = 1
        grupo.Rotation = -6
        grupo.ZIndex = 10
        grupo.Visible = false
        grupo.Parent = tela

        local botao = Instance.new("ImageButton")
        botao.Name = definicao.Nome
        botao.Size = UDim2.fromScale(1, 1)
        botao.BackgroundTransparency = 1
        configurarMoldura(botao, 0.16)
        botao.Parent = grupo

        local icone = Instance.new("ImageLabel")
        icone.Name = "IconeCategoria"
        icone.AnchorPoint = Vector2.new(0.5, 0.5)
        icone.Position = UDim2.fromScale(0.18, 0.5)
        icone.Size = UDim2.fromScale(0.22, 0.68)
        icone.BackgroundTransparency = 1
        icone.Image = Configuracao.ImagemIcones
        icone.ImageRectOffset = Vector2.new(definicao.Indice * Configuracao.TamanhoIcone, 0)
        icone.ImageRectSize = Vector2.one * Configuracao.TamanhoIcone
        icone.ScaleType = Enum.ScaleType.Fit
        icone.Parent = botao

        local nome = Tema.Rotulo(
            botao,
            "Nome",
            definicao.Nome:upper(),
            UDim2.fromScale(0.34, 0.26),
            UDim2.fromScale(0.57, 0.48),
            18
        )
        nome.Font = Enum.Font.GothamBold
        nome.TextScaled = true
        local limite = Instance.new("UITextSizeConstraint")
        limite.MaxTextSize = 19
        limite.MinTextSize = 8
        limite.Parent = nome

        local card = {
            Grupo = grupo,
            Definicao = definicao,
            Destaque = 1,
        }
        table.insert(cards, card)
        table.insert(
            conexoes,
            botao.Activated:Connect(function()
                if controlador.Pronto then
                    aoSelecionar(definicao.Nome)
                end
            end)
        )
        table.insert(
            conexoes,
            botao.MouseEnter:Connect(function()
                card.Destaque = 1.07
            end)
        )
        table.insert(
            conexoes,
            botao.MouseLeave:Connect(function()
                card.Destaque = 1
            end)
        )
    end

    table.insert(
        conexoes,
        Ciclo.RenderStepped:Connect(function()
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
            local larguraTela = cameraAtual.ViewportSize.X / math.max(1, cameraAtual.ViewportSize.Y)
            local compressao = math.clamp(larguraTela / 1.65, 0.6, 1)
            for _, card in cards do
                local definicao = card.Definicao
                local destino = raiz.Position
                    - cameraAtual.CFrame.RightVector * definicao.Distancia * compressao
                    + cameraAtual.CFrame.UpVector * definicao.Altura
                    - cameraAtual.CFrame.LookVector * 0.25
                local ponto = cameraAtual:WorldToScreenPoint(destino)
                card.Grupo.Visible = ponto.Z > 0.1 and progresso > 0
                local pixelsPorStud = cameraAtual.ViewportSize.Y
                    / (2 * math.tan(math.rad(cameraAtual.FieldOfView / 2)) * math.max(0.1, ponto.Z))
                local tamanho = definicao.Proporcao * card.Destaque * math.sqrt(compressao)
                local limiteDireito = math.max(
                    60,
                    math.min(
                        tela.AbsoluteSize.X - 12,
                        pontoPersonagem.X - tela.AbsolutePosition.X - pixelsPorStud * 0.85 - 12
                    )
                )
                local largura = math.min(
                    tamanho * 3.2 * pixelsPorStud,
                    tela.AbsoluteSize.X * 0.46,
                    limiteDireito - 28
                )
                local altura = largura / 3.2
                local margemX = (largura * math.cos(math.rad(6)) + altura * math.sin(math.rad(6)))
                    / 2
                local margemY = (altura * math.cos(math.rad(6)) + largura * math.sin(math.rad(6)))
                    / 2
                local destinoTela = Vector2.new(
                    math.clamp(
                        ponto.X - tela.AbsolutePosition.X,
                        12 + margemX,
                        limiteDireito - margemX
                    ),
                    math.clamp(
                        ponto.Y - tela.AbsolutePosition.Y,
                        12 + margemY,
                        math.max(12 + margemY, tela.AbsoluteSize.Y - 60 - margemY)
                    )
                )
                local origemTela = Vector2.new(pontoOrigem.X, pontoOrigem.Y) - tela.AbsolutePosition
                local posicao = origemTela:Lerp(destinoTela, progresso)
                card.Grupo.Position = UDim2.fromOffset(posicao.X, posicao.Y)
                card.Grupo.Size = UDim2.fromOffset(largura * progresso, altura * progresso)
                card.Grupo.GroupTransparency = 1 - progresso
            end
        end)
    )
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

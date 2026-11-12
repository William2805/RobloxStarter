--!strict

local Colecao = game:GetService("CollectionService")
local Animacoes = game:GetService("TweenService")
local Armazenamento = game:GetService("ReplicatedStorage")
local Tema = require(script.Parent.TemaMedieval)
local Definicoes = require(Armazenamento.Shared.Definitions.EnemyDefinitions)
local Configuracao = require(script.Parent.ConfiguracaoBarraChefe)

local Controlador = {}

function Controlador.Criar(tela: ScreenGui, jogador: Player)
    local conexoes: { RBXScriptConnection } = {}
    local observacoes: { RBXScriptConnection } = {}
    local chefe: Model?
    local salaObservada: any = nil
    local animacaoEntrada: Tween?
    local animacaoVida: Tween?
    local encerrado = false

    local telaChefe = Instance.new("ScreenGui")
    telaChefe.Name = "TelaVidaChefe"
    telaChefe.ResetOnSpawn = tela.ResetOnSpawn
    telaChefe.DisplayOrder = tela.DisplayOrder
    telaChefe.ZIndexBehavior = tela.ZIndexBehavior
    telaChefe.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
    telaChefe.Parent = tela.Parent

    local painel = Instance.new("Frame")
    painel.Name = "VidaChefe"
    painel.AnchorPoint = Vector2.new(0.5, 0)
    painel.Position = UDim2.new(0.5, 0, 0, 4)
    painel.Size = UDim2.new(0.85, 0, 0, 132)
    painel.BackgroundTransparency = 1
    painel.Visible = false
    painel.Parent = telaChefe

    local limites = Instance.new("UISizeConstraint")
    limites.MaxSize = Vector2.new(820, 132)
    limites.Parent = painel

    local nome = Tema.Rotulo(painel, "Nome", "", UDim2.new(), UDim2.new(1, 0, 0, 28), 26)
    nome.TextStrokeTransparency = 0.3
    nome.TextColor3 = Color3.fromRGB(241, 218, 255)
    nome.Font = Enum.Font.GothamBold
    nome.TextScaled = true

    local limiteTexto = Instance.new("UITextSizeConstraint")
    limiteTexto.MinTextSize = 12
    limiteTexto.MaxTextSize = 24
    limiteTexto.Parent = nome

    local trilho = Instance.new("Frame")
    trilho.Name = "Trilho"
    trilho.Position = UDim2.fromOffset(31, 59)
    trilho.Size = UDim2.new(1, -62, 0, 18)
    trilho.BackgroundColor3 = Configuracao.CorFundo
    trilho.BorderSizePixel = 0
    trilho.ClipsDescendants = true
    trilho.Parent = painel

    local preenchimento = Instance.new("Frame")
    preenchimento.Name = "Vida"
    preenchimento.Size = UDim2.fromScale(0, 1)
    preenchimento.BackgroundColor3 = Color3.new(1, 1, 1)
    preenchimento.BorderSizePixel = 0
    preenchimento.Parent = trilho

    local gradiente = Instance.new("UIGradient")
    gradiente.Color = ColorSequence.new(Configuracao.CorRoxa, Configuracao.CorLaranja)
    gradiente.Parent = preenchimento

    local valor =
        Tema.Rotulo(painel, "Valor", "", UDim2.new(0, 31, 0, 59), UDim2.new(1, -62, 0, 18), 14)
    valor.TextStrokeTransparency = 0.25
    valor.TextColor3 = Color3.fromRGB(255, 244, 229)
    valor.Font = Enum.Font.GothamBold
    valor.ZIndex = 3

    local progressoEntrada = Instance.new("NumberValue")
    progressoEntrada.Name = "ProgressoEntrada"
    progressoEntrada.Parent = painel

    local proporcaoVida = Instance.new("NumberValue")
    proporcaoVida.Name = "ProporcaoVida"
    proporcaoVida.Parent = painel

    -- Três recortes do mesmo PNG: só o centro estica na horizontal.
    local function criarRegiaoMoldura(indice: number)
        local altura = Configuracao.AlturaMoldura
        local moldura = Instance.new("ImageLabel")
        moldura.Name = "MolduraCristais" .. tostring(indice)
        moldura.BackgroundTransparency = 1
        moldura.Image = Configuracao.ImagemMoldura
        moldura.ImageRectOffset = Vector2.new(indice * Configuracao.TamanhoRecorte, 0)
        moldura.ImageRectSize = Vector2.new(
            Configuracao.TamanhoRecorte,
            Configuracao.TamanhoRecorte
        )
        moldura.ScaleType = Enum.ScaleType.Stretch
        moldura.ResampleMode = Enum.ResamplerMode.Pixelated
        moldura.ZIndex = 2

        if indice == 1 then
            moldura.Position = UDim2.fromOffset(altura, 12)
            moldura.Size = UDim2.new(1, -altura * 2, 0, altura)
        else
            moldura.Position = if indice == 0
                then UDim2.fromOffset(0, 12)
                else UDim2.new(1, -altura, 0, 12)
            moldura.Size = UDim2.fromOffset(altura, altura)
        end

        moldura.Parent = painel
    end

    local function desenharPreenchimento()
        preenchimento.Size = UDim2.fromScale(progressoEntrada.Value * proporcaoVida.Value, 1)
    end

    local function cancelarAnimacoes()
        if animacaoEntrada then
            animacaoEntrada:Cancel()
            animacaoEntrada = nil
        end

        if animacaoVida then
            animacaoVida:Cancel()
            animacaoVida = nil
        end
    end

    local function encerrarEncontro()
        cancelarAnimacoes()

        for _, conexao in observacoes do
            conexao:Disconnect()
        end

        table.clear(observacoes)
        chefe = nil
        salaObservada = nil
        painel.Visible = false
        progressoEntrada.Value = 0
        proporcaoVida.Value = 0
    end

    local function observar()
        if encerrado then
            return
        end

        local sala = jogador:GetAttribute("SalaChefeAtual")
        local encontrado: Model? = nil
        if sala and jogador.Character then
            local humanoideJogador = jogador.Character:FindFirstChildOfClass("Humanoid")
            if humanoideJogador and humanoideJogador.Health > 0 then
                for _, modelo in Colecao:GetTagged("Enemy") do
                    if modelo:IsA("Model") and modelo:GetAttribute("EncounterId") == sala then
                        local humanoide = modelo:FindFirstChildOfClass("Humanoid")
                        if humanoide and humanoide.Health > 0 then
                            encontrado = modelo
                            break
                        end
                    end
                end
            end
        end
        if encontrado == chefe and sala == salaObservada then
            return
        end

        encerrarEncontro()

        if not encontrado then
            return
        end

        chefe = encontrado
        salaObservada = sala
        painel.Visible = true

        local humanoide = encontrado:FindFirstChildOfClass("Humanoid") :: Humanoid
        local definicao =
            Definicoes.ObterPorId(tostring(encontrado:GetAttribute("EnemyDefinitionId")))
        nome.Text = if definicao then definicao.DisplayName else encontrado.Name

        local function atualizar()
            if humanoide.Health <= 0 then
                encerrarEncontro()
                return
            end

            valor.Text = string.format(
                "%d / %d",
                math.ceil(humanoide.Health),
                math.ceil(humanoide.MaxHealth)
            )
            local proporcao =
                math.clamp(humanoide.Health / math.max(1, humanoide.MaxHealth), 0, 1)

            if animacaoVida then
                animacaoVida:Cancel()
                animacaoVida = nil
            end

            -- A vida pode mudar durante a entrada sem reiniciar o carregamento.
            if progressoEntrada.Value < 1 then
                proporcaoVida.Value = proporcao
                return
            end

            animacaoVida = Animacoes:Create(
                proporcaoVida,
                TweenInfo.new(Configuracao.DuracaoVida),
                { Value = proporcao }
            )
            animacaoVida:Play()
        end

        table.insert(observacoes, humanoide.HealthChanged:Connect(atualizar))
        table.insert(
            observacoes,
            humanoide:GetPropertyChangedSignal("MaxHealth"):Connect(atualizar)
        )
        local humanoideJogador = jogador.Character
            and jogador.Character:FindFirstChildOfClass("Humanoid")
        if humanoideJogador then
            table.insert(observacoes, humanoideJogador.Died:Connect(encerrarEncontro))
        end

        atualizar()

        animacaoEntrada = Animacoes:Create(
            progressoEntrada,
            TweenInfo.new(Configuracao.DuracaoEntrada, Enum.EasingStyle.Linear),
            { Value = 1 }
        )
        animacaoEntrada:Play()
    end

    for indice = 0, 2 do
        criarRegiaoMoldura(indice)
    end

    table.insert(conexoes, progressoEntrada.Changed:Connect(desenharPreenchimento))
    table.insert(conexoes, proporcaoVida.Changed:Connect(desenharPreenchimento))
    table.insert(conexoes, jogador:GetAttributeChangedSignal("SalaChefeAtual"):Connect(observar))
    table.insert(
        conexoes,
        Colecao:GetInstanceAddedSignal("Enemy"):Connect(function()
            task.defer(observar)
        end)
    )
    table.insert(conexoes, Colecao:GetInstanceRemovedSignal("Enemy"):Connect(observar))
    table.insert(
        conexoes,
        jogador.CharacterAdded:Connect(function(personagem)
            personagem:WaitForChild("Humanoid", 10)
            if jogador.Character == personagem then
                observar()
            end
        end)
    )
    table.insert(conexoes, jogador.CharacterRemoving:Connect(encerrarEncontro))

    observar()

    return function()
        encerrado = true
        encerrarEncontro()

        for _, conexao in conexoes do
            conexao:Disconnect()
        end

        table.clear(conexoes)
        telaChefe:Destroy()
    end
end

return Controlador

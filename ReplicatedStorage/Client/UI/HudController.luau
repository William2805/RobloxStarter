--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")
local Animacoes = game:GetService("TweenService")
local Tema = require(script.Parent.TemaMedieval)
local Numeros = require(Armazenamento.Shared.Utils.NumberFormat)

local Controlador = {}
local tela: ScreenGui?
local aviso: TextLabel?
local versaoAviso = 0
local conexoes: { RBXScriptConnection } = {}
local conexoesVida: { RBXScriptConnection } = {}
local limpezas: { () -> () } = {}
local animacaoVida: Tween?

function Controlador.ExibirNotificacao(dados: any)
    local rotulo = aviso
    if not rotulo or typeof(dados) ~= "table" or typeof(dados.Text) ~= "string" then
        return
    end
    versaoAviso += 1
    local versao = versaoAviso
    rotulo.Text = dados.Text
    rotulo.TextColor3 = if dados.Kind == "Error" then Color3.fromRGB(245, 117, 98) else Tema.Texto
    rotulo.TextTransparency = 0
    task.delay(3, function()
        if versao == versaoAviso and rotulo.Parent then
            Animacoes:Create(rotulo, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
        end
    end)
end

function Controlador.Iniciar(jogador: Player)
    if tela then
        return
    end
    local interface = Instance.new("ScreenGui")
    interface.Name = "RUM_HUD"
    interface.ResetOnSpawn = false
    interface.DisplayOrder = 90
    interface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    interface.Parent = jogador:WaitForChild("PlayerGui")
    tela = interface

    local dinheiro = Tema.Rotulo(
        interface,
        "Dinheiro",
        "",
        UDim2.new(0, 20, 1, -50),
        UDim2.fromOffset(160, 32),
        28
    )
    dinheiro.TextColor3 = Color3.fromRGB(100, 230, 97)
    dinheiro.TextXAlignment = Enum.TextXAlignment.Left
    dinheiro.TextStrokeTransparency = 0.15

    local vida = Instance.new("Frame")
    vida.Name = "VidaPersonagem"
    vida.AnchorPoint = Vector2.new(0.5, 0)
    vida.Size = UDim2.fromOffset(54, 124)
    vida.BackgroundTransparency = 1
    vida.Visible = false
    vida.Parent = interface
    local trilho = Tema.Painel(vida, "Moldura", UDim2.fromOffset(20, 0), UDim2.fromOffset(14, 98))
    local preenchimento = Instance.new("Frame")
    preenchimento.Name = "Preenchimento"
    preenchimento.AnchorPoint = Vector2.new(0, 1)
    preenchimento.Position = UDim2.new(0, 3, 1, -3)
    preenchimento.Size = UDim2.new(1, -6, 1, -6)
    preenchimento.BackgroundColor3 = Tema.Vermelho
    preenchimento.BorderSizePixel = 0
    preenchimento.Parent = trilho
    Tema.Arredondar(preenchimento, 2)
    local brilho = Instance.new("UIGradient")
    brilho.Color = ColorSequence.new(Color3.fromRGB(236, 95, 73), Color3.fromRGB(119, 27, 34))
    brilho.Rotation = 90
    brilho.Parent = preenchimento
    local nomeVida =
        Tema.Rotulo(vida, "Nome", "VIDA", UDim2.fromOffset(0, 99), UDim2.fromOffset(54, 14), 13)
    nomeVida.TextStrokeTransparency = 0.1
    local valor =
        Tema.Rotulo(vida, "Valor", "", UDim2.fromOffset(-8, 112), UDim2.fromOffset(70, 14), 13)
    valor.TextStrokeTransparency = 0.1

    local notificacao = Tema.Rotulo(
        interface,
        "Notificacao",
        "",
        UDim2.new(0.5, 0, 0, 104),
        UDim2.new(0.8, 0, 0, 44),
        22
    )
    notificacao.AnchorPoint = Vector2.new(0.5, 0)
    notificacao.TextTransparency = 1
    notificacao.TextStrokeTransparency = 0.4
    aviso = notificacao

    local function atualizarDinheiro()
        dinheiro.Text = "$" .. Numeros.compactar(tonumber(jogador:GetAttribute("Cash")) or 0)
    end

    local function vincular(personagem: Model)
        for _, conexao in conexoesVida do
            conexao:Disconnect()
        end
        table.clear(conexoesVida)
        local humanoide = personagem:WaitForChild("Humanoid", 10)
        if not humanoide or not humanoide:IsA("Humanoid") or jogador.Character ~= personagem then
            return
        end
        humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
        local function atualizar()
            valor.Text =
                string.format("%d/%d", math.ceil(humanoide.Health), math.ceil(humanoide.MaxHealth))
            if animacaoVida then
                animacaoVida:Cancel()
            end
            local proporcao = math.clamp(humanoide.Health / math.max(1, humanoide.MaxHealth), 0, 1)
            animacaoVida = Animacoes:Create(preenchimento, TweenInfo.new(0.15), {
                Size = UDim2.new(1, -6, proporcao, -6 * proporcao),
            })
            animacaoVida:Play()
        end
        table.insert(conexoesVida, humanoide.HealthChanged:Connect(atualizar))
        table.insert(
            conexoesVida,
            humanoide:GetPropertyChangedSignal("MaxHealth"):Connect(atualizar)
        )
        atualizar()
    end

    -- Cache do ultimo valor escrito: evita reescrever Size/Position a cada frame sem mudanca.
    local ultimaAltura: number? = nil
    local ultimaPosicaoX: number? = nil
    local ultimaPosicaoY: number? = nil

    table.insert(conexoes, jogador:GetAttributeChangedSignal("Cash"):Connect(atualizarDinheiro))
    table.insert(conexoes, jogador.CharacterAdded:Connect(vincular))
    table.insert(
        conexoes,
        Ciclo.RenderStepped:Connect(function()
            local camera = workspace.CurrentCamera
            local personagem = jogador.Character
            local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
            local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
            if
                not camera
                or not raiz
                or not raiz:IsA("BasePart")
                or not humanoide
                or humanoide.Health <= 0
            then
                vida.Visible = false
                return
            end
            local primeiraPessoa = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1
            -- Mantém a altura do braço em repouso, sem subir junto dos golpes ou da animação de queda.
            local referencia = raiz.Position - Vector3.new(0, 1.1, 0)
            local centro, visivel = camera:WorldToScreenPoint(referencia)
            local lado = camera:WorldToScreenPoint(raiz.Position - camera.CFrame.RightVector * 2.6)
            local topo = camera:WorldToScreenPoint(referencia + Vector3.new(0, 1.3, 0))
            local base = camera:WorldToScreenPoint(referencia - Vector3.new(0, 1.3, 0))
            local altura = math.clamp(math.abs(base.Y - topo.Y), 44, 110)
            if altura ~= ultimaAltura then
                ultimaAltura = altura
                vida.Size = UDim2.fromOffset(54, altura + 28)
                trilho.Size = UDim2.fromOffset(14, altura)
                nomeVida.Position = UDim2.fromOffset(0, altura + 1)
                valor.Position = UDim2.fromOffset(-8, altura + 14)
            end
            local deveExibir = visivel
                and not primeiraPessoa
                and not jogador:GetAttribute("InventarioAberto")
            if vida.Visible ~= deveExibir then
                vida.Visible = deveExibir
            end
            if not deveExibir then
                return
            end
            local tamanho = interface.AbsoluteSize
            local centroCorpo = camera:WorldToScreenPoint(raiz.Position)
            local margem = math.clamp(math.abs(centroCorpo.X - lado.X), 48, 220)
            -- WorldToScreenPoint inclui o inset superior; a ScreenGui já desconta esse espaço.
            local inset = game:GetService("GuiService"):GetGuiInset()
            local posicaoX =
                math.clamp(centroCorpo.X - margem - inset.X, 30, math.max(30, tamanho.X - 30))
            local posicaoY = math.clamp(
                centro.Y - inset.Y - altura / 2,
                12,
                math.max(12, tamanho.Y - altura - 36)
            )
            if posicaoX ~= ultimaPosicaoX or posicaoY ~= ultimaPosicaoY then
                ultimaPosicaoX = posicaoX
                ultimaPosicaoY = posicaoY
                vida.Position = UDim2.fromOffset(posicaoX, posicaoY)
            end
        end)
    )
    table.insert(
        limpezas,
        require(script.Parent.ControladorInventario).Criar(
            interface,
            jogador,
            Controlador.ExibirNotificacao
        )
    )
    table.insert(limpezas, require(script.Parent.ControladorHotbar).Criar(interface, jogador))
    table.insert(limpezas, require(script.Parent.BarraVidaChefe).Criar(interface, jogador))
    if jogador.Character then
        task.spawn(vincular, jogador.Character)
    end
    atualizarDinheiro()
end

function Controlador.Parar()
    for _, limpar in limpezas do
        limpar()
    end
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    for _, conexao in conexoesVida do
        conexao:Disconnect()
    end
    table.clear(limpezas)
    table.clear(conexoes)
    table.clear(conexoesVida)
    if animacaoVida then
        animacaoVida:Cancel()
        animacaoVida = nil
    end
    if tela then
        tela:Destroy()
        tela = nil
    end
    aviso = nil
    versaoAviso += 1
end

return Controlador

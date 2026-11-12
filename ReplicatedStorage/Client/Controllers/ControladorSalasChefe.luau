--!strict

local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Colecao = game:GetService("CollectionService")
local Ciclo = game:GetService("RunService")
local Animacoes = game:GetService("TweenService")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoSalasChefe)
local PreparadorVisual = require(Armazenamento.Client.Controllers.PreparadorConteudoVisual)

local Controlador = {}
local iniciado = false
local camadas: { [BasePart]: CFrame } = {}
local portas: { [Instance]: RBXScriptConnection } = {}
local conexoes: { RBXScriptConnection } = {}
local painel: ScreenGui?
local contagem: TextLabel?
local cortina: Frame?
local prazo = 0
local transicao: string? = nil
local versao = 0
local salasPreparadas: { [string]: any } = {}

local function atualizarPortas()
    for porta in portas do
        local identificador = porta:GetAttribute("IdentificadorSala")
        if
            typeof(identificador) == "string"
            and porta:GetAttribute("EstadoSala") == "Disponivel"
        then
            local prompt = porta:FindFirstChildWhichIsA("ProximityPrompt", true)
            local preparada = salasPreparadas[identificador]
            if prompt then
                prompt.Enabled = preparada ~= nil and preparada.Pronta == true
                prompt.ObjectText = if prompt.Enabled then "Sala do chefe" else "Preparando sala..."
            end
        end
    end
end

local function temPiso(posicao: Vector3, jogador: Player): boolean
    local parametros = RaycastParams.new()
    parametros.RespectCanCollide = true
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = if jogador.Character then { jogador.Character } else {}
    local piso =
        workspace:Raycast(posicao + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), parametros)
    return piso ~= nil and piso.Normal.Y > 0.5
end

local function observar(porta: Instance)
    if portas[porta] then
        return
    end

    local function registrarCamada(objeto: Instance)
        if objeto:IsA("BasePart") and objeto:GetAttribute("IndiceNevoa") then
            camadas[objeto] = objeto.CFrame
        end
    end
    for _, objeto in porta:GetChildren() do
        registrarCamada(objeto)
    end
    portas[porta] = porta.ChildAdded:Connect(registrarCamada)
    table.insert(conexoes, porta:GetAttributeChangedSignal("EstadoSala"):Connect(atualizarPortas))
    atualizarPortas()
end

local function esquecer(porta: Instance)
    if portas[porta] then
        portas[porta]:Disconnect()
        portas[porta] = nil
    end
    for _, objeto in porta:GetChildren() do
        if objeto:IsA("BasePart") and camadas[objeto] then
            objeto.CFrame = camadas[objeto]
            camadas[objeto] = nil
        end
    end
end

local function revelar()
    if cortina then
        Animacoes:Create(
            cortina,
            TweenInfo.new(Configuracao.DuracaoTransicao),
            { BackgroundTransparency = 1 }
        ):Play()
    end
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local jogador = Jogadores.LocalPlayer
    local remoto =
        Armazenamento:WaitForChild("Remotes"):WaitForChild("EstadoSalaChefe") :: RemoteEvent
    local tela = Instance.new("ScreenGui")
    tela.Name = "SalasChefe"
    tela.ResetOnSpawn = false
    tela.IgnoreGuiInset = true
    tela.DisplayOrder = 100
    tela.Parent = jogador:WaitForChild("PlayerGui")
    painel = tela
    local texto = Instance.new("TextLabel")
    texto.Name = "PrazoSaida"
    texto.AnchorPoint = Vector2.new(0.5, 0)
    texto.Position = UDim2.fromScale(0.5, 0.12)
    texto.Size = UDim2.fromOffset(540, 45)
    texto.BackgroundColor3 = Color3.fromRGB(15, 17, 20)
    texto.BackgroundTransparency = 0.2
    texto.TextColor3 = Color3.fromRGB(245, 225, 190)
    texto.Font = Enum.Font.GothamBold
    texto.TextSize = 20
    texto.TextWrapped = true
    texto.Visible = false
    texto.Parent = tela
    contagem = texto
    local fundo = Instance.new("Frame")
    fundo.Name = "TransicaoNevoa"
    fundo.Size = UDim2.fromScale(1, 1)
    fundo.BackgroundColor3 = Color3.fromRGB(175, 180, 185)
    fundo.BackgroundTransparency = 1
    fundo.BorderSizePixel = 0
    fundo.Parent = tela
    cortina = fundo
    for _, porta in Colecao:GetTagged("PortaNevoaChefe") do
        observar(porta)
    end
    table.insert(conexoes, Colecao:GetInstanceAddedSignal("PortaNevoaChefe"):Connect(observar))
    table.insert(conexoes, Colecao:GetInstanceRemovedSignal("PortaNevoaChefe"):Connect(esquecer))
    table.insert(
        conexoes,
        remoto.OnClientEvent:Connect(
            function(acao: string, identificador: string, valor: any, limite: any)
                if acao == "Antecipar" then
                    if
                        typeof(limite) ~= "table"
                        or typeof(limite.Versao) ~= "number"
                        or typeof(limite.Conteudo) ~= "table"
                    then
                        return
                    end
                    local existente = salasPreparadas[identificador]
                    if existente and existente.Versao == limite.Versao then
                        if existente.Pronta then
                            remoto:FireServer("SalaPronta", identificador, existente.Versao)
                        end
                        return
                    end
                    local preparada = { Versao = limite.Versao, Pronta = false }
                    salasPreparadas[identificador] = preparada
                    atualizarPortas()
                    task.spawn(function()
                        local function vigente(): boolean
                            return iniciado and salasPreparadas[identificador] == preparada
                        end
                        while vigente() and not preparada.Pronta do
                            local fim = os.clock() + Configuracao.LimiteCarregamento
                            local sucesso, motivo =
                                PreparadorVisual.Carregar(limite.Conteudo, fim, vigente)
                            while sucesso and vigente() and os.clock() < fim do
                                if temPiso(valor, jogador) then
                                    preparada.Pronta = true
                                    remoto:FireServer("SalaPronta", identificador, preparada.Versao)
                                    atualizarPortas()
                                    return
                                end
                                task.wait(0.05)
                            end
                            if vigente() then
                                warn(
                                    "[SalasChefe] Pre-carga "
                                        .. identificador
                                        .. ": "
                                        .. tostring(motivo or "Piso ainda nao replicado")
                                )
                                task.wait(3)
                            end
                        end
                    end)
                elseif acao == "Preparar" then
                    transicao = identificador
                    versao += 1
                    local atual = versao
                    Animacoes:Create(
                        fundo,
                        TweenInfo.new(Configuracao.DuracaoTransicao),
                        { BackgroundTransparency = 0 }
                    ):Play()
                    task.spawn(function()
                        local function vigente(): boolean
                            return iniciado and atual == versao and transicao == identificador
                        end
                        local preparada = if typeof(limite) == "table"
                            then salasPreparadas[limite.Sala]
                            else nil
                        if
                            preparada
                            and preparada.Pronta
                            and preparada.Versao == limite.Versao
                            and temPiso(valor, jogador)
                        then
                            task.wait(Configuracao.DuracaoTransicao)
                            if vigente() then
                                remoto:FireServer("Pronto", identificador)
                            end
                            return
                        end
                        if vigente() then
                            remoto:FireServer("FalhaCarregamento", identificador)
                            revelar()
                        end
                    end)
                elseif acao == "Concluir" or acao == "Cancelar" then
                    if transicao == identificador then
                        transicao = nil
                        versao += 1
                        revelar()
                    end
                elseif acao == "Retornar" then
                    Animacoes:Create(
                        fundo,
                        TweenInfo.new(Configuracao.DuracaoTransicao),
                        { BackgroundTransparency = 0 }
                    ):Play()
                    task.delay(Configuracao.DuracaoTransicao * 2, revelar)
                elseif acao == "Estado" then
                    prazo = if valor == "Recompensa" then limite else 0
                    texto.Visible = prazo > 0
                elseif acao == "Limpar" then
                    prazo = 0
                    texto.Visible = false
                    transicao = nil
                    versao += 1
                    revelar()
                end
            end
        )
    )
    remoto:FireServer("SolicitarSalas")
    table.insert(
        conexoes,
        jogador.CharacterRemoving:Connect(function()
            prazo = 0
            texto.Visible = false
            transicao = nil
            versao += 1
            revelar()
        end)
    )
    table.insert(
        conexoes,
        Ciclo.RenderStepped:Connect(function()
            local agora = workspace:GetServerTimeNow()
            for camada, origem in camadas do
                if not camada:IsDescendantOf(workspace) then
                    camadas[camada] = nil
                    continue
                end
                local fase = agora * 2 * math.pi / Configuracao.PeriodoNevoa
                    + (camada:GetAttribute("IndiceNevoa") :: number) * 2
                camada.CFrame = origem
                    * CFrame.new(math.sin(fase) * 0.35, math.cos(fase) * 0.45, 0)
                    * CFrame.Angles(0, 0, math.sin(fase) * 0.025)
            end
            if prazo > 0 then
                texto.Text =
                    string.format("Pegue o baú e saia: %ds", math.max(0, math.ceil(prazo - agora)))
            end
        end)
    )
end

function Controlador.Parar()
    iniciado = false
    table.clear(salasPreparadas)
    versao += 1
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    for _, conexao in portas do
        conexao:Disconnect()
    end
    table.clear(portas)
    for camada, origem in camadas do
        if camada.Parent then
            camada.CFrame = origem
        end
    end
    table.clear(camadas)
    if painel then
        painel:Destroy()
    end
    painel = nil
    contagem = nil
    cortina = nil
    prazo = 0
    transicao = nil
end

return Controlador

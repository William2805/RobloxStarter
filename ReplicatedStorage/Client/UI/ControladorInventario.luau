--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Entrada = game:GetService("UserInputService")
local Ciclo = game:GetService("RunService")
local Tema = require(script.Parent.TemaMedieval)
local Previa = require(script.Parent.PreviaItem)
local Espadas = require(Armazenamento.Shared.Definitions.WeaponDefinitions)
local Materiais = require(Armazenamento.Shared.Definitions.MaterialDefinitions)
local Habilidades = require(Armazenamento.Shared.Config.ConfiguracaoHabilidadesEspadas)
local Apresentacao = require(script.Parent.ApresentacaoInventario)

local Controlador = {}

function Controlador.Criar(tela: ScreenGui, jogador: Player, notificar: (any) -> ())
    local remoto =
        Armazenamento:WaitForChild("Remotes"):WaitForChild("EstadoInventario") :: RemoteEvent
    local conexoes: { RBXScriptConnection } = {}
    local colecao: { [string]: boolean } = {}
    local abaAtual = "Espadas"
    local selecionada = "StarterSword"
    local versaoSessao: number? = nil
    local solicitando = false
    local cancelamento = 0
    local acaoCarga: (() -> ())? = nil
    local apresentacao: any
    local selecionarCategoria: (string) -> ()
    local alternar: () -> ()
    local quadro =
        Tema.Painel(tela, "Inventario", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(720, 460))
    quadro.AnchorPoint = Vector2.new(0.5, 0.5)
    quadro.Visible = false
    quadro.ZIndex = 5
    local titulo = Tema.Rotulo(
        quadro,
        "Titulo",
        "INVENTÁRIO",
        UDim2.fromOffset(56, 40),
        UDim2.new(1, -152, 0, 30),
        27
    )
    titulo.TextXAlignment = Enum.TextXAlignment.Left
    local subtitulo = Tema.Rotulo(
        quadro,
        "Subtitulo",
        "Escolha a espada que acompanha sua jornada.",
        UDim2.fromOffset(56, 76),
        UDim2.new(1, -112, 0, 22),
        16
    )
    subtitulo.TextColor3 = Tema.Suave
    subtitulo.TextXAlignment = Enum.TextXAlignment.Left
    local fechar =
        Tema.Botao(quadro, "Fechar", "×", UDim2.new(1, -84, 0, 40), UDim2.fromOffset(28, 28))
    local conteudo = Instance.new("ScrollingFrame")
    conteudo.Name = "Colecao"
    conteudo.Position = UDim2.fromOffset(56, 144)
    conteudo.Size = UDim2.new(1, -112, 0, 232)
    conteudo.BackgroundTransparency = 1
    conteudo.BorderSizePixel = 0
    conteudo.ScrollBarThickness = 3
    conteudo.ScrollBarImageColor3 = Tema.Ouro
    conteudo.ScrollingDirection = Enum.ScrollingDirection.X
    conteudo.AutomaticCanvasSize = Enum.AutomaticSize.X
    conteudo.CanvasSize = UDim2.new()
    conteudo.Parent = quadro
    local detalhes = Tema.Rotulo(
        quadro,
        "Detalhes",
        "",
        UDim2.fromOffset(56, 392),
        UDim2.new(1, -112, 0, 88),
        17
    )
    detalhes.TextXAlignment = Enum.TextXAlignment.Left
    detalhes.TextYAlignment = Enum.TextYAlignment.Top
    local anterior =
        Tema.Botao(quadro, "Anterior", "‹", UDim2.fromOffset(26, 244), UDim2.fromOffset(22, 32))
    local proximo =
        Tema.Botao(quadro, "Proximo", "›", UDim2.new(1, -48, 0, 244), UDim2.fromOffset(22, 32))
    local bolsa =
        Tema.Botao(tela, "AbrirBolsa", "", UDim2.new(0, 18, 0.45, -28), UDim2.fromOffset(58, 62))
    bolsa.BackgroundColor3 = Tema.Fundo
    Tema.Bolsa(bolsa)
    local atalho =
        Tema.Rotulo(bolsa, "Atalho", "I", UDim2.new(0, 0, 1, 0), UDim2.new(1, 0, 0, 16), 15)
    atalho.TextColor3 = Tema.Destaque

    alternar = function()
        if versaoSessao then
            acaoCarga = nil
            apresentacao.Pronto = false
            remoto:FireServer("FecharInventario", nil, versaoSessao)
        elseif not solicitando then
            local cameraAtual = workspace.CurrentCamera
            if not cameraAtual or cameraAtual.CameraType == Enum.CameraType.Scriptable then
                return
            end
            solicitando = true
            cancelamento += 1
            local geracao = cancelamento
            remoto:FireServer("AbrirInventario")
            task.delay(5, function()
                if cancelamento == geracao then
                    solicitando = false
                end
            end)
        end
    end

    apresentacao = Apresentacao.Criar(tela, jogador, quadro, function(categoria)
        selecionarCategoria(categoria)
    end, alternar)

    local function atualizarDetalhes()
        if abaAtual == "Espadas" then
            local espada = Espadas.ObterPorId(selecionada)
            if espada then
                detalhes.Text = espada.DisplayName .. " — " .. espada.ToolTip
                local conjunto = Habilidades[espada.Id]
                if conjunto then
                    for _, nome in { "OndaCortes", "CorteRapido", "CorteVendaval" } do
                        local habilidade = conjunto[nome]
                        detalhes.Text ..= string.format(
                            "\n%s — %s • recarga %ds",
                            habilidade.Tecla,
                            habilidade.Nome,
                            habilidade.Recarga
                        )
                    end
                else
                    detalhes.Text ..= "\nHabilidades desta espada: em breve."
                end
            end
        elseif abaAtual == "Materiais" then
            detalhes.Text = "Materiais disponíveis para a progressão da sua jornada."
        else
            detalhes.Text = string.format(
                "Cargas seguras: %d/%d%s",
                jogador:GetAttribute("SecuredCargoCount") or 0,
                jogador:GetAttribute("MaxSecuredCargo") or 100,
                if jogador:GetAttribute("CarryingVulnerableCargo")
                    then " • Transportando: " .. tostring(
                        jogador:GetAttribute("TreasureName") or "Tesouro"
                    )
                    else ""
            )
        end
    end

    local function reconstruir()
        for _, objeto in conteudo:GetChildren() do
            objeto:Destroy()
        end
        local disposicao = Instance.new("UIListLayout")
        disposicao.FillDirection = Enum.FillDirection.Horizontal
        disposicao.Padding = UDim.new(0, 12)
        disposicao.SortOrder = Enum.SortOrder.LayoutOrder
        disposicao.Parent = conteudo
        local quantidade = 0
        if abaAtual == "Espadas" then
            for _, espada in Espadas.ObterTodos() do
                if not colecao[espada.Id] then
                    continue
                end
                quantidade += 1
                local cartao =
                    Tema.Painel(conteudo, espada.Id, UDim2.new(), UDim2.fromOffset(208, 224))
                cartao.LayoutOrder = espada.Level
                cartao.BackgroundColor3 = Tema.Cartao
                local modelo = Armazenamento:FindFirstChild("PreviasEspadas")
                local visual = if modelo then modelo:FindFirstChild(espada.Id) else nil
                if visual and visual:IsA("Model") then
                    Previa.Criar(
                        cartao,
                        visual,
                        UDim2.fromOffset(20, 8),
                        UDim2.fromOffset(168, 112)
                    )
                end
                Tema.Rotulo(
                    cartao,
                    "Nome",
                    string.upper(espada.DisplayName),
                    UDim2.fromOffset(8, 122),
                    UDim2.fromOffset(192, 24),
                    18
                )
                local combo = espada.Combo
                local finalizador = if combo then combo.Hits[#combo.Hits].Damage else espada.Damage
                Tema.Rotulo(
                    cartao,
                    "Dano",
                    string.format("Dano %d • Finalizador %d", espada.Damage, finalizador),
                    UDim2.fromOffset(8, 148),
                    UDim2.fromOffset(192, 22),
                    15
                )
                local equipada = jogador:GetAttribute("WeaponLevel") == espada.Level
                local botao = Tema.Botao(
                    cartao,
                    "Equipar",
                    if equipada then "EQUIPADA" else "EQUIPAR",
                    UDim2.fromOffset(14, 180),
                    UDim2.fromOffset(180, 30)
                )
                botao.BackgroundColor3 = if equipada then Tema.Destaque else Tema.Ouro
                botao.Activated:Connect(function()
                    if not versaoSessao or not apresentacao.Pronto then
                        return
                    end
                    selecionada = espada.Id
                    atualizarDetalhes()
                    remoto:FireServer("Equipar", espada.Id, versaoSessao)
                end)
                local informacoes = Tema.Botao(
                    cartao,
                    "Descricao",
                    "VER",
                    UDim2.fromOffset(144, 5),
                    UDim2.fromOffset(56, 24)
                )
                informacoes.BackgroundTransparency = 1
                informacoes.TextColor3 = Tema.Suave
                informacoes.TextSize = 14
                informacoes.Activated:Connect(function()
                    if not versaoSessao or not apresentacao.Pronto then
                        return
                    end
                    selecionada = espada.Id
                    atualizarDetalhes()
                    remoto:FireServer("DemonstrarEspada", espada.Id, versaoSessao)
                end)
            end
        elseif abaAtual == "Materiais" then
            for indice, material in Materiais.ObterTodos() do
                quantidade += 1
                local cartao =
                    Tema.Painel(conteudo, material.Id, UDim2.new(), UDim2.fromOffset(170, 224))
                cartao.LayoutOrder = indice
                Tema.Rotulo(
                    cartao,
                    "Nome",
                    material.DisplayName,
                    UDim2.fromOffset(10, 36),
                    UDim2.fromOffset(150, 64),
                    22
                )
                Tema.Rotulo(
                    cartao,
                    "Quantidade",
                    tostring(jogador:GetAttribute("Material_" .. material.Id) or 0),
                    UDim2.fromOffset(10, 118),
                    UDim2.fromOffset(150, 50),
                    30
                )
            end
        else
            local ferramentas = {}
            for _, recipiente in { jogador:FindFirstChildOfClass("Backpack"), jogador.Character } do
                if recipiente then
                    for _, objeto in recipiente:GetChildren() do
                        if objeto:IsA("Tool") and objeto:GetAttribute("ItemType") ~= "Weapon" then
                            table.insert(ferramentas, objeto)
                        end
                    end
                end
            end
            table.sort(ferramentas, function(a, b)
                return a.Name < b.Name
            end)
            for indice, ferramenta in ferramentas do
                quantidade += 1
                local cartao =
                    Tema.Painel(conteudo, "Carga", UDim2.new(), UDim2.fromOffset(208, 224))
                cartao.LayoutOrder = indice
                Tema.Rotulo(
                    cartao,
                    "Nome",
                    ferramenta.Name,
                    UDim2.fromOffset(12, 30),
                    UDim2.fromOffset(184, 110),
                    22
                )
                local botao = Tema.Botao(
                    cartao,
                    "Selecionar",
                    if ferramenta.Parent == jogador.Character then "GUARDAR" else "SELECIONAR",
                    UDim2.fromOffset(14, 180),
                    UDim2.fromOffset(180, 30)
                )
                botao.Activated:Connect(function()
                    if not versaoSessao or not apresentacao.Pronto then
                        return
                    end
                    acaoCarga = function()
                        local humanoide = jogador.Character
                            and jogador.Character:FindFirstChildOfClass("Humanoid")
                        if humanoide and humanoide.Health > 0 and ferramenta.Parent then
                            if ferramenta.Parent == jogador.Character then
                                humanoide:UnequipTools()
                            elseif
                                ferramenta.Parent == jogador:FindFirstChildOfClass("Backpack")
                            then
                                humanoide:EquipTool(ferramenta)
                            end
                        end
                    end
                    apresentacao.Pronto = false
                    remoto:FireServer("FecharInventario", nil, versaoSessao)
                end)
            end
        end
        if quantidade == 0 then
            Tema.Rotulo(
                conteudo,
                "Vazio",
                "Nenhum item nesta categoria.",
                UDim2.new(),
                UDim2.new(1, 0, 0, 180),
                22
            )
        end
        atualizarDetalhes()
    end

    selecionarCategoria = function(categoria: string)
        if not versaoSessao or not apresentacao.Pronto then
            return
        end
        if categoria == "Cards" then
            remoto:FireServer("DemonstrarEspada", nil, versaoSessao)
            return
        end
        abaAtual = categoria
        titulo.Text = categoria:upper()
        subtitulo.Text = if categoria == "Espadas"
            then "Demonstre uma espada antes de confirmar o equipamento."
            else if categoria == "Materiais"
                then "Recursos reunidos durante sua jornada."
                else "Escolha uma carga para transportar."
        conteudo.CanvasPosition = Vector2.zero
        reconstruir()
        apresentacao.MostrarCategoria()
        if categoria == "Espadas" then
            local equipada =
                Espadas.ObterPorNivel(tonumber(jogador:GetAttribute("WeaponLevel")) or 1)
            selecionada = if equipada then equipada.Id else selecionada
            atualizarDetalhes()
            remoto:FireServer("DemonstrarEspada", selecionada, versaoSessao)
        else
            remoto:FireServer("DemonstrarEspada", nil, versaoSessao)
        end
    end

    bolsa.Activated:Connect(alternar)
    fechar.Activated:Connect(alternar)
    anterior.Activated:Connect(function()
        conteudo.CanvasPosition = Vector2.new(math.max(0, conteudo.CanvasPosition.X - 220), 0)
    end)
    proximo.Activated:Connect(function()
        conteudo.CanvasPosition = Vector2.new(
            math.max(
                0,
                math.min(
                    conteudo.AbsoluteCanvasSize.X - conteudo.AbsoluteWindowSize.X,
                    conteudo.CanvasPosition.X + 220
                )
            ),
            0
        )
    end)
    table.insert(
        conexoes,
        Entrada.InputBegan:Connect(function(entrada, processada)
            if not processada and entrada.KeyCode == Enum.KeyCode.I then
                alternar()
            end
        end)
    )
    table.insert(
        conexoes,
        remoto.OnClientEvent:Connect(function(acao, valor, imediato)
            if acao == "AberturaAutorizada" and typeof(valor) == "number" then
                cancelamento += 1
                solicitando = false
                versaoSessao = valor
                acaoCarga = nil
                apresentacao.Abrir()
                remoto:FireServer("Solicitar")
            elseif acao == "AberturaRecusada" then
                solicitando = false
                notificar({ Kind = "Error", Text = tostring(valor) })
            elseif acao == "FecharInventario" and valor == versaoSessao then
                apresentacao.Fechar(imediato == true)
                if imediato then
                    acaoCarga = nil
                end
            elseif acao == "InventarioEncerrado" and valor == versaoSessao then
                versaoSessao = nil
                apresentacao.Fechar(true)
                local executar = acaoCarga
                acaoCarga = nil
                if executar and not imediato then
                    executar()
                end
            elseif acao == "Colecao" and typeof(valor) == "table" then
                colecao = valor
                if quadro.Visible then
                    reconstruir()
                end
            elseif acao == "Recusado" then
                notificar({ Kind = "Error", Text = tostring(valor) })
            end
        end)
    )
    table.insert(
        conexoes,
        jogador.AttributeChanged:Connect(function(nome)
            if
                quadro.Visible
                and (
                    nome:sub(1, 9) == "Material_"
                    or nome == "WeaponLevel"
                    or nome == "SecuredCargoCount"
                )
            then
                reconstruir()
            end
        end)
    )

    table.insert(
        conexoes,
        workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
            if versaoSessao then
                acaoCarga = nil
                apresentacao.Fechar(true)
                remoto:FireServer("FecharInventario", nil, versaoSessao)
            end
        end)
    )
    local ultimoConteudo = ""
    local decorrido = 0
    table.insert(
        conexoes,
        Ciclo.Heartbeat:Connect(function(intervalo)
            decorrido += intervalo
            if decorrido >= 0.2 and quadro.Visible then
                decorrido = 0
                atualizarDetalhes()
                if abaAtual == "Cargas" then
                    local resumo = {}
                    for _, recipiente in
                        { jogador:FindFirstChildOfClass("Backpack"), jogador.Character }
                    do
                        if recipiente then
                            for _, objeto in recipiente:GetChildren() do
                                if objeto:IsA("Tool") then
                                    table.insert(resumo, objeto.Name .. ":" .. recipiente.Name)
                                end
                            end
                        end
                    end
                    table.sort(resumo)
                    local atual = table.concat(resumo, "|")
                    if atual ~= ultimoConteudo then
                        ultimoConteudo = atual
                        reconstruir()
                    end
                end
            end
        end)
    )
    remoto:FireServer("Solicitar")
    return function()
        cancelamento += 1
        if versaoSessao then
            remoto:FireServer("FecharInventario", nil, versaoSessao)
        end
        apresentacao.Destruir()
        bolsa:Destroy()
        for _, conexao in conexoes do
            conexao:Disconnect()
        end
    end
end

return Controlador

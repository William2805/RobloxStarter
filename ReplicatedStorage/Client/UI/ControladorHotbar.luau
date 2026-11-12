--!strict

local Entrada = game:GetService("UserInputService")
local Tema = require(script.Parent.TemaMedieval)
local Previa = require(script.Parent.PreviaItem)
local Controlador = {}
local teclas = {
    Enum.KeyCode.One,
    Enum.KeyCode.Two,
    Enum.KeyCode.Three,
    Enum.KeyCode.Four,
    Enum.KeyCode.Five,
    Enum.KeyCode.Six,
    Enum.KeyCode.Seven,
    Enum.KeyCode.Eight,
    Enum.KeyCode.Nine,
}

function Controlador.Criar(tela: ScreenGui, jogador: Player)
    local conexoes: { RBXScriptConnection } = {}
    local conexoesPersonagem: { RBXScriptConnection } = {}
    local conexoesMochila: { RBXScriptConnection } = {}
    local ferramentas: { Tool } = {}
    local ordem: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any
    local contador = 0
    local pagina = 1
    local porPagina = 6
    local agendada = false
    local ativo = true
    local mochila = jogador:WaitForChild("Backpack")
    local painel = Instance.new("Frame")
    painel.Name = "HotbarMedieval"
    painel.AnchorPoint = Vector2.new(0.5, 1)
    painel.Position = UDim2.new(0.5, 0, 1, if Entrada.TouchEnabled then -92 else -32)
    painel.Size = UDim2.fromOffset(580, 82)
    painel.BackgroundTransparency = 1
    painel.Parent = tela
    local escala = Instance.new("UIScale")
    escala.Parent = painel
    local slots = Instance.new("Frame")
    slots.Name = "Slots"
    slots.BackgroundTransparency = 1
    slots.Size = UDim2.fromScale(1, 1)
    slots.Parent = painel
    local anterior =
        Tema.Botao(painel, "Anterior", "‹", UDim2.fromOffset(0, 26), UDim2.fromOffset(24, 32))
    local proximo =
        Tema.Botao(painel, "Proximo", "›", UDim2.fromOffset(556, 26), UDim2.fromOffset(24, 32))
    local descricao = Tema.Rotulo(
        painel,
        "Selecionado",
        "",
        UDim2.fromOffset(0, -24),
        UDim2.fromOffset(580, 22),
        18
    )

    local function selecionar(indice: number)
        -- A captura e as fases ocupadas de uma habilidade reservam o equipamento atual.
        if
            jogador:GetAttribute("InventarioAberto")
            or jogador:GetAttribute("HabilidadeEspadaAtiva")
            or jogador:GetAttribute("CapturadoHabilidade")
        then
            return
        end
        local ferramenta = ferramentas[(pagina - 1) * porPagina + indice]
        local personagem = jogador.Character
        local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
        if
            not ferramenta
            or not humanoide
            or humanoide.Health <= 0
            or jogador:GetAttribute("Ragdoll")
            or jogador:GetAttribute("AgarradoElemental")
        then
            return
        end
        if ferramenta.Parent == personagem then
            humanoide:UnequipTools()
        elseif ferramenta.Parent == mochila then
            humanoide:EquipTool(ferramenta)
        end
    end

    local function reconstruir()
        if not ativo then
            return
        end
        agendada = false
        table.clear(ferramentas)
        local personagem = jogador.Character
        for _, recipiente in { mochila, personagem } do
            if recipiente then
                for _, objeto in recipiente:GetChildren() do
                    if objeto:IsA("Tool") then
                        if not ordem[objeto] then
                            contador += 1
                            ordem[objeto] = contador
                        end
                        table.insert(ferramentas, objeto)
                    end
                end
            end
        end
        table.sort(ferramentas, function(a, b)
            local armaA = a:GetAttribute("ItemType") == "Weapon"
            local armaB = b:GetAttribute("ItemType") == "Weapon"
            if armaA ~= armaB then
                return armaA
            end
            return ordem[a] < ordem[b]
        end)
        pagina = math.clamp(pagina, 1, math.max(1, math.ceil(#ferramentas / porPagina)))
        for _, objeto in slots:GetChildren() do
            objeto:Destroy()
        end
        local quantidade = math.min(porPagina, #ferramentas - (pagina - 1) * porPagina)
        local inicio = (580 - quantidade * 84) / 2
        descricao.Text = ""
        for indice = 1, quantidade do
            local ferramenta = ferramentas[(pagina - 1) * porPagina + indice]
            local equipada = ferramenta.Parent == personagem
            local botao = Tema.Botao(
                slots,
                "Slot" .. indice,
                "",
                UDim2.fromOffset(inicio + (indice - 1) * 84 + 3, 4),
                UDim2.fromOffset(76, 74)
            )
            botao.BackgroundColor3 = if equipada then Color3.fromRGB(78, 57, 29) else Tema.Cartao
            Tema.Contornar(
                botao,
                if equipada then Tema.Destaque else Tema.Ouro,
                if equipada then 2 else 1
            )
            local visual = ferramenta:FindFirstChild("Visual")
            if visual and visual:IsA("Model") then
                Previa.Criar(botao, visual, UDim2.fromOffset(12, 6), UDim2.fromOffset(52, 45))
            else
                Tema.Rotulo(
                    botao,
                    "Simbolo",
                    if ferramenta:GetAttribute("ItemType") == "Weapon" then "⚔" else "◇",
                    UDim2.fromOffset(10, 6),
                    UDim2.fromOffset(56, 38),
                    30
                )
            end
            local nome = Tema.Rotulo(
                botao,
                "Nome",
                ferramenta.Name,
                UDim2.fromOffset(4, 50),
                UDim2.fromOffset(68, 20),
                12
            )
            nome.TextTruncate = Enum.TextTruncate.AtEnd
            nome.TextWrapped = false
            Tema.Rotulo(
                botao,
                "Tecla",
                tostring(indice),
                UDim2.fromOffset(3, 0),
                UDim2.fromOffset(14, 18),
                14
            )
            botao.Activated:Connect(function()
                selecionar(indice)
            end)
            if equipada then
                descricao.Text = string.upper(ferramenta.Name)
            end
        end
        anterior.Visible = pagina > 1
        proximo.Visible = pagina * porPagina < #ferramentas
    end

    local function agendar()
        if agendada or not ativo then
            return
        end
        agendada = true
        task.defer(reconstruir)
    end

    local function observar(personagem: Model)
        for _, conexao in conexoesPersonagem do
            conexao:Disconnect()
        end
        table.clear(conexoesPersonagem)
        table.insert(conexoesPersonagem, personagem.ChildAdded:Connect(agendar))
        table.insert(conexoesPersonagem, personagem.ChildRemoved:Connect(agendar))
        agendar()
    end

    local function observarMochila(novaMochila: Instance)
        if not novaMochila:IsA("Backpack") then
            return
        end
        for _, conexao in conexoesMochila do
            conexao:Disconnect()
        end
        table.clear(conexoesMochila)
        mochila = novaMochila
        table.insert(conexoesMochila, mochila.ChildAdded:Connect(agendar))
        table.insert(conexoesMochila, mochila.ChildRemoved:Connect(agendar))
        agendar()
    end

    anterior.Activated:Connect(function()
        pagina -= 1
        reconstruir()
    end)
    proximo.Activated:Connect(function()
        pagina += 1
        reconstruir()
    end)
    table.insert(conexoes, jogador.ChildAdded:Connect(observarMochila))
    table.insert(conexoes, jogador.CharacterAdded:Connect(observar))
    table.insert(conexoes, jogador.CharacterRemoving:Connect(agendar))
    table.insert(
        conexoes,
        Entrada.InputBegan:Connect(function(entrada, processada)
            if processada then
                return
            end
            for indice, tecla in teclas do
                if entrada.KeyCode == tecla and indice <= porPagina then
                    selecionar(indice)
                    break
                end
            end
        end)
    )
    local function ajustar()
        escala.Scale = math.min(
            1,
            math.max(0.45, (tela.AbsoluteSize.X - (if Entrada.TouchEnabled then 180 else 24)) / 580)
        )
    end
    table.insert(conexoes, tela:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar))
    ajustar()
    observarMochila(mochila)
    if jogador.Character then
        observar(jogador.Character)
    end
    reconstruir()
    return function()
        ativo = false
        for _, conexao in conexoes do
            conexao:Disconnect()
        end
        for _, conexao in conexoesPersonagem do
            conexao:Disconnect()
        end
        for _, conexao in conexoesMochila do
            conexao:Disconnect()
        end
    end
end

return Controlador

--!strict

local Ciclo = game:GetService("RunService")

local Painel = {}
local iniciado = false

function Painel.FormatarResumo(resumo: any): string
    local linhas = {
        "Situação: " .. tostring(resumo.Estado),
        "Padrão observado: " .. tostring(resumo.Padrao),
        "Estratégia: " .. tostring(resumo.Estrategia) .. " | etapa " .. tostring(resumo.Etapa),
        "Ação: " .. tostring(resumo.Acao),
        "Escolha: " .. (if resumo.Explorando then "exploração" else "maior valor esperado"),
        string.format(
            "Exploração: %.0f%% | atualizações: %d",
            resumo.Exploracao * 100,
            resumo.Atualizacoes
        ),
        string.format("Recompensa descontada: %+.3f", resumo.Recompensa),
        "",
        "Q = retorno esperado; P = probabilidade de escolha",
        "P não representa chance de vitória.",
    }
    for _, opcao in resumo.Politica do
        table.insert(
            linhas,
            string.format(
                "%s | Q %+.3f | %s",
                opcao.Estrategia,
                opcao.Valor,
                if opcao.Disponivel
                    then string.format("P %.1f%%", opcao.Probabilidade * 100)
                    else "indisponível"
            )
        )
    end
    table.insert(linhas, "\nÚltimas atualizações (máximo 20)")
    for indice = #resumo.Historico, 1, -1 do
        local registro = resumo.Historico[indice]
        table.insert(
            linhas,
            string.format(
                "#%d %s | R %+.3f | Q %+.3f → %+.3f | %s",
                registro.Numero,
                registro.Estrategia,
                registro.Recompensa,
                registro.Anterior,
                registro.Novo,
                registro.Motivo or ""
            )
        )
    end
    if resumo.Encerrado then
        table.insert(linhas, "\nEncontro encerrado: " .. tostring(resumo.Motivo))
        table.insert(linhas, "Memória do servidor descartada.")
    end
    return table.concat(linhas, "\n")
end

-- O teste pode fornecer EhStudio=false sem tocar em LocalPlayer ou conectar remotos.
function Painel.Iniciar(dependencias: any?): boolean
    local ehStudio = if dependencias and dependencias.EhStudio ~= nil
        then dependencias.EhStudio
        else Ciclo:IsStudio()
    if not ehStudio or iniciado then
        return false
    end
    local jogadores = game:GetService("Players")
    local jogador = if dependencias then dependencias.Jogador else jogadores.LocalPlayer
    if not jogador then
        return false
    end
    local gui = jogador:WaitForChild("PlayerGui")
    if gui:FindFirstChild("DiagnosticoAprendizadoElemental") then
        return false
    end
    local remoto = if dependencias
        then dependencias.Remoto
        else game:GetService("ReplicatedStorage")
            :WaitForChild("Remotes")
            :WaitForChild("RequestAbility")
    iniciado = true
    local tela = Instance.new("ScreenGui")
    tela.Name = "DiagnosticoAprendizadoElemental"
    tela.ResetOnSpawn = false
    tela.DisplayOrder = 80
    tela.Enabled = false
    local quadro = Instance.new("Frame")
    quadro.Name = "Quadro"
    quadro.AnchorPoint = Vector2.new(1, 0)
    quadro.Position = UDim2.new(1, -12, 0, 80)
    quadro.Size = UDim2.new(0.42, 0, 0.7, 0)
    quadro.BackgroundColor3 = Color3.fromRGB(20, 25, 34)
    quadro.BackgroundTransparency = 0.08
    quadro.Parent = tela
    local limite = Instance.new("UISizeConstraint")
    limite.MaxSize = Vector2.new(620, 640)
    limite.Parent = quadro
    local titulo = Instance.new("TextButton")
    titulo.Name = "Recolher"
    titulo.Size = UDim2.new(1, 0, 0, 36)
    titulo.BackgroundColor3 = Color3.fromRGB(35, 58, 77)
    titulo.TextColor3 = Color3.new(1, 1, 1)
    titulo.Font = Enum.Font.GothamBold
    titulo.TextSize = 14
    titulo.Text = "− Aprendizado do elemental · Studio"
    titulo.Parent = quadro
    local rolagem = Instance.new("ScrollingFrame")
    rolagem.Name = "Conteudo"
    rolagem.Position = UDim2.fromOffset(0, 36)
    rolagem.Size = UDim2.new(1, 0, 1, -36)
    rolagem.BackgroundTransparency = 1
    rolagem.ScrollBarThickness = 6
    rolagem.AutomaticCanvasSize = Enum.AutomaticSize.Y
    rolagem.CanvasSize = UDim2.new()
    rolagem.Parent = quadro
    local texto = Instance.new("TextLabel")
    texto.Name = "Resumo"
    texto.Position = UDim2.fromOffset(10, 10)
    texto.Size = UDim2.new(1, -26, 0, 0)
    texto.AutomaticSize = Enum.AutomaticSize.Y
    texto.BackgroundTransparency = 1
    texto.TextColor3 = Color3.fromRGB(225, 235, 245)
    texto.Font = Enum.Font.Code
    texto.TextSize = 13
    texto.TextXAlignment = Enum.TextXAlignment.Left
    texto.TextYAlignment = Enum.TextYAlignment.Top
    texto.TextWrapped = true
    texto.Text = "Aguardando um encontro com o elemental."
    texto.Parent = rolagem
    local recolhido = false
    titulo.Activated:Connect(function()
        recolhido = not recolhido
        rolagem.Visible = not recolhido
        quadro.Size = if recolhido then UDim2.new(0.42, 0, 0, 36) else UDim2.new(0.42, 0, 0.7, 0)
        titulo.Text = (if recolhido then "+ " else "− ") .. "Aprendizado do elemental · Studio"
    end)
    local ultimoInstante = -math.huge
    local resumoAtual: any = nil

    local function atualizarVisibilidade()
        local personagem = jogador.Character
        local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
        local modelo = resumoAtual and resumoAtual.Modelo
        local vidaElemental = if typeof(modelo) == "Instance" and modelo:IsA("Model")
            then modelo:FindFirstChildOfClass("Humanoid")
            else nil
        local emBatalha = resumoAtual ~= nil
            and not resumoAtual.Encerrado
            and type(resumoAtual.Encontro) == "string"
            and resumoAtual.Encontro == jogador:GetAttribute("SalaChefeAtual")
            and vidaElemental ~= nil
            and modelo:IsDescendantOf(workspace)
            and modelo:GetAttribute("EncounterId") == resumoAtual.Encontro
            and modelo:GetAttribute("IAElemental") == true
            and modelo:GetAttribute("AguardandoOcupante") ~= true
            and vidaElemental.Health > 0
            and humanoide ~= nil
            and humanoide.Health > 0
        tela.Enabled = emBatalha == true
        if not emBatalha then
            resumoAtual = nil
        end
    end

    local conexao = remoto.OnClientEvent:Connect(function(evento: string, resumo: any)
        if evento ~= "DiagnosticoAprendizadoElemental" or type(resumo) ~= "table" then
            return
        end
        if type(resumo.Instante) ~= "number" or resumo.Instante < ultimoInstante then
            return
        end
        ultimoInstante = resumo.Instante
        resumoAtual = resumo
        texto.Text = Painel.FormatarResumo(resumo)
        atualizarVisibilidade()
    end)
    local decorrido = 0
    local observacao = Ciclo.Heartbeat:Connect(function(intervalo)
        decorrido += intervalo
        if decorrido >= 0.2 then
            decorrido = 0
            atualizarVisibilidade()
        end
    end)
    local observacaoSala =
        jogador:GetAttributeChangedSignal("SalaChefeAtual"):Connect(atualizarVisibilidade)
    tela.Destroying:Connect(function()
        conexao:Disconnect()
        observacao:Disconnect()
        observacaoSala:Disconnect()
        iniciado = false
    end)
    tela.Parent = gui
    return true
end

return Painel

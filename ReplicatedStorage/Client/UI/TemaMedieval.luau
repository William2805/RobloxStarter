--!strict

local Tema = {
    Fundo = Color3.fromRGB(22, 17, 12),
    Cartao = Color3.fromRGB(40, 30, 20),
    Ouro = Color3.fromRGB(169, 126, 61),
    Destaque = Color3.fromRGB(221, 190, 120),
    Texto = Color3.fromRGB(244, 228, 190),
    Suave = Color3.fromRGB(174, 155, 117),
    Vermelho = Color3.fromRGB(190, 51, 48),
}

function Tema.Contornar(objeto: Instance, cor: Color3?, espessura: number?): UIStroke
    local contorno = Instance.new("UIStroke")
    contorno.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    contorno.Color = cor or Tema.Ouro
    contorno.Thickness = espessura or 1
    contorno.Parent = objeto
    return contorno
end

function Tema.Arredondar(objeto: Instance, raio: number)
    local canto = Instance.new("UICorner")
    canto.CornerRadius = UDim.new(0, raio)
    canto.Parent = objeto
end

function Tema.Painel(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2): Frame
    local painel = Instance.new("Frame")
    painel.Name = nome
    painel.Position = posicao
    painel.Size = tamanho
    painel.BackgroundColor3 = Tema.Fundo
    painel.BorderSizePixel = 0
    painel.Parent = pai
    Tema.Arredondar(painel, 6)
    Tema.Contornar(painel)
    return painel
end

function Tema.Rotulo(
    pai: Instance,
    nome: string,
    texto: string,
    posicao: UDim2,
    tamanho: UDim2,
    fonte: number
): TextLabel
    local rotulo = Instance.new("TextLabel")
    rotulo.Name = nome
    rotulo.Text = texto
    rotulo.Position = posicao
    rotulo.Size = tamanho
    rotulo.BackgroundTransparency = 1
    rotulo.TextColor3 = Tema.Texto
    rotulo.Font = Enum.Font.Garamond
    rotulo.TextSize = fonte
    rotulo.TextWrapped = true
    rotulo.Parent = pai
    return rotulo
end

function Tema.Botao(
    pai: Instance,
    nome: string,
    texto: string,
    posicao: UDim2,
    tamanho: UDim2
): TextButton
    local botao = Instance.new("TextButton")
    botao.Name = nome
    botao.Text = texto
    botao.Position = posicao
    botao.Size = tamanho
    botao.BackgroundColor3 = Tema.Ouro
    botao.TextColor3 = Tema.Fundo
    botao.Font = Enum.Font.Garamond
    botao.TextSize = 18
    botao.BorderSizePixel = 0
    botao.Parent = pai
    Tema.Arredondar(botao, 4)
    return botao
end

-- Desenha a bolsa com formas locais, sem depender de imagens externas.
function Tema.Bolsa(pai: Instance)
    local alca = Tema.Painel(pai, "Alca", UDim2.fromScale(0.32, 0.12), UDim2.fromScale(0.36, 0.3))
    alca.BackgroundTransparency = 1
    local corpo = Tema.Painel(pai, "Couro", UDim2.fromScale(0.17, 0.3), UDim2.fromScale(0.66, 0.58))
    corpo.BackgroundColor3 = Color3.fromRGB(113, 74, 35)
    Tema.Contornar(corpo, Tema.Destaque, 2)
    local aba = Tema.Painel(corpo, "Aba", UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.88, 0.5))
    aba.BackgroundColor3 = Color3.fromRGB(87, 54, 28)
    local fecho = Instance.new("Frame")
    fecho.Name = "Fecho"
    fecho.AnchorPoint = Vector2.new(0.5, 0.5)
    fecho.Position = UDim2.fromScale(0.5, 0.6)
    fecho.Size = UDim2.fromOffset(10, 10)
    fecho.Rotation = 45
    fecho.BackgroundColor3 = Tema.Destaque
    fecho.BorderSizePixel = 0
    fecho.Parent = corpo
end

return Tema

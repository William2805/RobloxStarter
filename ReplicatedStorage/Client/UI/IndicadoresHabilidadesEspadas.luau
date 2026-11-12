--!strict

local Catalogo = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoHabilidadesEspadas)
local Visual = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoVisualHabilidades)

local Indicadores = {}

local function criarImagem(pai: Instance, nome: string): ImageLabel
    local imagem = Instance.new("ImageLabel")
    imagem.Name = nome
    imagem.BackgroundTransparency = 1
    imagem.Image = Visual.Card
    imagem.ImageRectOffset = Visual.RecorteOrigem
    imagem.ImageRectSize = Visual.RecorteTamanho
    imagem.Size = UDim2.fromOffset(176, 36)
    imagem.Parent = pai
    return imagem
end

function Indicadores.Atualizar(indicador: any, progresso: number, carga: number?)
    local revelado = math.clamp(progresso, 0, 1)
    indicador.Mascara.Position = UDim2.fromScale(revelado, 0)
    indicador.Mascara.Size = UDim2.fromScale(1 - revelado, 1)
    -- A imagem nao estica junto com a mascara: o recorte apenas revela a arte.
    indicador.Sombra.Position = UDim2.fromOffset(-176 * revelado, 0)
    indicador.Mascara.Visible = carga == nil and revelado < 1
    indicador.Iluminacao.ImageTransparency = if carga then 1 - math.clamp(carga, 0, 1) * 0.28 else 1
    local intensidade = if carga then 0.65 + math.clamp(carga, 0, 1) * 0.35 else 1
    indicador.Painel.ImageColor3 = Color3.new(intensidade, intensidade, intensidade)
    indicador.Texto.TextColor3 = Color3.fromRGB(235, 223, 201):Lerp(Color3.new(1, 1, 1), carga or 0)
    indicador.Texto.TextTransparency = if carga == nil and revelado < 1 then 0.35 else 0
end

function Indicadores.Criar(tela: ScreenGui): any
    local faixa = Instance.new("Frame")
    faixa.Name = "Indicadores"
    faixa.AnchorPoint = Vector2.one
    faixa.Position = UDim2.new(1, -16, 1, -20)
    faixa.Size = UDim2.fromOffset(176, 124)
    faixa.BackgroundTransparency = 1
    faixa.Visible = false
    faixa.Parent = tela

    local escala = Instance.new("UIScale")
    escala.Parent = faixa
    local indicadores = {}

    for indice, nome in { "OndaCortes", "CorteRapido", "CorteVendaval" } do
        local configuracao = Catalogo.StarterSword[nome]
        local painel = criarImagem(faixa, nome)
        painel.Position = UDim2.fromOffset(0, (indice - 1) * 44)

        local mascara = Instance.new("Frame")
        mascara.Name = "MascaraRecarga"
        mascara.BackgroundTransparency = 1
        mascara.ClipsDescendants = true
        mascara.Size = UDim2.fromScale(1, 1)
        mascara.Parent = painel

        local sombra = criarImagem(mascara, "ArteEscurecida")
        sombra.ImageColor3 = Color3.fromRGB(62, 62, 62)

        local iluminacao = criarImagem(painel, "IluminacaoCarga")
        iluminacao.ImageColor3 = Color3.new(1, 1, 1)
        iluminacao.ImageTransparency = 1

        local texto = Instance.new("TextLabel")
        texto.Name = "NomeTecla"
        texto.BackgroundTransparency = 1
        texto.Position = UDim2.fromOffset(10, 0)
        texto.Size = UDim2.new(1, -20, 1, 0)
        texto.Font = Enum.Font.GothamMedium
        texto.TextSize = 12
        texto.TextColor3 = Color3.fromRGB(235, 223, 201)
        texto.TextXAlignment = Enum.TextXAlignment.Left
        texto.Text = configuracao.Tecla .. "   " .. configuracao.Nome
        texto.Parent = painel

        local botao = Instance.new("TextButton")
        botao.Name = "Usar"
        botao.BackgroundTransparency = 1
        botao.Text = ""
        botao.Position = UDim2.fromOffset(0, -4)
        botao.Size = UDim2.fromOffset(176, 44)
        botao.Parent = painel

        local indicador = {
            Painel = painel,
            Botao = botao,
            Texto = texto,
            Mascara = mascara,
            Sombra = sombra,
            Iluminacao = iluminacao,
        }
        indicadores[nome] = indicador
        Indicadores.Atualizar(indicador, 1)
    end
    return { Faixa = faixa, Escala = escala, Indicadores = indicadores }
end

return Indicadores

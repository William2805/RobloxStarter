--!strict

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Descarte = game:GetService("Debris")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDiagnostico)
local Geometria = require(Armazenamento.Shared.Combat.GeometriaDiagnostico)

local Visualizador = {}
local ultimosContatos: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

function Visualizador.EstaHabilitado(): boolean
    return Ciclo:IsStudio() and Configuracao.ExibirHitboxes
end

local function criarGrupo(jogador: Player, nome: string): Folder?
    if not Visualizador.EstaHabilitado() or jogador.Parent ~= Jogadores then
        return nil
    end
    local grupo = Instance.new("Folder")
    grupo.Name = "DiagnosticoAcerto_" .. nome
    grupo.Parent = Mundo
    Descarte:AddItem(grupo, Configuracao.Duracao)
    return grupo
end

local function criarParte(
    grupo: Folder,
    quadro: CFrame,
    tamanho: Vector3,
    transparencia: number
): Part
    local parte = Instance.new("Part")
    parte.Name = "ReferenciaAcerto"
    parte.Anchored = true
    parte.CanCollide = false
    parte.CanTouch = false
    parte.CanQuery = false
    parte.CastShadow = false
    parte.Material = Enum.Material.Neon
    parte.Color = Color3.fromRGB(255, 35, 35)
    parte.Transparency = transparencia
    parte.Size = tamanho
    parte.CFrame = quadro
    parte.Parent = grupo
    return parte
end

local function desenharLinha(grupo: Folder, inicio: Vector3, fim: Vector3)
    local distancia = (fim - inicio).Magnitude
    if distancia < 0.001 then
        return
    end
    criarParte(
        grupo,
        Geometria.ObterQuadro((inicio + fim) / 2, fim - inicio),
        Vector3.new(0.035, 0.035, distancia),
        0
    )
end

local function identificar(parte: Part, texto: string)
    local placa = Instance.new("BillboardGui")
    placa.Name = "LegendaDiagnostico"
    placa.Size = UDim2.fromOffset(320, 48)
    placa.StudsOffsetWorldSpace = Vector3.new(0, parte.Size.Y / 2 + 0.5, 0)
    placa.AlwaysOnTop = true
    placa.Parent = parte
    local legenda = Instance.new("TextLabel")
    legenda.Size = UDim2.fromScale(1, 1)
    legenda.BackgroundTransparency = 1
    legenda.TextColor3 = Color3.fromRGB(255, 100, 100)
    legenda.TextStrokeTransparency = 0
    legenda.TextSize = 14
    legenda.TextWrapped = true
    legenda.Text = texto
    legenda.Parent = placa
end

function Visualizador.ExibirCone(
    jogador: Player,
    origem: Vector3,
    direcao: Vector3,
    alcance: number,
    minimo: number,
    nome: string
)
    local grupo = criarGrupo(jogador, nome)
    if not grupo then
        return
    end
    local quadro, tamanho = Geometria.ObterCaixa(origem, direcao, alcance, minimo)
    local caixa = criarParte(grupo, quadro, tamanho, 0.94)
    identificar(
        caixa,
        nome
            .. " • caixa de referência\nContorno: alcance/ângulo; obstáculos e estados também validam o acerto"
    )
    local base = Geometria.ObterQuadro(origem, direcao)
    local angulo = math.acos(math.clamp(minimo, -1, 1))
    local segmentos = Configuracao.Segmentos
    for indice = 0, segmentos - 1 do
        desenharLinha(
            grupo,
            Geometria.ObterPonto(base, alcance, angulo, indice * 2 * math.pi / segmentos),
            Geometria.ObterPonto(base, alcance, angulo, (indice + 1) * 2 * math.pi / segmentos)
        )
    end
    for meridiano = 0, 3 do
        local giro = meridiano * math.pi / 2
        desenharLinha(grupo, origem, Geometria.ObterPonto(base, alcance, angulo, giro))
        for indice = 0, 11 do
            desenharLinha(
                grupo,
                Geometria.ObterPonto(base, alcance, angulo * indice / 12, giro),
                Geometria.ObterPonto(base, alcance, angulo * (indice + 1) / 12, giro)
            )
        end
    end
end

function Visualizador.ExibirContato(
    jogador: Player,
    raiz: Vector3,
    origem: Vector3,
    destino: Vector3,
    frente: Vector3
)
    if not Visualizador.EstaHabilitado() then
        return
    end
    local agora = os.clock()
    if agora - (ultimosContatos[jogador] or -math.huge) < Configuracao.IntervaloContato then
        return
    end
    ultimosContatos[jogador] = agora
    local deslocamento = destino - origem
    local distancia = deslocamento.Magnitude
    local direcao = if distancia > 0.001 then deslocamento.Unit else frente
    Visualizador.ExibirCone(
        jogador,
        raiz,
        direcao,
        math.max(6, distancia + 4),
        -0.2,
        "Candidatos do dash"
    )
    local grupo = criarGrupo(jogador, "ContatoDash")
    if not grupo then
        return
    end
    local quadro = Geometria.ObterQuadro(origem, direcao)
    local caixa = criarParte(
        grupo,
        quadro * CFrame.new(0, 0, -distancia / 2),
        Vector3.new(8, 8, distancia + 8),
        0.96
    )
    identificar(
        caixa,
        "Contato do dash • caixa de referência\nAcerto: interseção do contorno com os candidatos do dash"
    )
    -- Capsula de raio 4: distancia do alvo ao segmento, conforme ObterAlvoContato.
    for meridiano = 0, 3 do
        local giro = meridiano * math.pi / 2
        local radial = quadro.RightVector * math.cos(giro) + quadro.UpVector * math.sin(giro)
        desenharLinha(grupo, origem + radial * 4, destino + radial * 4)
        for indice = 0, 11 do
            local anterior = indice * math.pi / 24
            local proximo = (indice + 1) * math.pi / 24
            desenharLinha(
                grupo,
                origem + radial * (4 * math.cos(anterior)) - direcao * (4 * math.sin(anterior)),
                origem + radial * (4 * math.cos(proximo)) - direcao * (4 * math.sin(proximo))
            )
            desenharLinha(
                grupo,
                destino + radial * (4 * math.cos(anterior)) + direcao * (4 * math.sin(anterior)),
                destino + radial * (4 * math.cos(proximo)) + direcao * (4 * math.sin(proximo))
            )
        end
    end
end

return Visualizador

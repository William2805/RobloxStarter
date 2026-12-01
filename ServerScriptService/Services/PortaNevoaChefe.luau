--!strict

local Configuracao =
    require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoSalasChefe)
local Colecao = game:GetService("CollectionService")
local Jogadores = game:GetService("Players")

local Porta = {}

local ALTURA_ORIGEM_PISO = 6 -- Studs acima do quadro de onde sai o raycast para o piso.
local ALCANCE_PISO = 16
local ELEVACOES_LATERAIS = { 2, 6, 10 } -- Alturas (acima do piso) dos raycasts laterais.
local DESLOCAMENTOS_TETO = { -0.25, 0, 0.25 } -- Fração da largura para os raycasts ao teto.
-- Alcance vertical da medição do teto. Independente de AlcanceMedicao (24): com o teto da caverna
-- a 32 acima do piso o raio não o encontrava, a altura caía no fallback (14) e abria um vão no topo.
local ALCANCE_TETO = 64
local COR_FECHO = Color3.fromRGB(57, 66, 70)
local MAXIMO_REPETICOES = 8
local TRANSPARENCIA_IGNORADA = 0.95
local TRANSPARENCIA_MALHA_COM_FUMACA = 0.85
local AREA_REFERENCIA = 196 -- Abertura de referência (14x14) para escalar a taxa.
local TAXA_MAXIMA_PORTA = 90 -- Partículas/s somadas de todas as camadas de uma porta.

local function mediana(valores: { number }): number?
    if #valores == 0 then
        return nil
    end
    table.sort(valores)
    local meio = (#valores + 1) // 2
    if #valores % 2 == 1 then
        return valores[meio]
    end
    return (valores[meio] + valores[meio + 1]) / 2
end

local function ehPersonagem(peca: BasePart): boolean
    local modelo = peca:FindFirstAncestorOfClass("Model")
    return modelo ~= nil and modelo:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Raycast que pula personagens, partes invisíveis (colisores/gatilhos) e ignorados.
-- Não usa RespectCanCollide: paredes visuais sem colisão também delimitam a abertura.
local function lancar(
    origem: Vector3,
    direcao: Vector3,
    ignorar: { Instance }
): RaycastResult?
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = ignorar
    parametros.IgnoreWater = true
    parametros.RespectCanCollide = false
    local excluidos = table.clone(ignorar)
    for _ = 1, MAXIMO_REPETICOES do
        local resultado = workspace:Raycast(origem, direcao, parametros)
        if not resultado then
            return nil
        end
        local peca = resultado.Instance
        if peca.Transparency < TRANSPARENCIA_IGNORADA and not ehPersonagem(peca) then
            return resultado
        end
        table.insert(excluidos, peca)
        parametros.FilterDescendantsInstances = excluidos
    end
    return nil
end

-- Mede a abertura da porta no plano do quadro. Retorna (largura, altura) já com folga e
-- limitadas a Minimo/Maximo, a altura do piso relativa ao quadro (eixo UpVector) e a distância bruta
-- piso -> teto (nil se o teto não foi encontrado), que pode passar de Maximo.Y.
-- Sem medição confiável, usa TamanhoPorta e piso em 0 (comportamento anterior).
function Porta.MedirAbertura(quadro: CFrame, ignorar: { Instance }?): (Vector2, number, number?)
    -- Tolera uma config antiga (sem AberturaPorta) mantendo o tamanho fixo anterior.
    local config = Configuracao.AberturaPorta
        or {
            Minimo = Vector2.new(Configuracao.TamanhoPorta.X, Configuracao.TamanhoPorta.Y),
            Maximo = Vector2.new(Configuracao.TamanhoPorta.X, Configuracao.TamanhoPorta.Y),
            Folga = 0,
            AlcanceMedicao = 24,
        }
    local fallback = Vector2.new(Configuracao.TamanhoPorta.X, Configuracao.TamanhoPorta.Y)
    local filtro: { Instance } = if ignorar then table.clone(ignorar) else {}
    for _, jogador in Jogadores:GetPlayers() do
        if jogador.Character then
            table.insert(filtro, jogador.Character)
        end
    end

    local cima = quadro.UpVector
    local direita = quadro.RightVector
    local piso = lancar(
        quadro.Position + cima * ALTURA_ORIGEM_PISO,
        -cima * (ALTURA_ORIGEM_PISO + ALCANCE_PISO),
        filtro
    )
    if not piso or piso.Normal:Dot(cima) < 0.5 then
        return fallback, 0
    end
    local alturaPiso = (piso.Position - quadro.Position):Dot(cima)
    local centroPiso = piso.Position

    local larguras: { number } = {}
    for _, elevacao in ELEVACOES_LATERAIS do
        local origem = centroPiso + cima * elevacao
        local esquerda = lancar(origem, -direita * config.AlcanceMedicao, filtro)
        local lado = lancar(origem, direita * config.AlcanceMedicao, filtro)
        if esquerda and lado then
            table.insert(larguras, (esquerda.Position - lado.Position).Magnitude)
        end
    end
    local largura = mediana(larguras)

    local alturas: { number } = {}
    local base = centroPiso + cima * ELEVACOES_LATERAIS[1]
    local metade = (largura or fallback.X) * 0.5
    for _, fracao in DESLOCAMENTOS_TETO do
        local origem = base + direita * (fracao * 2 * metade)
        local teto = lancar(origem, cima * ALCANCE_TETO, filtro)
        if teto then
            table.insert(alturas, (teto.Position - centroPiso):Dot(cima))
        end
    end
    local altura = mediana(alturas)

    local medida = Vector2.new(
        if largura then largura + 2 * config.Folga else fallback.X,
        if altura then altura + config.Folga else fallback.Y
    )
    return Vector2.new(
        math.clamp(medida.X, config.Minimo.X, config.Maximo.X),
        math.clamp(medida.Y, config.Minimo.Y, config.Maximo.Y)
    ),
        alturaPiso,
        altura
end

-- Fumaça volumétrica (flipbook 8x8 do Blender) como ParticleEmitters sobre a abertura.
-- Custo: o servidor não conhece a câmera, então os emissores ficam sempre ligados com taxa moderada.
-- Rate = área/196 × Taxa por camada, e o total por porta é limitado a TAXA_MAXIMA_PORTA
-- (~20 portas × 40 = 800 partículas/s no pior caso; cada uma vive ~3,5 s).
-- Um Part invisível por camada (tamanho da abertura, sem colisão/consulta) é o volume do Shape = Box;
-- o emissor fica direto no Part porque Shape só é garantido com o Part como pai.
-- Retorna true se criou emissores (Fumaca.Imagem vazio => false, mantém só a malha).
function Porta.CriarFumaca(modelo: Model, barreira: BasePart, abertura: Vector2): boolean
    local fumaca = (Configuracao :: any).Fumaca
    if type(fumaca) ~= "table" or type(fumaca.Imagem) ~= "string" or fumaca.Imagem == "" then
        return false
    end
    local porFace = math.max(1, math.floor(fumaca.Camadas or 3))
    local camadas = porFace * 2 -- frente e verso: a tela é opaca e esconderia o que fica atrás.
    local queda = fumaca.Queda or {}
    local faixaTopo: number = queda.FaixaTopo or 2
    local gravidade: number = queda.Gravidade or 2.5
    local afastamento: number = queda.AfastamentoFace or 0.4
    local passoCamada: number = queda.PassoCamada or 0.5
    local espessura = Configuracao.TamanhoPorta.Z
    local area = abertura.X * abertura.Y
    local taxa = math.min(area / AREA_REFERENCIA * fumaca.Taxa, TAXA_MAXIMA_PORTA / camadas)
    local vida: NumberRange = fumaca.Vida
    local tamanho: NumberRange = fumaca.Tamanho
    local medio = (tamanho.Min + tamanho.Max) / 2
    local envelope = (tamanho.Max - tamanho.Min) / 2
    local base: number = fumaca.Transparencia
    -- Velocidade inicial para percorrer a altura da abertura na vida média (descontando a gravidade).
    local vidaMedia = (vida.Min + vida.Max) / 2
    local velocidadeQueda =
        math.max(0.5, (abertura.Y - 0.5 * gravidade * vidaMedia * vidaMedia) / vidaMedia)
    for indice = 1, camadas do
        local face = if indice <= porFace then 1 else -1
        local nivel = (indice - 1) % porFace
        local z = face * (espessura / 2 + afastamento + nivel * passoCamada)
        local volume = Instance.new("Part")
        volume.Name = "VolumeFumaca" .. indice
        volume.Size = Vector3.new(abertura.X, faixaTopo, 0.2)
        volume.CFrame = barreira.CFrame * CFrame.new(0, abertura.Y / 2 - faixaTopo / 2, z)
        volume.Anchored = true
        volume.CanCollide = false
        volume.CanQuery = false
        volume.CanTouch = false
        volume.CastShadow = false
        volume.Transparency = 1
        volume.Parent = modelo

        local emissor = Instance.new("ParticleEmitter")
        emissor.Name = "Fumaca" .. indice
        emissor.Texture = fumaca.Imagem
        emissor.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
        emissor.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
        emissor.FlipbookFramerate = NumberRange.new(64 / vida.Max, 64 / vida.Min)
        emissor.Color = ColorSequence.new(fumaca.Cor)
        emissor.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, medio, envelope),
            NumberSequenceKeypoint.new(1, medio * 1.3, envelope * 1.3),
        })
        emissor.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.2, base),
            NumberSequenceKeypoint.new(0.7, base),
            NumberSequenceKeypoint.new(1, 1),
        })
        emissor.Lifetime = vida
        emissor.Rate = taxa
        emissor.Speed = NumberRange.new(velocidadeQueda * 0.8, velocidadeQueda * 1.2)
        emissor.SpreadAngle = Vector2.new(6, 6)
        emissor.Rotation = NumberRange.new(0, 360)
        emissor.RotSpeed = fumaca.Rotacao
        emissor.LightEmission = 0.15
        emissor.LightInfluence = 0.6
        emissor.Drag = 0
        emissor.Acceleration = -barreira.CFrame.UpVector * gravidade
        emissor.ZOffset = 1
        emissor.LockedToPart = false
        emissor.Shape = Enum.ParticleEmitterShape.Box
        emissor.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
        emissor.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
        emissor.EmissionDirection = Enum.NormalId.Bottom -- escorre de cima para baixo
        emissor.Enabled = true
        emissor.Parent = volume
    end
    return true
end

local EXTENSAO_FECHO_SEM_TETO = 24
local ALCANCE_LIMITE_SUPERIOR = 200
local MARGEM_SOLO_EXTERIOR = 0.5

-- Altura (eixo UpVector do quadro) até a qual o FechoTopo pode subir quando não há teto medido:
-- min(topo + 24, solo exterior - 0,5, primeiro obstáculo acima do topo). nil se não houver espaço.
function Porta.MedirLimiteSuperior(quadro: CFrame, alturaTopo: number, ignorar: { Instance }?): number?
    local filtro: { Instance } = if ignorar then table.clone(ignorar) else {}
    for _, jogador in Jogadores:GetPlayers() do
        if jogador.Character then
            table.insert(filtro, jogador.Character)
        end
    end
    local cima = quadro.UpVector
    local origemTopo = quadro.Position + cima * alturaTopo
    local limite = alturaTopo + EXTENSAO_FECHO_SEM_TETO
    -- Primeiro obstáculo acima do topo da barreira.
    local obstaculo = lancar(origemTopo, cima * ALCANCE_LIMITE_SUPERIOR, filtro)
    if obstaculo then
        limite = math.min(limite, (obstaculo.Position - quadro.Position):Dot(cima))
    end
    -- Solo exterior: superfície mais alta, medida de cima para baixo.
    local solo = lancar(
        quadro.Position + cima * (alturaTopo + ALCANCE_LIMITE_SUPERIOR),
        -cima * ALCANCE_LIMITE_SUPERIOR,
        filtro
    )
    if solo then
        limite = math.min(limite, (solo.Position - quadro.Position):Dot(cima) - MARGEM_SOLO_EXTERIOR)
    end
    if limite <= alturaTopo then
        return nil
    end
    return limite
end

function Porta.Criar(
    pai: Instance,
    quadro: CFrame,
    modeloNevoa: MeshPart,
    ignorar: { Instance }?
): (Model, ProximityPrompt, BasePart)
    local abertura, alturaPiso, alturaTeto = Porta.MedirAbertura(quadro, ignorar)
    local espessura = Configuracao.TamanhoPorta.Z
    local modelo = Instance.new("Model")
    modelo.Name = "PortaNevoaChefe"
    modelo.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
    local barreira = Instance.new("Part")
    barreira.Name = "Barreira"
    barreira.Size = Vector3.new(abertura.X, abertura.Y, espessura)
    barreira.CFrame = quadro * CFrame.new(0, alturaPiso + abertura.Y / 2, 0)
    barreira.Anchored = true
    -- Tela branca sólida; a fumaça do Blender faz o trabalho visual da névoa.
    barreira.Color = (Configuracao :: any).CorTela or Color3.fromRGB(245, 246, 248)
    barreira.Material = Enum.Material.SmoothPlastic
    barreira.Transparency = 0
    barreira.CanQuery = false
    barreira.CanTouch = false
    barreira.CastShadow = false
    barreira:SetAttribute("LarguraAbertura", abertura.X)
    barreira:SetAttribute("AlturaAbertura", abertura.Y)
    barreira.Parent = modelo
    -- Teto acima do limite de altura da névoa (Maximo.Y): fecha o vão acima da barreira, com colisão.
    -- Sem teto medido (vão aberto até o solo exterior): fecha até min(barreira + 24, solo - 0,5,
    -- primeiro obstáculo acima).
    local alturaFecho: number? = nil
    if alturaTeto and alturaTeto > abertura.Y + 0.25 then
        alturaFecho = (alturaTeto - abertura.Y) + 0.35 -- 0,1 dentro da barreira e 0,25 dentro do teto.
    elseif not alturaTeto then
        local limite = Porta.MedirLimiteSuperior(quadro, alturaPiso + abertura.Y, ignorar)
        if limite and limite > alturaPiso + abertura.Y + 0.25 then
            alturaFecho = limite - (alturaPiso + abertura.Y) + 0.1
        end
    end
    if alturaFecho then
        local altura: number = alturaFecho
        local fecho = Instance.new("Part")
        fecho.Name = "FechoTopo"
        fecho.Size = Vector3.new(abertura.X, altura, espessura)
        fecho.CFrame = quadro * CFrame.new(0, alturaPiso + abertura.Y - 0.1 + altura / 2, 0)
        fecho.Anchored = true
        fecho.CanCollide = true
        fecho.CanTouch = false
        fecho.CanQuery = false
        fecho.Material = Enum.Material.Rock
        fecho.Color = COR_FECHO
        fecho.Parent = modelo
    end
    local apoio = Instance.new("Attachment")
    apoio.Name = "InteracaoNevoa"
    apoio.Position = Vector3.new(0, -abertura.Y / 2 + 4, 2) -- 4 studs acima do piso.
    apoio.Parent = barreira
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "InteragirNevoa"
    prompt.ActionText = "Entrar"
    prompt.ObjectText = "Sala do chefe"
    prompt.HoldDuration = Configuracao.DuracaoInteracao
    prompt.MaxActivationDistance = Configuracao.AlcanceInteracao
    prompt.RequiresLineOfSight = false
    prompt.Parent = apoio
    local comEmissores = Porta.CriarFumaca(modelo, barreira, abertura)
    for indice = 1, 3 do
        local camada = modeloNevoa:Clone()
        camada.Name = "CamadaNevoa" .. indice
        camada.Size = Vector3.new(abertura.X, abertura.Y, 1.2)
        camada.CFrame = barreira.CFrame * CFrame.new(0, 0, (indice - 2) * 0.65)
        camada.Anchored = true
        camada.CanCollide = false
        camada.CanTouch = false
        camada.CanQuery = false
        camada.CastShadow = false
        -- Com emissores a malha vira apenas uma base sutil.
        camada.Transparency = if comEmissores then TRANSPARENCIA_MALHA_COM_FUMACA else 0.65
        camada.Color = Color3.fromRGB(210, 214, 218)
        camada:SetAttribute("IndiceNevoa", indice)
        camada.Parent = modelo
    end
    modelo.PrimaryPart = barreira
    modelo.Parent = pai
    Colecao:AddTag(modelo, "PortaNevoaChefe")
    return modelo, prompt, barreira
end

return Porta
 
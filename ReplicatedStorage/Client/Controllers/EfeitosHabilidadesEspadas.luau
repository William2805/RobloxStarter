--!strict

local Ciclo = game:GetService("RunService")
local Animacoes = game:GetService("TweenService")
local Detritos = game:GetService("Debris")

local Originais = require(script.Parent.EfeitosOriginaisEspada)
local Catalogo = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoHabilidadesEspadas)

local Efeitos = {}
local registros: { [Model]: any } = {}
local ultimos: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function limpar(modelo: Model)
    local registro = registros[modelo]
    if not registro then
        return
    end
    registros[modelo] = nil
    Originais.Restaurar(registro.Estados or {})
    for _, objeto in registro.Objetos do
        objeto:Destroy()
    end
    if registro.Destaque and registro.Destaque.Parent then
        registro.Destaque.FillTransparency = registro.Preenchimento
        registro.Destaque.OutlineTransparency = registro.Contorno
        registro.Destaque.FillColor = registro.Cor
        registro.Destaque.OutlineColor = registro.CorContorno
    end
end

-- Flash branco de carga maxima: sobe em 0,04 s e decai em 0,2 s (Highlight + luz).
local function dispararFlash(registro: any)
    local brilho: Highlight = registro.Brilho
    local luz: PointLight = registro.Luz
    brilho.FillTransparency = 0.6
    brilho.OutlineTransparency = 0.6
    brilho.Enabled = true
    luz.Brightness = 2
    local subida = TweenInfo.new(0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local descida = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    local alvoSubida = { FillTransparency = 0, OutlineTransparency = 0 }
    local alvoDescida = { FillTransparency = 1, OutlineTransparency = 1 }
    local subir = Animacoes:Create(brilho, subida, alvoSubida)
    local descer = Animacoes:Create(brilho, descida, alvoDescida)
    local luzSobe = Animacoes:Create(luz, subida, { Brightness = 8 })
    local luzDesce = Animacoes:Create(luz, descida, { Brightness = 0 })
    subir.Completed:Once(function()
        descer:Play()
        luzDesce:Play()
    end)
    descer.Completed:Once(function()
        brilho.Enabled = false
    end)
    subir:Play()
    luzSobe:Play()
end

local function criarArco(quadro: CFrame, largura: number, altura: number, duracao: number?): Model
    local modelo = Instance.new("Model")
    modelo.Name = "CorteVentoLocal"
    for indice = 1, 12 do
        local angulo = math.rad(-120 + (indice - 1) * 20)
        local seguinte = angulo + math.rad(20)
        local inicio = Vector3.new(math.cos(angulo) * largura / 2, math.sin(angulo) * altura / 2, 0)
        local fim =
            Vector3.new(math.cos(seguinte) * largura / 2, math.sin(seguinte) * altura / 2, 0)
        local parte = Instance.new("Part")
        parte.Name = "SegmentoVento"
        parte.Size = Vector3.new(0.13, 0.18, (fim - inicio).Magnitude + 0.08)
        parte.CFrame = quadro * CFrame.lookAt((inicio + fim) / 2, fim)
        parte.Color = Color3.fromRGB(232, 242, 247)
        parte.Material = Enum.Material.Neon
        parte.Anchored = true
        parte.CanCollide = false
        parte.CanTouch = false
        parte.CanQuery = false
        parte.CastShadow = false
        parte.Parent = modelo
        if duracao then
            Animacoes:Create(parte, TweenInfo.new(duracao), { Transparency = 1 }):Play()
        end
    end
    modelo:PivotTo(quadro)
    modelo.Parent = workspace
    if duracao then
        Detritos:AddItem(modelo, duracao)
    end
    return modelo
end

local function criarVendaval(quadro: CFrame): Model
    local onda = Instance.new("Model")
    onda.Name = "CorteVendavalLocal"
    local kit = game.ReplicatedStorage:FindFirstChild("EfeitosCombateKit")
    for _, nome in { "LaminaVendaval", "RastroVendaval" } do
        local fonte = kit and kit:FindFirstChild(nome)
        if not fonte or not fonte:IsA("BasePart") then
            continue
        end
        local parte = fonte:Clone()
        parte.CFrame = quadro
        parte.Parent = onda
        for _, objeto in parte:GetDescendants() do
            if objeto:IsA("ParticleEmitter") then
                objeto.Color = ColorSequence.new(Color3.fromRGB(240, 247, 250))
                objeto.LightEmission = 0.65
                objeto.Enabled = true
                objeto.EmissionDirection = Enum.NormalId.Front
                objeto.SpreadAngle = Vector2.zero
                objeto.LockedToPart = nome == "LaminaVendaval"
                objeto.Rotation = NumberRange.new(-20)
                objeto.Transparency = if nome == "LaminaVendaval"
                    then NumberSequence.new(0.15, 1)
                    else NumberSequence.new(0.7, 1)
                objeto.Rate = if nome == "LaminaVendaval" then 18 else 5
                objeto.Speed = if nome == "LaminaVendaval"
                    then NumberRange.new(0.01)
                    else NumberRange.new(1, 3)
                objeto.Lifetime = NumberRange.new(0.12, 0.2)
                objeto:Emit(if nome == "LaminaVendaval" then 2 else 1)
            end
        end
    end
    onda.WorldPivot = quadro
    onda.Parent = workspace
    return onda
end

function Efeitos.Golpe(personagem: Model)
    if personagem:GetAttribute("HabilidadeEspadaAtiva") then
        return
    end
    local ferramenta = personagem:FindFirstChildOfClass("Tool")
    if not ferramenta or ferramenta:GetAttribute("WeaponId") ~= "StarterSword" then
        return
    end
    limpar(personagem)
    local estados = Originais.Guardar(ferramenta)
    local registro = { Objetos = {}, Estados = estados }
    registros[personagem] = registro
    Originais.Intensificar(estados, 1)
    task.delay(0.3, function()
        if registros[personagem] == registro then
            limpar(personagem)
        end
    end)
end

type DadosOnda = { Modelo: Model, Quadro: CFrame, Direcao: Vector3, Inicio: number }

local ondas: { [number]: DadosOnda } = {}
local conexaoOndas: RBXScriptConnection? = nil

-- Um unico RenderStepped move todas as ondas; conecta com ondas ativas e desconecta ao esvaziar.
local function iniciarLoopOndas()
    if conexaoOndas then
        return
    end
    conexaoOndas = Ciclo.RenderStepped:Connect(function()
        local config = Catalogo.StarterSword.CorteVendaval
        local agora = workspace:GetServerTimeNow()
        for identificador, dadosOnda in ondas do
            local onda = dadosOnda.Modelo
            local distancia = (agora - dadosOnda.Inicio) * config.Velocidade
            if not onda.Parent or distancia >= config.Alcance then
                onda:Destroy()
                ondas[identificador] = nil
            else
                onda:PivotTo(dadosOnda.Quadro + dadosOnda.Direcao * math.max(0, distancia))
            end
        end
        if next(ondas) == nil and conexaoOndas then
            conexaoOndas:Disconnect()
            conexaoOndas = nil
        end
    end)
end

function Efeitos.Receber(dados: any)
    local personagem = dados.Personagem
    if typeof(personagem) ~= "Instance" or not personagem:IsA("Model") then
        return
    end
    local identificador = dados.Identificador
    if type(identificador) ~= "number" then
        return
    end
    if dados.Fase == "FimVendaval" then
        local dadosOnda = ondas[identificador]
        if dadosOnda then
            dadosOnda.Modelo:Destroy()
            ondas[identificador] = nil
        end
        return
    end
    if identificador < (ultimos[personagem] or 0) then
        return
    end
    ultimos[personagem] = identificador
    if dados.Fase == "Vendaval" then
        local origem, direcao = dados.Dados.Origem, dados.Dados.Direcao
        local quadro = CFrame.lookAt(origem, origem + direcao)
        local anterior = ondas[identificador]
        if anterior then
            anterior.Modelo:Destroy()
        end
        ondas[identificador] = {
            Modelo = criarVendaval(quadro),
            Quadro = quadro,
            Direcao = direcao,
            Inicio = dados.Inicio,
        }
        iniciarLoopOndas()
        return
    end
    if dados.Fase == "Corte" then
        local alvo = dados.Dados.Alvo
        local raiz = alvo and alvo:FindFirstChild("HumanoidRootPart")
        if raiz then
            criarArco(
                raiz.CFrame * CFrame.Angles(0, 0, math.rad(dados.Dados.Indice * 65)),
                4,
                3,
                0.22
            )
        end
        return
    end
    limpar(personagem)
    if dados.Fase == "Avanco" or dados.Fase == "Sequencia" or dados.Fase == "Preparacao" then
        local ferramenta = personagem:FindFirstChildOfClass("Tool")
        if ferramenta then
            local estados = Originais.Guardar(ferramenta)
            Originais.Intensificar(estados, 1)
            registros[personagem] = { Objetos = {}, Estados = estados }
        end
        return
    end
    if dados.Fase ~= "Carga" then
        return
    end
    local ferramenta = personagem:FindFirstChildOfClass("Tool")
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    if not ferramenta or not raiz then
        return
    end
    local brilho = Instance.new("Highlight")
    brilho.Name = "CargaMaximaEspada"
    brilho.Adornee = personagem
    brilho.FillColor = Color3.new(1, 1, 1)
    brilho.FillTransparency = 0.88
    brilho.OutlineTransparency = 0.9
    brilho.DepthMode = Enum.HighlightDepthMode.Occluded
    brilho.Enabled = false
    brilho.Parent = personagem
    local luz = Instance.new("PointLight")
    luz.Name = "LuzCargaEspada"
    luz.Range = 7
    luz.Brightness = 0
    luz.Color = Color3.new(1, 1, 1)
    luz.Parent = ferramenta:FindFirstChild("Handle") or raiz
    local destaque = ferramenta:FindFirstChild("SwordHighlight", true)
    local registro = {
        Inicio = dados.Inicio,
        Estados = Originais.Guardar(ferramenta),
        Objetos = { brilho, luz },
        Brilho = brilho,
        Luz = luz,
        Destaque = if destaque and destaque:IsA("Highlight") then destaque else nil,
    }
    if registro.Destaque then
        registro.Preenchimento = registro.Destaque.FillTransparency
        registro.Contorno = registro.Destaque.OutlineTransparency
        registro.Cor = registro.Destaque.FillColor
        registro.CorContorno = registro.Destaque.OutlineColor
    end
    registros[personagem] = registro
end

local conexaoRegistros: RBXScriptConnection? = Ciclo.RenderStepped:Connect(function()
    for personagem, registro in registros do
        if not personagem.Parent or not personagem:FindFirstChildOfClass("Tool") then
            limpar(personagem)
            continue
        end
        if not registro.Brilho then
            continue
        end
        local progresso = math.clamp((workspace:GetServerTimeNow() - registro.Inicio)
                / Catalogo.StarterSword.CorteRapido.TempoCarga,
            0,
            1
        )
        Originais.Intensificar(registro.Estados, progresso)
        if progresso >= 1 and not registro.Flash then
            registro.Flash = true -- uma vez por carga
            dispararFlash(registro)
        end
        if not registro.Flash then
            registro.Luz.Brightness = progresso * 2
        end
        if registro.Destaque and registro.Destaque.Parent then
            registro.Destaque.FillTransparency = registro.Preenchimento
                + (0.3 - registro.Preenchimento) * progresso
            registro.Destaque.OutlineTransparency = registro.Contorno * (1 - progresso)
            registro.Destaque.FillColor = registro.Cor:Lerp(Color3.new(1, 1, 1), progresso)
            registro.Destaque.OutlineColor =
                registro.CorContorno:Lerp(Color3.new(1, 1, 1), progresso)
        end
    end
end)

-- Desliga todos os loops de frame e remove as ondas ativas.
function Efeitos.Parar()
    if conexaoRegistros then
        conexaoRegistros:Disconnect()
        conexaoRegistros = nil
    end
    if conexaoOndas then
        conexaoOndas:Disconnect()
        conexaoOndas = nil
    end
    for identificador, dadosOnda in ondas do
        dadosOnda.Modelo:Destroy()
        ondas[identificador] = nil
    end
end

return Efeitos

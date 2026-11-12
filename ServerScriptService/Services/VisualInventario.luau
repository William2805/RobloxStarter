--!strict

local Animacoes = game:GetService("TweenService")
local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoInventario)
local Montagem = require(script.Parent.MontagemArmasService)

local Visual = {}
local posicaoTampa = CFrame.new(0, 0.555, 0.4025)

local function criarVinculo(origem: BasePart, destino: BasePart)
    local vinculo = Instance.new("WeldConstraint")
    vinculo.Part0 = origem
    vinculo.Part1 = destino
    vinculo.Parent = destino
end

function Visual.Criar(personagem: Model): any
    local origem = game.ReplicatedStorage:FindFirstChild("MochilaInventario")
    assert(origem and origem:IsA("Model"), "Modelo da mochila indisponível")
    assert(origem:GetAttribute("PreparadaInventario"), "Modelo da mochila não foi preparado")

    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
    assert(humanoide and raiz, "Personagem incompleto")

    local modelo = origem:Clone()
    modelo.Name = "MochilaInventarioAtiva"
    modelo:PivotTo(CFrame.identity)

    local centro = Instance.new("Part")
    centro.Name = "RaizMochila"
    centro.Size = Vector3.one * 0.1
    centro.Transparency = 1
    centro.CFrame = CFrame.identity
    centro.Parent = modelo

    local tampa = centro:Clone()
    tampa.Name = "PivoTampa"
    tampa.CFrame = posicaoTampa
    tampa.Parent = modelo

    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("BasePart") then
            objeto.Anchored = false
            objeto.CanCollide = false
            objeto.CanTouch = false
            objeto.CanQuery = false
            objeto.Massless = true

            if objeto ~= centro and objeto ~= tampa then
                local parteTampa = false
                local ancestral: Instance? = objeto
                while ancestral and ancestral ~= modelo do
                    if ancestral.Name:find("Tampa") then
                        parteTampa = true
                    end
                    ancestral = ancestral.Parent
                end
                criarVinculo(if parteTampa then tampa else centro, objeto)
            end
        end
    end

    local articulacao = Instance.new("Motor6D")
    articulacao.Name = "ArticulacaoTampa"
    articulacao.Part0 = centro
    articulacao.Part1 = tampa
    articulacao.C0 = tampa.CFrame
    articulacao.Parent = centro

    modelo.PrimaryPart = centro
    modelo:PivotTo(raiz.CFrame * CFrame.new(0.5, -0.3, 0.9))
    modelo.Parent = personagem

    local suporte = Instance.new("Motor6D")
    suporte.Name = "SuporteMochila"
    suporte.Part0 = raiz
    suporte.Part1 = centro
    suporte.C0 = CFrame.new(0.5, -0.3, 0.9)
    suporte.Parent = centro

    return {
        Modelo = modelo,
        Suporte = suporte,
        Tampa = articulacao,
        Humanoide = humanoide,
        Trilha = nil,
        Animacoes = {},
        Conexoes = {},
        Espada = nil,
        Destruido = false,
    }
end

function Visual.Reproduzir(visual: any, nome: string, repeticao: boolean)
    if visual.Destruido then
        return
    end
    if visual.Trilha then
        local anterior = visual.Trilha
        anterior:Stop(0.15)
        task.delay(0.2, function()
            anterior:Destroy()
        end)
    end
    for _, conexao in visual.Conexoes do
        conexao:Disconnect()
    end
    table.clear(visual.Conexoes)

    local identificador = (Configuracao.Animacoes :: any)[nome]
    assert(identificador and identificador ~= "", "Animação do inventário indisponível")
    local animador = visual.Humanoide:FindFirstChildOfClass("Animator")
    assert(animador, "Animator ausente")
    local animacao = Instance.new("Animation")
    animacao.AnimationId = identificador
    local trilha = animador:LoadAnimation(animacao)
    animacao:Destroy()
    trilha.Priority = Enum.AnimationPriority.Action4
    trilha.Looped = repeticao
    visual.Trilha = trilha

    if nome == "AbrirMochila" then
        table.insert(
            visual.Conexoes,
            trilha:GetMarkerReachedSignal("Apoiar"):Connect(function()
                Visual.MoverMochila(visual, false)
            end)
        )
        table.insert(
            visual.Conexoes,
            trilha:GetMarkerReachedSignal("Abrir"):Connect(function()
                Visual.AbrirTampa(visual, true)
            end)
        )
    elseif nome == "GuardarMochila" then
        table.insert(
            visual.Conexoes,
            trilha:GetMarkerReachedSignal("Fechar"):Connect(function()
                Visual.AbrirTampa(visual, false)
            end)
        )
        table.insert(
            visual.Conexoes,
            trilha:GetMarkerReachedSignal("Recolher"):Connect(function()
                Visual.MoverMochila(visual, true)
            end)
        )
    end
    trilha:Play(0.15)
end

function Visual.MoverMochila(visual: any, recolher: boolean)
    if visual.Destruido then
        return
    end
    local posicao = if recolher then CFrame.new(0.5, -0.3, 0.9) else CFrame.new(0, -2.3, -1.8)
    local animacao = Animacoes:Create(visual.Suporte, TweenInfo.new(0.3), { C0 = posicao })
    table.insert(visual.Animacoes, animacao)
    animacao:Play()
end

function Visual.AbrirTampa(visual: any, abrir: boolean)
    if visual.Destruido then
        return
    end
    local posicao = posicaoTampa * CFrame.Angles(if abrir then math.rad(110) else 0, 0, 0)
    local animacao = Animacoes:Create(visual.Tampa, TweenInfo.new(0.2), { C0 = posicao })
    table.insert(visual.Animacoes, animacao)
    animacao:Play()
end

function Visual.Demonstrar(visual: any, personagem: Model, identificador: string?)
    if visual.Espada then
        visual.Espada:Destroy()
        visual.Espada = nil
    end
    if not identificador then
        Visual.Reproduzir(visual, "ProcurarMochila", true)
        return
    end

    local definicao =
        require(game.ReplicatedStorage.Shared.Definitions.WeaponDefinitions).ObterPorId(
            identificador
        )
    local previas = game.ReplicatedStorage:FindFirstChild("PreviasEspadas")
    local origem = previas and previas:FindFirstChild(identificador)
    local mao = personagem:FindFirstChild("Right Arm") :: BasePart
    assert(definicao and origem and origem:IsA("Model") and mao, "Espada indisponível")

    local ferramenta = Montagem.MontarArma(definicao, origem, 0, Enum.HumanoidRigType.R6)
    local copia = Instance.new("Model")
    copia.Name = "EspadaDemonstracao"
    local cabo = ferramenta:FindFirstChild("Handle") :: BasePart
    local visualArma = ferramenta:FindFirstChild("Visual") :: Model
    assert(cabo and visualArma, "Espada sem geometria")
    local destino = mao.CFrame
        * CFrame.new(0, -1, 0)
        * CFrame.Angles(-math.pi / 2, 0, 0)
        * ferramenta.Grip:Inverse()
    visualArma:PivotTo(destino * cabo.CFrame:Inverse() * visualArma:GetPivot())
    cabo.CFrame = destino
    for _, objeto in ferramenta:GetChildren() do
        objeto.Parent = copia
    end
    ferramenta:Destroy()
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("BasePart") then
            objeto.Anchored = false
            objeto.CanCollide = false
            objeto.CanTouch = false
            objeto.CanQuery = false
            objeto.Massless = true
            criarVinculo(mao, objeto)
        end
    end
    copia.Parent = personagem
    visual.Espada = copia
    Visual.Reproduzir(visual, (Configuracao.PosesEspadas :: any)[identificador], true)
end

function Visual.Destruir(visual: any)
    if visual.Destruido then
        return
    end
    visual.Destruido = true
    for _, conexao in visual.Conexoes do
        conexao:Disconnect()
    end
    for _, animacao in visual.Animacoes do
        animacao:Cancel()
    end
    if visual.Trilha then
        visual.Trilha:Stop(0.1)
        visual.Trilha:Destroy()
    end
    if visual.Espada then
        visual.Espada:Destroy()
    end
    visual.Modelo:Destroy()
end

return Visual

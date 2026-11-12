--!strict

local Mundo = game:GetService("Workspace")
local Armazenamento = game:GetService("ServerStorage")
local Ciclo = game:GetService("RunService")

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)

local Servico = {}
local ativo = false
local geracao = 0
local combate: any = nil
local modelos: { [string]: Model } = {}
local conexoesPorNome: { [string]: { RBXScriptConnection } } = {}
local nomes = { "BonecoTreino", "BonecoCombo", "BonecoBloqueio" }
local deslocamentos = { BonecoTreino = 0, BonecoCombo = 12, BonecoBloqueio = 24 }
local titulos = {
    BonecoTreino = "Dummy de Combate",
    BonecoCombo = "Dummy de Combo",
    BonecoBloqueio = "Dummy de Bloqueio",
}
local pastaAtual: Instance? = nil
local opcoesAtuais: any = nil

local function obterPasta(): Instance
    if opcoesAtuais and opcoesAtuais.Pasta then
        return opcoesAtuais.Pasta
    end
    local pasta = Mundo:FindFirstChild("RUM_BonecosTreino")
    if not pasta then
        pasta = Instance.new("Folder")
        pasta.Name = "RUM_BonecosTreino"
        pasta.Parent = Mundo
    end
    return pasta
end

local function prepararModelo(nome: string): Model
    local origem = if opcoesAtuais and opcoesAtuais.Modelo
        then opcoesAtuais.Modelo
        else game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
    assert(origem and origem:IsA("Model"), "StarterCharacter R6 ausente")
    local modelo = origem:Clone()
    modelo.Name = nome
    for _, objeto in modelo:GetDescendants() do
        -- Remove somente scripts/Tools da copia: impede regeneracao e controles de jogador.
        if objeto:IsA("LuaSourceContainer") or objeto:IsA("Tool") then
            objeto:Destroy()
        elseif objeto:IsA("BasePart") then
            objeto.Anchored = false
        end
    end
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    local raiz = modelo:FindFirstChild("HumanoidRootPart")
    assert(
        humanoide and raiz and raiz:IsA("BasePart") and humanoide.RigType == Enum.HumanoidRigType.R6,
        "Rig R6 incompleto"
    )
    modelo.PrimaryPart = raiz
    humanoide.DisplayName = titulos[nome]
    humanoide.MaxHealth = 1000
    humanoide.Health = 1000
    humanoide.BreakJointsOnDeath = false
    humanoide.AutoRotate = true
    humanoide.PlatformStand = false
    humanoide.WalkSpeed = 16
    humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
    humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
    humanoide.HealthDisplayDistance = 80
    humanoide.NameDisplayDistance = 80
    if not humanoide:FindFirstChildOfClass("Animator") then
        Instance.new("Animator").Parent = humanoide
    end
    modelo:SetAttribute("BonecoTreino", true)
    modelo:SetAttribute("Ragdoll", false)
    modelo:SetAttribute("Atordoado", false)
    modelo:SetAttribute("Bloqueando", false)
    return modelo
end

local function obterQuadro(modelo: Model): CFrame
    if opcoesAtuais and opcoesAtuais.ObterQuadro then
        return opcoesAtuais.ObterQuadro(modelo)
    end
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { Mundo.RUM_MVP.SurfaceGround }
    parametros.RespectCanCollide = true
    local piso = Mundo:Raycast(Vector3.new(-55, 300, -65), Vector3.new(0, -1500, 0), parametros)
    assert(piso, "Piso do dummy nao encontrado")
    local raiz = modelo.PrimaryPart :: BasePart
    local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
    local perna = modelo:FindFirstChild("Left Leg") :: BasePart
    local posicao = piso.Position
        + Vector3.new(0, raiz.Size.Y / 2 + perna.Size.Y + humanoide.HipHeight, 0)
    return CFrame.lookAt(posicao, posicao + Vector3.new(-27, 0, -25))
end

local function limparModelo(nome: string)
    local conexoes = conexoesPorNome[nome] or {}
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    local modelo = modelos[nome]
    modelos[nome] = nil
    conexoesPorNome[nome] = nil
    if modelo then
        if combate then
            combate:LiberarBonecoTreino(modelo)
        end
        modelo:Destroy()
    end
end

local function criarModelo(nome: string): Model
    local modelo = prepararModelo(nome)
    modelo:PivotTo(obterQuadro(modelo) * CFrame.new(deslocamentos[nome], 0, 0))
    modelo.Parent = pastaAtual
    modelos[nome] = modelo
    return modelo
end

function Servico.Criar(nomeSolicitado: string?): Model?
    if not ativo then
        return nil
    end
    local nome = nomeSolicitado or "BonecoTreino"
    assert(deslocamentos[nome] ~= nil, "Tipo de boneco desconhecido")
    limparModelo(nome)
    local modelo = criarModelo(nome)
    local conexoes: { RBXScriptConnection } = {}
    conexoesPorNome[nome] = conexoes
    local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
    local raiz = modelo.PrimaryPart :: BasePart
    local geracaoAtual = geracao
    combate:RegistrarBonecoTreino(modelo)
    if raiz:IsDescendantOf(Mundo) and raiz:CanSetNetworkOwnership() then
        raiz:SetNetworkOwner(nil)
    end
    local repouso: AnimationTrack? = nil

    local function atualizarRepouso()
        if
            not Ciclo:IsRunning()
            or not modelo:IsDescendantOf(Mundo)
            or modelos[nome] ~= modelo
            or humanoide.Health <= 0
        then
            return
        end
        if
            modelo:GetAttribute("Ragdoll")
            or modelo:GetAttribute("Atordoado")
            or modelo:GetAttribute("Bloqueando")
        then
            if repouso then
                repouso:Stop(0.05)
            end
            return
        end
        if not repouso then
            local animacao = Instance.new("Animation")
            animacao.AnimationId = Configuracao.Movimento.idle.Id
            repouso = (humanoide:FindFirstChildOfClass("Animator") :: Animator):LoadAnimation(
                animacao
            )
            animacao:Destroy()
            repouso.Priority = Enum.AnimationPriority.Idle
            repouso.Looped = true
        end
        if not repouso.IsPlaying then
            repouso:Play(0.1)
        end
    end
    for _, atributo in { "Ragdoll", "Atordoado", "Bloqueando" } do
        table.insert(conexoes, modelo:GetAttributeChangedSignal(atributo):Connect(atualizarRepouso))
    end
    local morreu = false

    local function registrarMorte()
        if morreu or not ativo or modelos[nome] ~= modelo or geracao ~= geracaoAtual then
            return
        end
        morreu = true
        combate:LiberarBonecoTreino(modelo)
        task.delay(3, function()
            if ativo and geracao == geracaoAtual and modelos[nome] == modelo then
                Servico.Criar(nome)
            end
        end)
    end
    table.insert(conexoes, humanoide.Died:Connect(registrarMorte))
    table.insert(
        conexoes,
        humanoide.HealthChanged:Connect(function(vida)
            if vida <= 0 then
                registrarMorte()
            end
        end)
    )
    atualizarRepouso()
    local acumulado = 0
    table.insert(
        conexoes,
        Ciclo.Heartbeat:Connect(function(intervalo: number)
            if
                not Ciclo:IsRunning()
                or not ativo
                or geracao ~= geracaoAtual
                or modelos[nome] ~= modelo
                or humanoide.Health <= 0
            then
                return
            end
            acumulado += intervalo
            if acumulado < 0.1 then
                return
            end
            acumulado = 0
            if nome == "BonecoCombo" then
                combate:TentarAtaqueBoneco(modelo)
            elseif
                nome == "BonecoBloqueio"
                and not modelo:GetAttribute("Bloqueando")
                and not modelo:GetAttribute("Ragdoll")
                and not modelo:GetAttribute("Atordoado")
            then
                combate:DefinirBloqueio(modelo, false)
                combate:DefinirBloqueio(modelo, true)
            end
        end)
    )
    return modelo
end

function Servico.Inicializar(servicoCombate: any, opcoes: any?)
    Servico.Parar()
    combate = servicoCombate
    opcoesAtuais = opcoes
    pastaAtual = obterPasta()
    -- Substitui apenas a previa persistente deste boneco; nunca objetos de outros sistemas.
    for _, objeto in pastaAtual:GetChildren() do
        if
            objeto:IsA("Model")
            and deslocamentos[objeto.Name] ~= nil
            and objeto:GetAttribute("BonecoTreino") == true
        then
            objeto:Destroy()
        end
    end
    ativo = true
    for _, nome in nomes do
        Servico.Criar(nome)
    end
end

function Servico.ObterModelo(nome: string?): Model?
    return modelos[nome or "BonecoTreino"]
end

function Servico.Parar()
    ativo = false
    geracao += 1
    for _, nome in nomes do
        limparModelo(nome)
    end
    combate = nil
    opcoesAtuais = nil
    pastaAtual = nil
end

function Servico.PrepararEmEdicao(): Model
    assert(not Ciclo:IsRunning(), "Somente Edit")
    Servico.Parar()
    pastaAtual = obterPasta()
    for _, objeto in pastaAtual:GetChildren() do
        if
            objeto:IsA("Model")
            and deslocamentos[objeto.Name] ~= nil
            and objeto:GetAttribute("BonecoTreino")
        then
            objeto:Destroy()
        end
    end
    for _, nome in nomes do
        criarModelo(nome)
    end
    return modelos.BonecoTreino
end

return Servico

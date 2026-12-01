--!strict

-- Zonas de iluminacao do cliente: Exterior, Caverna e Sala de Chefe.
-- Detecta onde o jogador esta, anima o peso de cada perfil (~1 s) e mistura o perfil interno
-- sobre o resultado do ciclo dia/noite (ver ControladorCicloAmbiente). Dentro, o sol/lua nao
-- contribuem; so fontes locais iluminam. Tambem limita a poucas luzes com sombra (as mais
-- proximas) por desempenho. Somente apresentacao: nada aqui e enviado ao servidor.

local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Colecao = game:GetService("CollectionService")

local Exterior = require(Armazenamento.Shared.Ambiente.IluminacaoExterior)
local Perfis = require(Armazenamento.Shared.Ambiente.PerfisIluminacaoInterna)

local DURACAO_TRANSICAO = 1 -- segundos entre perfis
local INTERVALO_DETECCAO = 0.2
local AMOSTRAS_PARA_TROCAR = 2 -- histerese: leituras consecutivas iguais antes de trocar de zona
local ALCANCE_TETO = 150 -- studs do raio vertical que procura teto da caverna
local MARGEM_SALA = 6
local MAXIMO_LUZES_COM_SOMBRA = 6
local INTERVALO_SOMBRAS = 0.5
local DISTANCIA_SALTO = 30 -- studs entre quadros que caracterizam teleporte
local ESPERA_MAXIMA_SALTO = 3 -- segundos aguardando o destino carregar antes de aceitar "Exterior"
local TOLERANCIA_RENASCIMENTO = 2 -- segundos sem detectar salto apos CharacterAdded

local ControladorZonaIluminacao = {}

local iniciado = false
local conexoes: { RBXScriptConnection } = {}
local progresso: { [string]: number } = { Caverna = 0, Sala = 0 }
local pesos: { [string]: number } = { Caverna = 0, Sala = 0 }
local total = 0
local zonaAtual = "Exterior"
local zonaCandidata = "Exterior"
local contagemCandidata = 0
local acumuladoDeteccao = 0
local acumuladoSombras = 0
local forcarInstantaneo = true
local ultimaPosicao: Vector3? = nil
local saltoPendente: number? = nil
local ignorarSaltoAte = 0
local primeiraAplicacao = false
local ceuOriginal: boolean? = nil
local salas: { [Instance]: BasePart? } = {}
local luzes: { [Light]: boolean } = {}
local parametrosRaio = RaycastParams.new()
parametrosRaio.FilterType = Enum.RaycastFilterType.Include
parametrosRaio.RespectCanCollide = false
local setorCaverna: Instance? = nil

local function obterSetor(): Instance?
    if setorCaverna and setorCaverna:IsDescendantOf(workspace) then
        return setorCaverna
    end
    local mapa = workspace:FindFirstChild("RUM_MVP")
    setorCaverna = mapa and mapa:FindFirstChild("CaveSector")
    if setorCaverna then
        parametrosRaio.FilterDescendantsInstances = { setorCaverna :: Instance }
    end
    return setorCaverna
end

local function posicaoAmostra(): Vector3?
    local personagem = Jogadores.LocalPlayer.Character
    local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
    if raiz and raiz:IsA("BasePart") then
        return raiz.Position + Vector3.new(0, 1.5, 0)
    end
    local camera = workspace.CurrentCamera
    return if camera then camera.CFrame.Position else nil
end

local function limitesDaSala(sala: Instance): BasePart?
    local limites = salas[sala]
    if limites and limites:IsDescendantOf(workspace) then
        return limites
    end
    local achado = sala:FindFirstChild("RoomBounds", true)
    limites = if achado and achado:IsA("BasePart") then achado else nil
    salas[sala] = limites
    return limites
end

local function dentroDeSala(posicao: Vector3): boolean
    -- Histerese espacial: quem ja esta na sala so sai com margem maior (evita piscar na borda).
    local margem = if zonaAtual == "Sala" then MARGEM_SALA + 6 else MARGEM_SALA
    for _, sala in Colecao:GetTagged("EncounterRoom") do
        local limites = limitesDaSala(sala)
        if limites then
            local local3 = limites.CFrame:PointToObjectSpace(posicao)
            local meio = limites.Size / 2 + Vector3.one * margem
            if
                math.abs(local3.X) <= meio.X
                and math.abs(local3.Y) <= meio.Y
                and math.abs(local3.Z) <= meio.Z
            then
                return true
            end
        end
    end
    return false
end

local function dentroDaCaverna(posicao: Vector3): boolean
    if not obterSetor() then
        return false
    end
    -- Ha teto da caverna acima? Cobre salas novas sem depender de volume fixo e nao confunde
    -- o terreno exterior que fica sobre a caverna (o raio parte do jogador, para cima).
    return workspace:Raycast(posicao, Vector3.new(0, ALCANCE_TETO, 0), parametrosRaio) ~= nil
end

local function detectarEm(posicao: Vector3): string
    if dentroDeSala(posicao) then
        return "Sala"
    end
    if dentroDaCaverna(posicao) then
        return "Caverna"
    end
    return "Exterior"
end

local function detectar(): string
    local posicao = posicaoAmostra()
    if not posicao then
        return zonaAtual
    end
    return detectarEm(posicao)
end

-- Luzes com sombra: so as mais proximas, e somente lanternas (a luz de um cristal ficaria
-- bloqueada pela propria malha). Mantem Shadows=false nas demais.
local function registrarLuz(objeto: Instance)
    if objeto:IsA("PointLight") or objeto:IsA("SpotLight") then
        luzes[objeto] = true
    end
end

local function atualizarSombras(posicao: Vector3?, dentro: boolean)
    local candidatas: { { luz: Light, distancia: number } } = {}
    for luz in luzes do
        if not luz.Parent then
            luzes[luz] = nil
            continue
        end
        local origem = luz.Parent
        local parte = if origem and origem:IsA("Attachment") then origem.Parent else origem
        if
            dentro
            and posicao
            and luz.Enabled
            and parte
            and parte:IsA("BasePart")
            and parte:FindFirstAncestor("LanternaEndorsed") ~= nil
        then
            local distancia = (parte.Position - posicao).Magnitude
            if distancia < 70 then
                table.insert(candidatas, { luz = luz, distancia = distancia })
            end
        elseif luz.Shadows and luz:GetAttribute("SombraGerenciada") then
            luz.Shadows = false
            luz:SetAttribute("SombraGerenciada", nil)
        end
    end
    table.sort(candidatas, function(a, b)
        return a.distancia < b.distancia
    end)
    for indice, item in candidatas do
        local ligar = indice <= MAXIMO_LUZES_COM_SOMBRA
        if item.luz.Shadows ~= ligar then
            item.luz.Shadows = ligar
        end
        item.luz:SetAttribute("SombraGerenciada", if ligar then true else nil)
    end
end

function ControladorZonaIluminacao.ObterZona(): string
    return zonaAtual
end

function ControladorZonaIluminacao.EstaPronto(): boolean
    return primeiraAplicacao
end

-- Zona que a posicao informada teria agora. "Exterior" tambem e o resultado quando o destino
-- ainda nao carregou (streaming): teto da caverna / RoomBounds ausentes.
function ControladorZonaIluminacao.DetectarZonaEm(posicao: Vector3): string
    return detectarEm(posicao)
end

-- Proximo quadro ja aplica a zona detectada sem fade (usado apos teleporte conhecido).
function ControladorZonaIluminacao.ForcarInstantaneo()
    saltoPendente = nil
    forcarInstantaneo = true
end

-- Avanca deteccao e pesos. Retorna (pesos, total) com total = soma dos pesos internos (0..1).
function ControladorZonaIluminacao.Atualizar(delta: number): ({ [string]: number }, number)
    acumuladoDeteccao += delta
    local agora = os.clock()
    local posicao = posicaoAmostra()
    if posicao then
        if
            ultimaPosicao
            and agora >= ignorarSaltoAte
            and (posicao - ultimaPosicao).Magnitude > DISTANCIA_SALTO
        then
            -- Teleporte: a zona antiga nao vale mais. Espera o destino carregar (teto/RoomBounds)
            -- e entao troca sem fade, em vez de manter a zona antiga por ~1,4 s.
            saltoPendente = agora
        end
        ultimaPosicao = posicao
    end
    local aplicarAgora = forcarInstantaneo
    if saltoPendente then
        local lida = if posicao then detectarEm(posicao) else "Exterior"
        if
            lida ~= "Exterior"
            or zonaAtual == "Exterior"
            or agora - saltoPendente > ESPERA_MAXIMA_SALTO
        then
            saltoPendente = nil
            aplicarAgora = true
        end
    end
    if aplicarAgora or (not saltoPendente and acumuladoDeteccao >= INTERVALO_DETECCAO) then
        acumuladoDeteccao = 0
        local lida = detectar()
        if aplicarAgora then
            zonaAtual, zonaCandidata, contagemCandidata = lida, lida, 0
            for nome in progresso do
                progresso[nome] = if nome == lida then 1 else 0
            end
            forcarInstantaneo = false
        elseif lida == zonaCandidata then
            contagemCandidata += 1
            if lida ~= zonaAtual and contagemCandidata >= AMOSTRAS_PARA_TROCAR then
                zonaAtual = lida
            end
        else
            zonaCandidata, contagemCandidata = lida, 1
        end
    end
    local passo = delta / DURACAO_TRANSICAO
    total = 0
    for nome, atual in progresso do
        local alvo = if nome == zonaAtual then 1 else 0
        atual = if alvo > atual then math.min(alvo, atual + passo) else math.max(alvo, atual - passo)
        progresso[nome] = atual
        pesos[nome] = atual * atual * (3 - 2 * atual)
        total += pesos[nome]
    end
    total = math.min(total, 1)
    return pesos, total
end

-- Grava o perfil interno por cima do que o ciclo dia/noite acabou de aplicar.
function ControladorZonaIluminacao.Aplicar()
    local efeitos = Exterior.ObterEfeitos()
    if total > 0 then
        if ceuOriginal == nil then
            ceuOriginal = efeitos.ceu.CelestialBodiesShown
        end
        efeitos.ceu.CelestialBodiesShown = false
        Perfis.Aplicar(pesos, total, efeitos)
    elseif ceuOriginal ~= nil then
        efeitos.ceu.CelestialBodiesShown = ceuOriginal
        ceuOriginal = nil
    end
    if not primeiraAplicacao then
        primeiraAplicacao = true
        Jogadores.LocalPlayer:SetAttribute("IluminacaoPronta", true)
    end
end

function ControladorZonaIluminacao.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    forcarInstantaneo = true
    primeiraAplicacao = false
    local jogador = Jogadores.LocalPlayer
    jogador:SetAttribute("IluminacaoPronta", false)
    table.insert(
        conexoes,
        jogador.CharacterAdded:Connect(function()
            forcarInstantaneo = true -- renascer ja na zona certa, sem piscar
            saltoPendente = nil
            ultimaPosicao = nil
            ignorarSaltoAte = os.clock() + TOLERANCIA_RENASCIMENTO
        end)
    )
    task.spawn(function()
        local mapa = workspace:WaitForChild("RUM_MVP", 30)
        local setor = mapa and mapa:WaitForChild("CaveSector", 30)
        if setor and iniciado then
            for _, objeto in setor:GetDescendants() do
                registrarLuz(objeto)
            end
            table.insert(conexoes, setor.DescendantAdded:Connect(registrarLuz))
        end
    end)
    for _, sala in Colecao:GetTagged("EncounterRoom") do
        for _, objeto in sala:GetDescendants() do
            registrarLuz(objeto)
        end
    end
    table.insert(
        conexoes,
        Colecao:GetInstanceAddedSignal("EncounterRoom"):Connect(function(sala)
            for _, objeto in sala:GetDescendants() do
                registrarLuz(objeto)
            end
            -- Luzes que o streaming entrega depois da tag tambem entram no controle de sombras.
            table.insert(conexoes, sala.DescendantAdded:Connect(registrarLuz))
        end)
    )
    table.insert(
        conexoes,
        game:GetService("RunService").Heartbeat:Connect(function(delta)
            acumuladoSombras += delta
            if acumuladoSombras >= INTERVALO_SOMBRAS then
                acumuladoSombras = 0
                atualizarSombras(posicaoAmostra(), total > 0.5)
            end
        end)
    )
end

function ControladorZonaIluminacao.Parar()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    iniciado = false
    total = 0
    saltoPendente = nil
    ultimaPosicao = nil
    for nome in progresso do
        progresso[nome], pesos[nome] = 0, 0
    end
end

return ControladorZonaIluminacao

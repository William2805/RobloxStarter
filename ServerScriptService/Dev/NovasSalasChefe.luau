--!strict

-- Novas portas de sala de chefe na caverna (somente Edit, idempotente). Uso:
--   local Novas = require(game.ServerScriptService.Dev.NovasSalasChefe)
--   local relatorio = Novas.Aplicar()   -- remove a versão anterior, varre, constrói e etiqueta
--   Novas.Remover()                     -- desfaz tudo (pasta CaveSector.NovasSalasChefe)
--
-- ATENÇÃO (cache de require): em Edit o Studio cacheia o resultado de require. Depois de
-- qualquer mudança neste arquivo, clone o ModuleScript (e dê require no clone) ou reinicie a
-- sessão do Studio; senão roda a versão antiga.
--
-- Como funciona:
-- 1. Grade de colunas/pisos sobre CaveSector e BFS de alcançabilidade a partir dos sockets
--    existentes, SpawnLocation e CaveExtractionZone (mesma ideia de CorrecaoCenarioCaverna).
-- 2. Em cada célula alcançável, 4 raios horizontais procuram PAREDE plana (Z/X). Um trecho vira
--    candidato se: parede plana em >= 80% da largura da moldura (centro obrigatório, +-1.6 studs, sem
--    saliências), teto em toda a largura (>= 15 studs do piso), piso plano e alcançável em 10x10 à
--    frente, altura livre >= 15 à frente, nenhum Part colidível no nicho nem na área da frente, e
--    >= 30 studs de qualquer socket existente (30 de spawn/extração). Todas as células alcançáveis
--    são varridas (inclui fundos de corredor sem saída).
-- 3. Escolha gulosa "ponto mais distante": até ALVO_MAXIMO novos, >= 28 studs entre portas.
-- 4. Constrói por local uma MOLDURA APOIADA NA PAREDE (painel de fundo sobrepondo a parede,
--    dois pilares, dintel até o teto, soleira) e o Part EncounterSocket com os mesmos atributos
--    de ExpansaoMina (SocketId, Level, IdInimigoFixo, ModeloSalaFixo) e a mesma orientação (o
--    LookVector aponta para dentro da parede). O painel fecha o fundo: nada atrás é alcançável.
--
-- CONTRATO: DungeonService exige #sockets == DungeonConfig.ActiveEncounters. Depois de Aplicar,
-- o CRIS precisa ajustar ActiveEncounters para relatorio.totalEncontros (e o Kevin os testes que
-- afirmam 5). Este módulo não altera Config.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local NovasSalasChefe = {}

export type Candidato = {
    posicao: Vector3, -- Piso, no plano da parede, no centro da moldura.
    direcao: Vector3, -- Horizontal, aponta para dentro da parede.
    largura: number, -- Largura da abertura.
    altura: number, -- Altura da abertura.
    pilar: number, -- Largura de cada pilar.
    alturaTotal: number, -- Do piso até o topo do dintel (teto).
    corredor: boolean,
}

local NOME_PASTA = "NovasSalasChefe"

-- Alvo e distâncias.
local ALVO_MAXIMO = 20
local ALVO_MINIMO = 15
local DISTANCIA_EXISTENTES = 30
local DISTANCIA_ENTRE_NOVAS = 28
local DISTANCIA_SPAWN = 30
local FRACAO_PAREDE_PLANA = 0.8 -- Parede plana em >= 80% da largura (o centro da abertura é obrigatório).
local MAXIMO_TENTATIVAS_TRECHO = 3 -- Tentativas por trecho de ~6 studs de parede e direção.

-- Geometria da moldura (studs).
local PROFUNDIDADE = 5 -- Do plano da parede até a frente da moldura.
local PROFUNDIDADE_SOCKET = 2.5 -- Do plano da parede até o centro do socket (barreira 2 + névoa).
local ALTURA_MINIMA_TETO = 15
local ALTURA_MAXIMA_TETO = 45
local LARGURA_ABERTA = 18 -- Abertura em galerias/câmaras (parede longa).
local PILAR_ABERTO = 3.5
local FRENTE = 10 -- Lado da área plana exigida à frente.

-- Varredura (iguais às de CorrecaoCenarioCaverna, com passo maior).
local PASSO = 4
local MARGEM = 10
local MAXIMO_COLUNAS = 60000
local MAXIMO_CELULAS = 250000
local ALTURA_LIVRE = 5
local NORMAL_MINIMA = 0.6
local SUBIDA_MAXIMA = 2.5
local MAXIMO_NIVEIS = 30
local MAXIMO_ACERTOS = 60
local RAIOS_POR_PAUSA = 1500
local ALCANCE_ORIGEM = 6
local RAIO_BUSCA_ORIGEM = 3
local TRECHOS_ZONA = { "Trigger", "Zona", "Nevoa", "Hitbox" }
local DIRECOES = {
    Vector3.new(1, 0, 0),
    Vector3.new(-1, 0, 0),
    Vector3.new(0, 0, 1),
    Vector3.new(0, 0, -1),
}

-- Visual do kit (ExpansaoMina).
local COR_ROCHA = Color3.fromRGB(57, 66, 70)
local COR_PISO = Color3.fromRGB(78, 78, 70)
local COR_PILASTRA = Color3.fromRGB(104, 107, 99)
local COR_CRISTAL = Color3.fromRGB(67, 196, 184)

-- Inimigo e sala fixos por socket novo (ids já conhecidos pelo servidor; sem guardião).
local VARIEDADE: { { string } } = {
    { "CaveCrawler", "SmallGrotto" },
    { "StoneBrute", "StoneArena" },
    { "CaveCrawler", "CrystalDen" },
    { "StoneBrute", "CrystalDen" },
}

local function tem(nome: string, trecho: string): boolean
    return string.find(string.lower(nome), string.lower(trecho), 1, true) ~= nil
end

local function raizes(): (Instance, Model)
    local rum = workspace:FindFirstChild("RUM_MVP")
    assert(rum and rum:IsA("Model"), "Workspace.RUM_MVP ausente")
    local caverna = rum:FindFirstChild("CaveSector")
    assert(caverna and caverna:IsA("Model"), "RUM_MVP.CaveSector ausente")
    return rum, caverna
end

local function criarPeca(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    cor: Color3,
    material: Enum.Material,
    solida: boolean
): Part
    local peca = Instance.new("Part")
    peca.Name = nome
    peca.Size = tamanho
    peca.CFrame = quadro
    peca.Color = cor
    peca.Material = material
    peca.Anchored = true
    peca.CanCollide = solida
    peca.CanQuery = solida
    peca.CanTouch = false
    peca.TopSurface = Enum.SurfaceType.Smooth
    peca.BottomSurface = Enum.SurfaceType.Smooth
    peca.Parent = pai
    return peca
end

function NovasSalasChefe.Remover(): number
    assert(not RunService:IsRunning(), "Novas salas de chefe somente em Edit")
    local rum = workspace:FindFirstChild("RUM_MVP")
    local caverna = if rum then rum:FindFirstChild("CaveSector") else nil
    local pasta = if caverna then caverna:FindFirstChild(NOME_PASTA) else nil
    if not pasta then
        return 0
    end
    local sockets = 0
    for _, objeto in pasta:GetDescendants() do
        if CollectionService:HasTag(objeto, "EncounterSocket") then
            sockets += 1
        end
    end
    pasta:Destroy()
    return sockets
end

-- Instâncias que não contam como superfície (exterior, prévias, personagens, zonas sólidas).
local function listarIgnorados(rum: Instance): { Instance }
    local ignorar: { Instance } = {}
    for _, nome in { "SurfaceGround", "ExteriorPaisagismo", "Bases" } do
        local item = rum:FindFirstChild(nome)
        if item then
            table.insert(ignorar, item)
        end
    end
    for _, nome in
        { "PreviaPortasChefes", "PreviaSalasMina", "PreviaArenaGuardiao", "RUM_RuntimeDungeon" }
    do
        local item = workspace:FindFirstChild(nome)
        if item then
            table.insert(ignorar, item)
        end
    end
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(ignorar, jogador.Character)
        end
    end
    for _, objeto in rum:GetDescendants() do
        if objeto:IsA("BasePart") and objeto.CanCollide then
            local acima: Instance? = objeto
            local zona = false
            while acima and acima ~= rum and not zona do
                for _, trecho in TRECHOS_ZONA do
                    if tem(acima.Name, trecho) then
                        zona = true
                        break
                    end
                end
                acima = acima.Parent
            end
            if zona then
                table.insert(ignorar, objeto)
            end
        end
    end
    return ignorar
end

local function caixaCaverna(caverna: Instance): (Vector3, Vector3)
    local minimo = Vector3.new(math.huge, math.huge, math.huge)
    local maximo = -minimo
    for _, objeto in caverna:GetDescendants() do
        if objeto:IsA("BasePart") then
            local cf, tamanho = objeto.CFrame, objeto.Size / 2
            local r = Vector3.new(
                math.abs(cf.RightVector.X) * tamanho.X
                    + math.abs(cf.UpVector.X) * tamanho.Y
                    + math.abs(cf.LookVector.X) * tamanho.Z,
                math.abs(cf.RightVector.Y) * tamanho.X
                    + math.abs(cf.UpVector.Y) * tamanho.Y
                    + math.abs(cf.LookVector.Y) * tamanho.Z,
                math.abs(cf.RightVector.Z) * tamanho.X
                    + math.abs(cf.UpVector.Z) * tamanho.Y
                    + math.abs(cf.LookVector.Z) * tamanho.Z
            )
            minimo = minimo:Min(cf.Position - r)
            maximo = maximo:Max(cf.Position + r)
        end
    end
    assert(minimo.X < maximo.X, "CaveSector sem pecas")
    return minimo, maximo
end

-- Moldura apoiada na parede. Quadro F: origem no piso, no plano da parede (centro lateral);
-- LookVector = direção da parede (para dentro dela); +Z local = lado da caverna.
local function construir(pasta: Instance, c: Candidato, indice: number): Model
    local id = string.format("Encounter_%02d", indice)
    local modelo = Instance.new("Model")
    modelo.Name = "PortaChefe_" .. id
    local quadro = CFrame.lookAt(c.posicao, c.posicao + c.direcao)
    local w, h, ht, pw, d = c.largura, c.altura, c.alturaTotal, c.pilar, PROFUNDIDADE
    local total = w + 2 * pw
    local centroPilar = w / 2 + pw / 2
    -- Painel de fundo: sobrepõe a parede (1.4 atrás do plano, 0.1 à frente), da soleira ao teto.
    criarPeca(
        modelo,
        "FundoPortaChefe",
        Vector3.new(total, ht + 0.5, 1.5),
        quadro * CFrame.new(0, (ht - 0.5) / 2, -0.65),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    -- Soleira rente ao piso (topo a 0.12 acima do piso).
    criarPeca(
        modelo,
        "SoleiraPortaChefe",
        Vector3.new(w, 0.3, d),
        quadro * CFrame.new(0, -0.03, d / 2),
        COR_PISO,
        Enum.Material.Slate,
        true
    )
    for _, lado in { -1, 1 } do
        criarPeca(
            modelo,
            "PilarPortaChefe",
            Vector3.new(pw, ht + 0.5, d),
            quadro * CFrame.new(lado * centroPilar, (ht - 0.5) / 2, d / 2),
            COR_PILASTRA,
            Enum.Material.Slate,
            true
        )
        criarPeca(
            modelo,
            "BasePilarPortaChefe",
            Vector3.new(pw + 1, 1, d + 1),
            quadro * CFrame.new(lado * centroPilar, 0, (d + 1) / 2),
            COR_ROCHA,
            Enum.Material.Slate,
            true
        )
        local veio = criarPeca(
            modelo,
            "VeioPilarPortaChefe",
            Vector3.new(0.3, math.max(ht * 0.5, 6), 0.2),
            quadro * CFrame.new(lado * centroPilar, ht * 0.45, d + 0.1),
            COR_CRISTAL,
            Enum.Material.Neon,
            false
        )
        local luz = Instance.new("PointLight")
        luz.Color = COR_CRISTAL
        luz.Brightness = 1.2
        luz.Range = 22
        luz.Parent = veio
    end
    -- Dintel: do topo da abertura até o teto (sem vão acima).
    criarPeca(
        modelo,
        "DintelPortaChefe",
        Vector3.new(total, ht - h, d),
        quadro * CFrame.new(0, (h + ht) / 2, d / 2),
        COR_ROCHA,
        Enum.Material.Rock,
        true
    )
    criarPeca(
        modelo,
        "TravessaPortaChefe",
        Vector3.new(total + 1.2, 1.4, 1.2),
        quadro * CFrame.new(0, h + 0.7, d + 0.6),
        COR_PILASTRA,
        Enum.Material.Slate,
        true
    )
    -- Socket: mesmos atributos e orientação de ExpansaoMina (centro 1 stud abaixo do piso).
    local variedade = VARIEDADE[(indice - 6) % #VARIEDADE + 1]
    local socket = criarPeca(
        modelo,
        string.format("EncounterSocket_%02d", indice),
        Vector3.new(3, 3, 3),
        quadro * CFrame.new(0, -1, PROFUNDIDADE_SOCKET),
        COR_ROCHA,
        Enum.Material.SmoothPlastic,
        false
    )
    socket.Transparency = 1
    socket:SetAttribute("SocketId", id)
    socket:SetAttribute("Level", 1)
    socket:SetAttribute("IdInimigoFixo", variedade[1])
    socket:SetAttribute("ModeloSalaFixo", variedade[2])
    CollectionService:AddTag(socket, "EncounterSocket")
    modelo.Parent = pasta
    return modelo
end

local function formatarPosicao(p: Vector3): string
    return string.format("(%d, %d, %d)", math.round(p.X), math.round(p.Y), math.round(p.Z))
end

function NovasSalasChefe.Aplicar(): { [string]: any }
    assert(not RunService:IsRunning(), "Novas salas de chefe somente em Edit")
    local relogio = os.clock()
    local removidosAntes = NovasSalasChefe.Remover()
    local rum, caverna = raizes()

    local ignorar = listarIgnorados(rum)
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = ignorar
    parametros.RespectCanCollide = true
    local sobreposicao = OverlapParams.new()
    sobreposicao.FilterType = Enum.RaycastFilterType.Exclude
    sobreposicao.FilterDescendantsInstances = ignorar
    sobreposicao.RespectCanCollide = true
    sobreposicao.MaxParts = 1

    -- Pontos de referência.
    local existentes: { Vector3 } = {}
    local sockets: { BasePart } = {}
    for _, objeto in CollectionService:GetTagged("EncounterSocket") do
        if objeto:IsA("BasePart") and objeto:IsDescendantOf(workspace) then
            table.insert(sockets, objeto)
        end
    end
    table.sort(sockets, function(a, b)
        return tostring(a:GetAttribute("SocketId")) < tostring(b:GetAttribute("SocketId"))
    end)
    local origens: { Vector3 } = {}
    local exclusoes: { Vector3 } = {}
    for _, socket in sockets do
        table.insert(existentes, socket.Position)
        table.insert(origens, socket.Position - Vector3.new(0, socket.Size.Y / 2, 0))
    end
    local function somarExclusao(objeto: Instance)
        if objeto:IsA("BasePart") then
            local base = objeto.Position - Vector3.new(0, objeto.Size.Y / 2, 0)
            table.insert(exclusoes, base)
            table.insert(origens, base)
        end
    end
    for _, objeto in CollectionService:GetTagged("CaveExtractionZone") do
        if objeto:IsDescendantOf(workspace) then
            somarExclusao(objeto)
        end
    end
    for _, objeto in workspace:GetDescendants() do
        if objeto:IsA("SpawnLocation") then
            somarExclusao(objeto)
        end
    end

    -- Grade de colunas.
    local minimo, maximo = caixaCaverna(caverna)
    local fundo = minimo.Y - 10
    minimo -= Vector3.new(MARGEM, 0, MARGEM)
    maximo += Vector3.new(MARGEM, MARGEM, MARGEM)
    local topo = maximo.Y
    local passo = PASSO
    local largura, profundidade = maximo.X - minimo.X, maximo.Z - minimo.Z
    if (largura / passo) * (profundidade / passo) > MAXIMO_COLUNAS then
        passo = math.ceil(math.sqrt(largura * profundidade / MAXIMO_COLUNAS) * 10) / 10
    end
    local nx, nz = math.floor(largura / passo) + 1, math.floor(profundidade / passo) + 1
    local function centroX(ix: number): number
        return minimo.X + ix * passo
    end
    local function centroZ(iz: number): number
        return minimo.Z + iz * passo
    end

    local raios = 0
    local proximaPausa = RAIOS_POR_PAUSA
    local function contar(n: number)
        raios += n
        if raios >= proximaPausa then
            proximaPausa = raios + RAIOS_POR_PAUSA
            task.wait()
        end
    end

    local colunas: { [number]: { number } } = {}
    local totalColunas = 0
    for ix = 0, nx - 1 do
        for iz = 0, nz - 1 do
            local x, z = centroX(ix), centroZ(iz)
            local pisos: { number } = {}
            local y = topo
            for _ = 1, MAXIMO_ACERTOS do
                if y <= fundo or #pisos >= MAXIMO_NIVEIS then
                    break
                end
                local resultado =
                    workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, fundo - y, 0), parametros)
                contar(1)
                if not resultado then
                    break
                end
                local piso = resultado.Position.Y
                if resultado.Normal.Y > NORMAL_MINIMA then
                    local bloqueio = workspace:Blockcast(
                        CFrame.new(x, piso + 1.5, z),
                        Vector3.new(2, 0.2, 2),
                        Vector3.new(0, ALTURA_LIVRE - 1.6, 0),
                        parametros
                    )
                    contar(1)
                    if not bloqueio then
                        table.insert(pisos, piso)
                    end
                end
                y = piso - 0.05
            end
            if #pisos > 0 then
                colunas[ix * nz + iz] = pisos
                totalColunas += 1
            end
        end
    end

    -- BFS de alcançabilidade (id = coluna * 32 + nível).
    local visitado: { [number]: boolean } = {}
    local filaColuna: { number } = {}
    local filaNivel: { number } = {}
    local origensIgnoradas = 0
    for _, ponto in origens do
        local cx = math.round((ponto.X - minimo.X) / passo)
        local cz = math.round((ponto.Z - minimo.Z) / passo)
        local melhorChave, melhorNivel, melhorDelta = nil :: number?, 0, ALCANCE_ORIGEM
        for dx = -RAIO_BUSCA_ORIGEM, RAIO_BUSCA_ORIGEM do
            for dz = -RAIO_BUSCA_ORIGEM, RAIO_BUSCA_ORIGEM do
                local ix, iz = cx + dx, cz + dz
                if ix >= 0 and ix < nx and iz >= 0 and iz < nz then
                    local pisos = colunas[ix * nz + iz]
                    if pisos then
                        for nivel, py in pisos do
                            local delta = math.abs(py - ponto.Y)
                            if delta < melhorDelta then
                                melhorChave, melhorNivel, melhorDelta = ix * nz + iz, nivel, delta
                            end
                        end
                    end
                end
            end
        end
        if melhorChave then
            local id = melhorChave * 32 + melhorNivel
            if not visitado[id] then
                visitado[id] = true
                table.insert(filaColuna, melhorChave)
                table.insert(filaNivel, melhorNivel)
            end
        else
            origensIgnoradas += 1
        end
    end
    local cabeca = 1
    local limiteAtingido = false
    while cabeca <= #filaColuna do
        local chave, nivel = filaColuna[cabeca], filaNivel[cabeca]
        cabeca += 1
        if cabeca > MAXIMO_CELULAS then
            limiteAtingido = true
            break
        end
        local ix, iz = chave // nz, chave % nz
        local y = colunas[chave][nivel]
        local x, z = centroX(ix), centroZ(iz)
        for _, direcao in DIRECOES do
            local jx, jz = ix + direcao.X, iz + direcao.Z
            if jx >= 0 and jx < nx and jz >= 0 and jz < nz then
                local chaveVizinha = jx * nz + jz
                local vizinha = colunas[chaveVizinha]
                if vizinha then
                    local pousoNivel: number? = nil
                    for n, ny in vizinha do
                        if ny <= y + SUBIDA_MAXIMA + 1e-3 then
                            pousoNivel = n
                            break
                        end
                    end
                    if pousoNivel and not visitado[chaveVizinha * 32 + pousoNivel] then
                        local bloqueado = workspace:Raycast(
                            Vector3.new(x, y + SUBIDA_MAXIMA, z),
                            direcao * passo,
                            parametros
                        ) ~= nil
                        contar(1)
                        if not bloqueado then
                            visitado[chaveVizinha * 32 + pousoNivel] = true
                            table.insert(filaColuna, chaveVizinha)
                            table.insert(filaNivel, pousoNivel)
                        end
                    end
                end
            end
        end
    end

    -- Piso alcançável e plano em (x, z) à altura y.
    local function pisoPlano(x: number, z: number, y: number): boolean
        local ix = math.round((x - minimo.X) / passo)
        local iz = math.round((z - minimo.Z) / passo)
        if ix < 0 or ix >= nx or iz < 0 or iz >= nz then
            return false
        end
        local chave = ix * nz + iz
        local pisos = colunas[chave]
        if not pisos then
            return false
        end
        for n, py in pisos do
            if math.abs(py - y) <= 0.8 and visitado[chave * 32 + n] then
                return true
            end
        end
        return false
    end

    local function longe(ponto: Vector3, lista: { Vector3 }, minimoDist: number): boolean
        for _, outro in lista do
            if (ponto - outro).Magnitude < minimoDist then
                return false
            end
        end
        return true
    end

    -- Valida um trecho de parede visto a partir da célula `a` (piso) na direção `d`.
    local function tentar(a: Vector3, d: Vector3, tAcerto: number): Candidato?
        if
            not longe(a, existentes, DISTANCIA_EXISTENTES - 6)
            or not longe(a, exclusoes, DISTANCIA_SPAWN - 6)
        then
            return nil
        end
        local lat = Vector3.new(d.Z, 0, -d.X)
        local cima = Vector3.new(0, 1, 0)
        local piso = a.Y

        -- Largura disponível ao longo da parede (corredor x parede longa).
        local recuo = a + d * math.max(tAcerto - 2, 0) + cima * 6
        local esquerda = workspace:Raycast(recuo, -lat * 40, parametros)
        local direita = workspace:Raycast(recuo, lat * 40, parametros)
        contar(2)
        local corredor = false
        local centro = 0
        local abertura = LARGURA_ABERTA
        local pilar = PILAR_ABERTO
        local meia = LARGURA_ABERTA / 2 + PILAR_ABERTO
        if esquerda and direita and esquerda.Distance + direita.Distance <= 26 then
            local disponivel = esquerda.Distance + direita.Distance
            if disponivel < 16 then
                return nil
            end
            corredor = true
            centro = (direita.Distance - esquerda.Distance) / 2
            abertura = math.clamp(disponivel - 5, 14, 20)
            pilar = (disponivel - abertura) / 2 + 1
            meia = disponivel / 2 - 1
        end

        -- Parede plana em >= 80% da largura, em 3 alturas. O centro (k = 2) é obrigatório e nenhuma
        -- saliência (> 1,6 mais perto que a parede) é aceita; falhas por recuo/vão só reduzem a fração
        -- (o painel de fundo da moldura fecha o que sobrar atrás).
        local tMinimo = math.huge
        local acertos, amostrasParede = 0, 0
        for _, altura in { 2, 7, 12 } do
            for k = 0, 4 do
                local l = centro - meia + k * meia / 2
                local origem = a + lat * l + cima * altura
                local acerto = workspace:Raycast(origem, d * (tAcerto + 4), parametros)
                contar(1)
                amostrasParede += 1
                local plana = acerto ~= nil
                    and (-d):Dot(acerto.Normal) >= 0.6
                    and math.abs(acerto.Distance - tAcerto) <= 1.6
                if plana and acerto then
                    acertos += 1
                    tMinimo = math.min(tMinimo, acerto.Distance)
                elseif k == 2 or (acerto and acerto.Distance < tAcerto - 1.6) then
                    return nil
                end
            end
        end
        if acertos / amostrasParede < FRACAO_PAREDE_PLANA then
            return nil
        end
        local base = a + lat * centro + d * tMinimo -- Piso, no plano da parede.

        -- Teto em toda a largura da moldura.
        local tetoMinimo, tetoMaximo = math.huge, -math.huge
        for k = 0, 6 do
            local l = -meia + k * meia / 3
            local acerto =
                workspace:Raycast(base - d * 2.5 + lat * l + cima, cima * 60, parametros)
            contar(1)
            if not acerto then
                return nil
            end
            tetoMinimo = math.min(tetoMinimo, acerto.Position.Y)
            tetoMaximo = math.max(tetoMaximo, acerto.Position.Y)
        end
        if tetoMinimo - piso < ALTURA_MINIMA_TETO or tetoMaximo - piso > ALTURA_MAXIMA_TETO then
            return nil
        end
        local altura = math.clamp(math.floor(tetoMinimo - piso) - 2, 14, 18)
        local alturaTotal = tetoMaximo - piso + 0.5

        -- Piso plano e alcançável 12x12 à frente.
        local frente = FRENTE / 2
        for _, u in { PROFUNDIDADE + 1, PROFUNDIDADE + 5, PROFUNDIDADE + 9 } do
            for _, l in { -frente, -frente / 3, frente / 3, frente } do
                local p = base - d * u + lat * l
                if not pisoPlano(p.X, p.Z, piso) then
                    return nil
                end
            end
        end
        -- Piso do nicho.
        local chao = workspace:Raycast(
            base - d * PROFUNDIDADE_SOCKET + cima * 3,
            Vector3.new(0, -6, 0),
            parametros
        )
        contar(1)
        if not chao or chao.Normal.Y < 0.9 or math.abs(chao.Position.Y - piso) > 0.4 then
            return nil
        end
        -- Altura livre >= 16 à frente.
        for _, u in { PROFUNDIDADE + 2, PROFUNDIDADE + 6, PROFUNDIDADE + 10 } do
            for _, l in { -frente, 0, frente } do
                local p = base - d * u + lat * l + cima
                local acerto = workspace:Raycast(p, cima * (ALTURA_MINIMA_TETO - 1), parametros)
                contar(1)
                if acerto then
                    return nil
                end
            end
        end
        -- Nada colidível no nicho nem na área da frente.
        local quadro = CFrame.lookAt(base, base + d)
        local nicho = workspace:GetPartBoundsInBox(
            quadro * CFrame.new(0, 1 + (altura - 1) / 2, 0.25 + (PROFUNDIDADE - 0.5) / 2),
            Vector3.new(abertura - 0.5, altura - 1, PROFUNDIDADE - 0.5),
            sobreposicao
        )
        local area = workspace:GetPartBoundsInBox(
            quadro * CFrame.new(0, 1 + 7.5, PROFUNDIDADE + FRENTE / 2),
            Vector3.new(FRENTE, 15, FRENTE),
            sobreposicao
        )
        contar(2)
        if #nicho > 0 or #area > 0 then
            return nil
        end
        if
            not longe(base, existentes, DISTANCIA_EXISTENTES)
            or not longe(base, exclusoes, DISTANCIA_SPAWN)
        then
            return nil
        end
        return {
            posicao = base,
            direcao = d,
            largura = abertura,
            altura = altura,
            pilar = pilar,
            alturaTotal = alturaTotal,
            corredor = corredor,
        }
    end

    -- Varredura de paredes em TODAS as células alcançáveis (inclui fundos de corredor sem saída, que
    -- a grade de 2 em 2 podia pular). Cada trecho de ~6 studs de parede/direção recebe poucas tentativas.
    local candidatos: { Candidato } = {}
    local vistos: { [string]: boolean } = {}
    local tentativasTrecho: { [string]: number } = {}
    for i = 1, #filaColuna do
        local chave, nivel = filaColuna[i], filaNivel[i]
        local ix, iz = chave // nz, chave % nz
        do
            local y = colunas[chave][nivel]
            local x, z = centroX(ix), centroZ(iz)
            for _, d in DIRECOES do
                local acerto =
                    workspace:Raycast(Vector3.new(x, y + 3, z), d * (PASSO * 1.25), parametros)
                contar(1)
                local candidato: Candidato? = nil
                if acerto and (-d):Dot(acerto.Normal) >= 0.85 then
                    local pw = acerto.Position
                    local chaveTrecho = string.format(
                        "%d:%d:%d:%d:%d",
                        d.X,
                        d.Z,
                        math.round(pw.X / 6),
                        math.round(y),
                        math.round(pw.Z / 6)
                    )
                    local feitas = tentativasTrecho[chaveTrecho] or 0
                    if feitas < MAXIMO_TENTATIVAS_TRECHO then
                        tentativasTrecho[chaveTrecho] = feitas + 1
                        candidato = tentar(Vector3.new(x, y, z), d, acerto.Distance)
                    end
                end
                if candidato then
                    local p = candidato.posicao
                    local k = string.format(
                        "%d:%d:%d:%d:%d",
                        d.X,
                        d.Z,
                        math.round(p.X / 3),
                        math.round(p.Y),
                        math.round(p.Z / 3)
                    )
                    if not vistos[k] then
                        vistos[k] = true
                        table.insert(candidatos, candidato)
                    end
                end
            end
        end
    end

    -- Escolha gulosa: sempre o candidato mais distante de tudo que já tem porta.
    local escolhidos: { Candidato } = {}
    local usados: { [Candidato]: boolean } = {}
    local referencias = table.clone(existentes)
    while #escolhidos < ALVO_MAXIMO do
        local melhor: Candidato? = nil
        local melhorDistancia = -1
        for _, candidato in candidatos do
            if not usados[candidato] then
                local menor = math.huge
                for _, ref in referencias do
                    menor = math.min(menor, (candidato.posicao - ref).Magnitude)
                end
                if menor >= DISTANCIA_ENTRE_NOVAS and menor > melhorDistancia then
                    melhor, melhorDistancia = candidato, menor
                end
            end
        end
        if not melhor then
            break
        end
        usados[melhor] = true
        table.insert(escolhidos, melhor)
        table.insert(referencias, melhor.posicao)
    end

    -- Construção.
    local pasta = Instance.new("Folder")
    pasta.Name = NOME_PASTA
    local portas: { string } = {}
    local ids: { string } = {}
    for posicao, candidato in escolhidos do
        local indice = 5 + posicao
        construir(pasta, candidato, indice)
        table.insert(ids, string.format("Encounter_%02d", indice))
        table.insert(
            portas,
            string.format(
                "Encounter_%02d %s abertura %.1fx%.1f %s",
                indice,
                formatarPosicao(candidato.posicao),
                candidato.largura,
                candidato.altura,
                if candidato.corredor then "corredor" else "parede longa"
            )
        )
    end
    pasta.Parent = caverna

    local distanciaMinima = math.huge
    for i = 1, #escolhidos do
        for j = i + 1, #escolhidos do
            distanciaMinima =
                math.min(distanciaMinima, (escolhidos[i].posicao - escolhidos[j].posicao).Magnitude)
        end
    end
    local avisos: { string } = {}
    if #escolhidos < ALVO_MINIMO then
        table.insert(
            avisos,
            string.format(
                "Menos de %d locais passaram nos criterios; ver candidatos e limiteAtingido",
                ALVO_MINIMO
            )
        )
    end
    if limiteAtingido then
        table.insert(avisos, "BFS atingiu MAXIMO_CELULAS: varredura parcial")
    end
    return {
        removidosAntes = removidosAntes,
        criados = #escolhidos,
        ids = ids,
        portas = portas,
        totalEncontros = #existentes + #escolhidos,
        acaoNecessariaCRIS = string.format(
            "Total de entradas = %d; DungeonService exige >= DungeonConfig.ActiveEncounters (5), sem ajuste obrigatorio",
            #existentes + #escolhidos
        ),
        candidatos = #candidatos,
        socketsExistentes = #existentes,
        distanciaMinimaEntreNovas = if #escolhidos > 1 then distanciaMinima else nil,
        colunas = totalColunas,
        celulasAlcancaveis = #filaColuna,
        origensIgnoradas = origensIgnoradas,
        passo = passo,
        limiteAtingido = limiteAtingido,
        avisos = avisos,
        segundos = os.clock() - relogio,
    }
end

return NovasSalasChefe

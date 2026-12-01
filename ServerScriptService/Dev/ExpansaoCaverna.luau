--!strict

-- Expansão da caverna (somente Edit, idempotente). Uso:
--   local Expansao = require(game.ServerScriptService.Dev.ExpansaoCaverna)
--   local relatorio = Expansao.Aplicar()       -- Aplicar(true) também chama MedirBuracos()
--   Expansao.Reverter()                        -- restaura CFrame/Size originais e remove o criado
--
-- O que faz (ordem):
--   1. Larguras: pares de paredes laterais de corredores (ColisorLateral/ParedeCorredor) afastam-se
--      50% do semieixo; pisos, tetos, degraus e malhas de abóbada acompanham; escoramentos e
--      lanternas presos às paredes vão juntos. Escadarias e corredores a menos de 30 studs de
--      sockets/zonas/spawns NÃO são alargados (portas de chefe e névoa continuam encaixando).
--   2. Alturas: por zona (modelo/pasta que contém tetos), mede o pé-direito por raycast e sobe os
--      tetos até 32 (salas/galerias) ou 24 (conexões), LIMITADO pelo solo da superfície acima
--      (margem de MARGEM_SUPERFICIE). Paredes ganham uma peça "ExtensaoParede" por cima (0,5 de
--      sobreposição); malhas ParedeEstratificada/AbobadaGaleria são esticadas em Y. Pisos nunca descem.
--   3. Duas câmaras novas ligadas por túneis cortando a parede das salas CamaraDasRuinas (oeste) e
--      JardimDosCristais (leste).
--   4. Pontos de decoração (Parts "PontoDecoracao") em superfícies novas e antigas.
-- Tudo criado fica em Workspace.RUM_MVP.CaveSector.ExpansaoCaverna; peças removidas ficam em
-- ServerStorage.ExpansaoCavernaArquivo (com ObjectValue do pai original) para o Reverter.
--
-- ATENÇÃO (cache de require): em Edit, depois de alterar este arquivo clone o ModuleScript
-- (ou reinicie a sessão) antes de reexecutar.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Sobreposicao = require(script.Parent.SobreposicaoCaverna)

local ExpansaoCaverna = {}

export type Relatorio = { [string]: any }

local VERSAO = 2 -- v2: limite pelo solo exterior real, fecho das portas de chefe, colunas/revestimento sem props.
local ALTURA_SALA = 32
local ALTURA_CONEXAO = 24
local MARGEM_SUPERFICIE = 4 -- Rocha mínima entre o topo do teto e o solo (medição por baixo).
local MARGEM_SOLO = 3 -- Topo de teto/parede estendida fica ao menos isto abaixo do solo/grama exterior.
local ORIGEM_Y_SOLO = 600 -- Altura de onde sai o raycast para baixo que mede o solo exterior.
local PASSO_CELULA_SOLO = 3 -- Cache da altura do solo por célula XZ.
local DISTANCIA_PRESERVADOS = 30 -- Corredores mais perto disto de sockets/zonas não são alargados.
local PASTA_NOVA = "ExpansaoCaverna"
local PASTA_ARQUIVO = "ExpansaoCavernaArquivo"
local ATTR_VERSAO = "ExpansaoCavernaVersao"
local ATTR_CF = "ExpOriginalCFrame"
local ATTR_TAMANHO = "ExpOriginalSize"
local ATTR_PIVO = "ExpOriginalPivo"
local PECAS_POR_PAUSA = 120

local COR_ROCHA = Color3.fromRGB(57, 66, 70)
local COR_PISO = Color3.fromRGB(78, 78, 70)

local contador = 0
local function pausar()
    contador += 1
    if contador % PECAS_POR_PAUSA == 0 then
        task.wait()
    end
end

local function tem(nome: string, trecho: string): boolean
    return string.find(string.lower(nome), string.lower(trecho), 1, true) ~= nil
end

local function comeca(nome: string, prefixo: string): boolean
    return string.sub(nome, 1, #prefixo) == prefixo
end

local function raizes(): (Model, Model)
    local rum = workspace:FindFirstChild("RUM_MVP")
    assert(rum and rum:IsA("Model"), "Workspace.RUM_MVP ausente")
    local caverna = rum:FindFirstChild("CaveSector")
    assert(caverna and caverna:IsA("Model"), "CaveSector ausente")
    return rum, caverna
end

local function obterPasta(pai: Instance, nome: string): Folder
    local pasta = pai:FindFirstChild(nome)
    if pasta and pasta:IsA("Folder") then
        return pasta
    end
    local nova = Instance.new("Folder")
    nova.Name = nome
    nova.Parent = pai
    return nova
end

local function guardar(peca: BasePart)
    if peca:GetAttribute(ATTR_CF) == nil then
        peca:SetAttribute(ATTR_CF, peca.CFrame)
        peca:SetAttribute(ATTR_TAMANHO, peca.Size)
    end
end

local function guardarModelo(modelo: Model)
    if modelo:GetAttribute(ATTR_PIVO) == nil then
        modelo:SetAttribute(ATTR_PIVO, modelo:GetPivot())
    end
end

local arquivoContador = 0
-- Move para ServerStorage guardando o pai original (restaurado pelo Reverter).
local function arquivar(objeto: Instance)
    local pai = objeto.Parent
    if not pai then
        return
    end
    local arquivo = obterPasta(ServerStorage, PASTA_ARQUIVO)
    arquivoContador += 1
    local item = Instance.new("Folder")
    item.Name = "Item_" .. os.time() .. "_" .. arquivoContador
    local ref = Instance.new("ObjectValue")
    ref.Name = "Pai"
    ref.Value = pai
    ref.Parent = item
    item.Parent = arquivo
    objeto.Parent = item
end

-- Preservação ----------------------------------------------------------------------------------

local TRECHOS_PRESERVADOS = { "Trigger", "Zona", "Nevoa", "Hitbox", "Spawn", "Socket", "Extraction" }

local function preservada(objeto: Instance): boolean
    local o: Instance? = objeto
    while o and o ~= workspace do
        if
            CollectionService:HasTag(o, "EncounterSocket")
            or CollectionService:HasTag(o, "CaveExtractionZone")
            or o:IsA("SpawnLocation")
            or o.Name == "BarreirasVoid"
            or o.Name == PASTA_NOVA
            or o.Name == "MinimalDetails"
        then
            return true
        end
        for _, trecho in TRECHOS_PRESERVADOS do
            if tem(o.Name, trecho) then
                return true
            end
        end
        o = o.Parent
    end
    return false
end

-- Posições que nenhum corredor vizinho pode deslocar: sockets, zona de extração, spawns, portas.
local function pontosPreservados(): { Vector3 }
    local pontos: { Vector3 } = {}
    local function somar(o: Instance)
        if o:IsA("BasePart") then
            table.insert(pontos, o.Position)
        end
    end
    for _, tag in CollectionService:GetAllTags() do
        local t = string.lower(tag)
        if
            string.find(t, "spawn", 1, true)
            or string.find(t, "socket", 1, true)
            or string.find(t, "extraction", 1, true)
            or string.find(t, "encounter", 1, true)
        then
            for _, o in CollectionService:GetTagged(tag) do
                if o:IsDescendantOf(workspace) then
                    somar(o)
                end
            end
        end
    end
    for _, o in workspace:GetDescendants() do
        if o:IsA("SpawnLocation") then
            somar(o)
        end
    end
    local previa = workspace:FindFirstChild("PreviaPortasChefes")
    if previa then
        for _, o in previa:GetDescendants() do
            somar(o)
        end
    end
    return pontos
end

local function perto(pontos: { Vector3 }, centro: Vector3, raio: number): boolean
    for _, p in pontos do
        local d = p - centro
        if Vector3.new(d.X, 0, d.Z).Magnitude < raio and math.abs(d.Y) < 40 then
            return true
        end
    end
    return false
end

-- Classificação por nome ------------------------------------------------------------------------

local PAREDES_LATERAIS = { ColisorLateral = true, ParedeCorredor = true, ParedeEscadaria = true }
local PAREDES = {
    ColisorLateral = true,
    ParedeCorredor = true,
    ParedeEscadaria = true,
    LimiteCamara = true,
    VedacaoLateralBoca = true,
    FechoSobreBoca = true,
    GalleryWall = true,
    GalleryBackWall = true,
    ParedeExternaVirada = true,
    ParedeFrontalVirada = true,
    ParedePatamarFundo = true,
    ParedeViradaFrente = true,
    ParedeViradaDireita = true,
    OmbreiraFornalha = true,
}
local LARGURA_ATRAVESSA = {
    PisoTransitavel = true,
    PisoCorredor = true,
    TetoCorredor = true,
    TetoEscadaria = true,
    TetoTransicao = true,
    ColisorTeto = true,
    TravessaMadeira = true,
}
local DETALHES_PAREDE = { EsteioMadeira = true, CintaFerro = true, MaoFrancesa = true }
local ENVOLTORIOS = { ParedeEstratificada = true, AbobadaGaleria = true, ArcoRuina = true, ArcoMadeira = true }

local function ehTeto(p: BasePart): boolean
    local n = p.Name
    return comeca(n, "Teto") or n == "ColisorTeto" or n == "GalleryCeiling"
end

local function ehPiso(p: BasePart): boolean
    local n = p.Name
    return comeca(n, "Piso") or n == "GalleryFloor" or comeca(n, "Degrau_") or comeca(n, "Patamar")
end

local function ehParede(p: BasePart): boolean
    local n = p.Name
    return PAREDES[n] == true or comeca(n, "Fecho") or comeca(n, "Canto")
end

local function zonaDe(objeto: Instance): Instance
    local pai = objeto.Parent
    while pai and ENVOLTORIOS[pai.Name] do
        pai = pai.Parent
    end
    return pai :: Instance
end

local function alvoAltura(zona: Instance): number
    local o: Instance? = zona
    while o and o.Name ~= "CaveSector" do
        local n = o.Name
        if
            comeca(n, "Acesso")
            or comeca(n, "Ligacao")
            or comeca(n, "Retorno")
            or comeca(n, "Atalho")
            or comeca(n, "Rampa")
            or comeca(n, "Escadaria")
            or n == "CorredoresProfundos"
        then
            return ALTURA_CONEXAO
        end
        o = o.Parent
    end
    return ALTURA_SALA
end

local function dentroDeEscadaria(objeto: Instance): boolean
    local o: Instance? = objeto.Parent
    while o and o.Name ~= "CaveSector" do
        if comeca(o.Name, "Escadaria") then
            return true
        end
        o = o.Parent
    end
    return false
end

-- Geometria --------------------------------------------------------------------------------------

local function horizontal(v: Vector3): Vector3
    local h = Vector3.new(v.X, 0, v.Z)
    if h.Magnitude < 1e-3 then
        return Vector3.xAxis
    end
    return h.Unit
end

local function extensaoEm(peca: BasePart, eixo: Vector3): number
    local cf, s = peca.CFrame, peca.Size / 2
    return math.abs(cf.RightVector:Dot(eixo)) * s.X
        + math.abs(cf.UpVector:Dot(eixo)) * s.Y
        + math.abs(cf.LookVector:Dot(eixo)) * s.Z
end

local function normalEspessura(p: BasePart): (Vector3, number)
    if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
        return p.CFrame.RightVector, p.Size.X
    end
    return p.CFrame.UpVector, p.Size.Y
end

-- Raycast para cima ----------------------------------------------------------------------------

local function parametrosAcima(rum: Model, caverna: Model): RaycastParams
    local ignorar: { Instance } = { caverna }
    for _, nome in { "PreviaSalasMina", "PreviaPortasChefes" } do
        local x = workspace:FindFirstChild(nome)
        if x then
            table.insert(ignorar, x)
        end
    end
    local barreiras = rum:FindFirstChild("BarreirasVoid")
    if barreiras then
        table.insert(ignorar, barreiras)
    end
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(ignorar, jogador.Character)
        end
    end
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = ignorar
    return p
end

local function distanciaAcima(origem: Vector3, params: RaycastParams): number
    local o = origem
    for _ = 1, 6 do
        local r = workspace:Raycast(o, Vector3.new(0, 250, 0), params)
        if not r then
            return math.huge
        end
        local p = r.Instance
        if p.CanCollide or p.Transparency < 0.9 then
            return r.Position.Y - origem.Y
        end
        local lista = params.FilterDescendantsInstances
        table.insert(lista, p)
        params.FilterDescendantsInstances = lista
        o = r.Position
    end
    return math.huge
end

-- Topo do SurfaceGround sobre (X, Z), quando o raio de dentro do bloco não acerta nada.
local function topoDoSolo(rum: Model, ponto: Vector3): number?
    local solo = rum:FindFirstChild("SurfaceGround")
    local melhor: number? = nil
    if solo then
        for _, p in solo:GetChildren() do
            if p:IsA("BasePart") then
                local rel = p.CFrame:PointToObjectSpace(ponto)
                if math.abs(rel.X) <= p.Size.X / 2 and math.abs(rel.Z) <= p.Size.Z / 2 then
                    local topo = p.Position.Y + p.Size.Y / 2
                    if topo > ponto.Y and (melhor == nil or topo > melhor) then
                        melhor = topo
                    end
                end
            end
        end
    end
    return melhor
end

-- Folga vertical até o solo; 0 (conservador) se não for possível medir.
local function folgaAcima(rum: Model, origem: Vector3, params: RaycastParams): number
    local d = distanciaAcima(origem, params)
    if d < math.huge then
        return d
    end
    local topo = topoDoSolo(rum, origem)
    if topo then
        return topo - origem.Y
    end
    return 0
end

-- Solo exterior real -----------------------------------------------------------------------------
-- A medição por baixo (distanciaAcima) falha quando o raio nasce dentro do Terrain e cai no fallback de
-- SurfaceGround, que pode estar acima do chão visível. Aqui o raio desce de cima e para no primeiro
-- solo visível: Terrain, partes colidíveis e a grama/caminhos de ExteriorPaisagismo.

type ContextoSolo = {
    excluidos: { Instance },
    exterior: Instance?,
    cache: { [string]: number },
    semSolo: { [string]: boolean },
}

local function novoContextoSolo(rum: Model, caverna: Model): ContextoSolo
    local excl: { Instance } = { caverna }
    for _, nome in { "PreviaSalasMina", "PreviaPortasChefes", "PreviaArenaGuardiao" } do
        local x = workspace:FindFirstChild(nome)
        if x then
            table.insert(excl, x)
        end
    end
    local barreiras = rum:FindFirstChild("BarreirasVoid")
    if barreiras then
        table.insert(excl, barreiras)
    end
    local exterior = rum:FindFirstChild("ExteriorPaisagismo")
    if exterior then
        -- Objetos verticais/VFX não são "chão": postes, árvores e vento.
        for _, nome in { "PostesCristal", "Vegetacao", "VentoSuperficie" } do
            local x = exterior:FindFirstChild(nome)
            if x then
                table.insert(excl, x)
            end
        end
    end
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(excl, jogador.Character)
        end
    end
    return { excluidos = excl, exterior = exterior, cache = {}, semSolo = {} }
end

-- Altura Y do solo exterior visível em (x, z); nil se não houver.
local function alturaSolo(ctx: ContextoSolo, x: number, z: number): number?
    local chave = math.floor(x / PASSO_CELULA_SOLO) .. ":" .. math.floor(z / PASSO_CELULA_SOLO)
    local guardado = ctx.cache[chave]
    if guardado then
        return guardado
    end
    if ctx.semSolo[chave] then
        return nil
    end
    local excl = table.clone(ctx.excluidos)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    params.FilterDescendantsInstances = excl
    local origem = Vector3.new(x, ORIGEM_Y_SOLO, z)
    for _ = 1, 16 do
        local r = workspace:Raycast(origem, Vector3.new(0, -2 * ORIGEM_Y_SOLO, 0), params)
        if not r then
            break
        end
        local inst = r.Instance
        local visivel = inst:IsA("Terrain")
            or (
                inst.Transparency < 0.9
                and (inst.CanCollide or (ctx.exterior ~= nil and inst:IsDescendantOf(ctx.exterior)))
            )
        if visivel then
            ctx.cache[chave] = r.Position.Y
            return r.Position.Y
        end
        table.insert(excl, inst)
        params.FilterDescendantsInstances = excl
    end
    ctx.semSolo[chave] = true
    return nil
end

-- Subida máxima permitida para algo cujo topo está em topoY e cobre a área (centro +- meio): menor
-- (solo - MARGEM_SOLO - topoY) numa grade 3x3. math.huge se nenhum solo exterior foi medido.
local function limiteSoloEm(ctx: ContextoSolo, centro: Vector3, meioX: number, meioZ: number, topoY: number): number
    local menor = math.huge
    for _, kx in { -1, 0, 1 } do
        for _, kz in { -1, 0, 1 } do
            local g = alturaSolo(ctx, centro.X + kx * meioX * 0.9, centro.Z + kz * meioZ * 0.9)
            if g then
                menor = math.min(menor, g - MARGEM_SOLO - topoY)
            end
        end
    end
    return menor
end

local function limiteSoloPeca(ctx: ContextoSolo, p: BasePart, topoY: number): number
    return limiteSoloEm(ctx, p.Position, extensaoEm(p, Vector3.xAxis), extensaoEm(p, Vector3.zAxis), topoY)
end

-- Estrutura: larguras e alturas ------------------------------------------------------------------

type Zona = {
    nome: string,
    tetos: { BasePart },
    pisos: { BasePart },
    alvo: number,
    altura: number?,
    folga: number?,
    limiteSolo: number?,
    delta: number,
}
type ParedeInfo = {
    peca: BasePart,
    pos: Vector3, -- Posição original (antes de qualquer deslocamento).
    direita: Vector3,
    olhar: Vector3,
    a: number,
    b: number,
}
type Corredor = {
    pai: Instance,
    direita: Vector3,
    olhar: Vector3,
    meio: Vector3,
    s: number,
    a: number,
    b: number,
}
type FaceInterna = { posicao: Vector3, normal: Vector3, comprimento: number, altura: number, olhar: Vector3 }

local function criarExtensao(pasta: Folder, parede: BasePart, delta: number): boolean
    if parede.ClassName ~= "Part" or (parede :: Part).Shape ~= Enum.PartType.Block then
        return false
    end
    local cf = parede.CFrame
    if cf.UpVector.Y < 0.5 then
        return false
    end
    local subida = delta * cf.UpVector.Y
    local altura = subida + 0.75 -- 0,5 de sobreposição embaixo e 0,25 sob o teto.
    local ext = parede:Clone()
    ext:ClearAllChildren()
    for _, nome in { ATTR_CF, ATTR_TAMANHO } do
        ext:SetAttribute(nome, nil)
    end
    ext.Name = "ExtensaoParede"
    ext.Size = Vector3.new(parede.Size.X, altura, parede.Size.Z)
    ext.CFrame = cf * CFrame.new(0, parede.Size.Y / 2 - 0.5 + altura / 2, 0)
    ext.CanCollide, ext.CanQuery, ext.CanTouch = true, true, false
    ext.Parent = pasta
    return true
end

-- Estica a malha em Y local ancorando a borda inferior (centro da face de baixo): o pivô fica no centro,
-- então o centro sobe dl/2 e a base permanece exatamente onde estava; só o topo sobe.
-- Reverter() restaura CFrame/Size originais pelos atributos de guardar().
local function esticarMalha(malha: MeshPart, delta: number)
    guardar(malha)
    local cf = malha.CFrame
    local dl = delta / math.max(cf.UpVector.Y, 0.5)
    local base = cf:PointToWorldSpace(Vector3.new(0, -malha.Size.Y / 2, 0)) -- Borda inferior original.
    local novoY = malha.Size.Y + dl
    malha.Size = Vector3.new(malha.Size.X, novoY, malha.Size.Z)
    malha.CFrame = (cf - cf.Position) + base + cf.UpVector * (novoY / 2)
end

local function corredorCasa(c: Corredor, p: BasePart, pai: Instance, lateralMax: number): number?
    if c.pai ~= pai then
        return nil
    end
    local dir = horizontal(p.CFrame.RightVector)
    if math.abs(dir:Dot(c.direita)) < 0.99 then
        return nil
    end
    local lateral = (p.Position - c.meio):Dot(c.direita)
    if math.abs(lateral) > lateralMax then
        return nil
    end
    local centro = p.Position:Dot(c.olhar)
    local ext = extensaoEm(p, c.olhar)
    if math.min(c.b, centro + ext) - math.max(c.a, centro - ext) < 0.5 then
        return nil
    end
    return lateral
end

local function expandirEstrutura(
    rum: Model,
    caverna: Model,
    pasta: Folder,
    rel: Relatorio
): { FaceInterna }
    local pontos = pontosPreservados()
    rel.pontosPreservados = #pontos
    local pecas: { BasePart } = {}
    local lanternas: { Model } = {}
    for _, o in caverna:GetDescendants() do
        if o:IsA("BasePart") then
            if not preservada(o) and o.Parent ~= caverna then
                table.insert(pecas, o)
            end
        elseif
            o:IsA("Model")
            and o.Name == "LanternaEndorsed"
            and not preservada(o)
            -- Lanternas sem BasePart (vazias) não têm referência de posição: ignora.
            and (o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart", true))
        then
            table.insert(lanternas, o)
        end
        pausar()
    end

    -- 1. Larguras ---------------------------------------------------------------------------------
    local grupos: { [Instance]: { ParedeInfo } } = {}
    for _, p in pecas do
        if PAREDES_LATERAIS[p.Name] and not dentroDeEscadaria(p) then
            local direita = horizontal(p.CFrame.RightVector)
            local olhar = Vector3.yAxis:Cross(direita)
            local c = p.Position:Dot(olhar)
            local e = extensaoEm(p, olhar)
            local lista = grupos[p.Parent :: Instance] or {}
            grupos[p.Parent :: Instance] = lista
            table.insert(
                lista,
                { peca = p, pos = p.Position, direita = direita, olhar = olhar, a = c - e, b = c + e }
            )
        end
    end
    local corredores: { Corredor } = {}
    local faces: { FaceInterna } = {}
    local movidas, semPar, pulados = 0, 0, 0
    for pai, lista in grupos do
        for _, w in lista do
            local melhor: ParedeInfo? = nil
            local melhorD = 0.0
            for _, w2 in lista do
                if w2 ~= w and math.abs(w.direita:Dot(w2.direita)) > 0.99 then
                    local d = (w2.pos - w.pos):Dot(w.direita)
                    local c2, e2 = w2.pos:Dot(w.olhar), extensaoEm(w2.peca, w.olhar)
                    local ao = math.min(w.b, c2 + e2) - math.max(w.a, c2 - e2)
                    if math.abs(d) >= 10 and math.abs(d) <= 60 and ao > 0.5 then
                        if melhor == nil or math.abs(d) < math.abs(melhorD) then
                            melhor, melhorD = w2, d
                        end
                    end
                end
            end
            if not melhor then
                semPar += 1
            elseif perto(pontos, w.pos, DISTANCIA_PRESERVADOS + (w.b - w.a) / 2) then
                pulados += 1
            else
                local s = math.abs(melhorD) / 2
                local longe = if melhorD > 0 then -w.direita else w.direita
                guardar(w.peca)
                w.peca.CFrame = w.peca.CFrame + longe * (0.5 * s)
                movidas += 1
                table.insert(corredores, {
                    pai = pai,
                    direita = w.direita,
                    olhar = w.olhar,
                    meio = w.peca.Position - longe * (0.5 * s) - longe * s,
                    s = s,
                    a = w.a,
                    b = w.b,
                })
                -- Face interna (voltada ao eixo) para pontos de decoração.
                local normal = -longe
                table.insert(faces, {
                    posicao = w.peca.Position + normal * (w.peca.Size.X / 2 + 0.05),
                    normal = normal,
                    comprimento = w.b - w.a,
                    altura = w.peca.Size.Y,
                    olhar = w.olhar,
                })
            end
            pausar()
        end
    end
    -- meio acima: posição original da parede menos deslocamento menos s = centro do corredor.
    local alargadas, detalhes = 0, 0
    for _, p in pecas do
        local mesh = p:IsA("MeshPart") and p.Parent and p.Parent.Name == "AbobadaGaleria"
        if (LARGURA_ATRAVESSA[p.Name] or comeca(p.Name, "Degrau_") or mesh) and not dentroDeEscadaria(p) then
            local pai = zonaDe(p)
            local g = 0.0
            for _, c in corredores do
                local lat = corredorCasa(c, p, pai, 3)
                if lat and math.abs(p.CFrame.RightVector:Dot(c.direita)) > 0.99 then
                    g = math.max(g, 0.5 * c.s)
                end
            end
            if g > 0 and not comeca(p.Name, "Degrau_") then
                guardar(p)
                p.Size = p.Size + Vector3.new(2 * g + 1, 0, 0)
                alargadas += 1
            end
        elseif DETALHES_PAREDE[p.Name] then
            for _, c in corredores do
                local lat = corredorCasa(c, p, p.Parent :: Instance, c.s + 3)
                if lat and math.abs(lat) >= 0.5 * c.s then
                    guardar(p)
                    p.CFrame = p.CFrame + c.direita * (math.sign(lat) * math.abs(lat) * 0.5)
                    detalhes += 1
                    break
                end
            end
        end
        pausar()
    end
    for _, m in lanternas do
        for _, c in corredores do
            local lat = corredorCasa(
                c,
                (m:FindFirstChildWhichIsA("BasePart", true) or m.PrimaryPart) :: BasePart,
                m.Parent :: Instance,
                c.s + 3
            )
            if lat and math.abs(lat) >= 0.5 * c.s then
                guardarModelo(m)
                m:PivotTo(m:GetPivot() + c.direita * (math.sign(lat) * math.abs(lat) * 0.5))
                detalhes += 1
                break
            end
        end
    end
    rel.paredesMovidas = movidas
    rel.paredesSemPar = semPar
    rel.paredesPreservadasPorPerto = pulados
    rel.pecasAlargadas = alargadas
    rel.detalhesMovidos = detalhes
    task.wait()

    -- 2. Alturas ----------------------------------------------------------------------------------
    local acima = parametrosAcima(rum, caverna)
    local soloCtx = novoContextoSolo(rum, caverna)
    local zonas: { [Instance]: Zona } = {}
    local function zona(z: Instance): Zona
        local existente = zonas[z]
        if existente then
            return existente
        end
        local nova: Zona = {
            nome = z:GetFullName(),
            tetos = {},
            pisos = {},
            alvo = alvoAltura(z),
            altura = nil,
            folga = nil,
            limiteSolo = nil,
            delta = 0,
        }
        zonas[z] = nova
        return nova
    end
    for _, p in pecas do
        if p.Name ~= "ExtensaoParede" then
            if ehTeto(p) then
                table.insert(zona(zonaDe(p)).tetos, p)
            elseif ehPiso(p) then
                table.insert(zona(zonaDe(p)).pisos, p)
            end
        end
    end
    local tetosPos: { { pos: Vector3, delta: number } } = {}
    local resumoZonas: { Relatorio } = {}
    for _, z in zonas do
        if #z.tetos > 0 then
            local floorParams = RaycastParams.new()
            floorParams.FilterType = Enum.RaycastFilterType.Include
            floorParams.FilterDescendantsInstances = z.pisos
            local menorH, menorFolga, menorSolo = math.huge, math.huge, math.huge
            for _, t in z.tetos do
                local n, e = normalEspessura(t)
                if n.Y < 0 then
                    n = -n
                end
                local fundo = t.Position - n * (e / 2)
                local topo = t.Position + n * (e / 2)
                menorSolo = math.min(menorSolo, limiteSoloPeca(soloCtx, t, topo.Y))
                local passo = t.CFrame.LookVector * (t.Size.Z / 3)
                for _, k in { -1, 0, 1 } do
                    local desl = passo * k
                    local r = workspace:Raycast(
                        fundo + desl - Vector3.new(0, 0.05, 0),
                        Vector3.new(0, -120, 0),
                        floorParams
                    )
                    if r then
                        menorH = math.min(menorH, fundo.Y + desl.Y - r.Position.Y)
                    end
                    menorFolga = math.min(
                        menorFolga,
                        folgaAcima(rum, topo + desl + Vector3.new(0, 0.05, 0), acima)
                    )
                end
                pausar()
            end
            if menorH < math.huge then
                z.altura, z.folga = menorH, menorFolga
                z.limiteSolo = if menorSolo < math.huge then menorSolo else nil
                local desejado = math.max(0, z.alvo - menorH)
                -- O menor entre a folga medida por baixo e o solo exterior visível medido por cima.
                local possivel = math.max(0, math.min(menorFolga - MARGEM_SUPERFICIE, menorSolo))
                z.delta = math.min(desejado, possivel)
                table.insert(resumoZonas, {
                    zona = z.nome,
                    alturaAntes = math.floor(menorH * 10) / 10,
                    alvo = z.alvo,
                    subida = math.floor(z.delta * 10) / 10,
                    limitadaPeloSolo = possivel < desejado,
                    folgaAteSolo = math.floor(menorFolga * 10) / 10,
                    limiteSoloExterior = if menorSolo < math.huge then math.floor(menorSolo * 10) / 10 else nil,
                })
                for _, t in z.tetos do
                    table.insert(tetosPos, { pos = t.Position, delta = z.delta })
                end
            end
        end
    end
    table.sort(resumoZonas, function(a, b)
        return a.zona < b.zona
    end)
    rel.zonasAltura = resumoZonas

    local function deltaDe(objeto: BasePart): number
        local z = zonas[zonaDe(objeto)]
        if z and #z.tetos > 0 and z.altura then
            return z.delta
        end
        local melhor, d0 = 0, 25
        for _, par in tetosPos do
            local d = (par.pos - objeto.Position).Magnitude
            if d < d0 then
                d0, melhor = d, par.delta
            end
        end
        return melhor
    end

    local tetosSubidos, paredesEstendidas, malhasEsticadas = 0, 0, 0
    local pastaExt = obterPasta(pasta, "ExtensoesParede")
    for _, p in pecas do
        if p.Name ~= "ExtensaoParede" then
            if ehTeto(p) then
                local z = zonas[zonaDe(p)]
                if z and z.delta > 0.05 then
                    guardar(p)
                    p.CFrame = p.CFrame + Vector3.new(0, z.delta, 0)
                    tetosSubidos += 1
                end
            elseif p:IsA("MeshPart") and p.Parent and (p.Parent.Name == "AbobadaGaleria" or p.Parent.Name == "ParedeEstratificada") then
                local d = deltaDe(p)
                if d > 0.05 then
                    d = math.min(d, math.max(0, limiteSoloPeca(soloCtx, p, p.Position.Y + extensaoEm(p, Vector3.yAxis))))
                end
                if d > 0.05 and p.CFrame.UpVector.Y > 0.5 then
                    esticarMalha(p, d)
                    malhasEsticadas += 1
                end
            elseif ehParede(p) then
                local d = deltaDe(p)
                if d > 0.05 then
                    -- Limite individual: o topo estendido não passa do solo exterior daquele ponto - margem.
                    d = math.min(d, math.max(0, limiteSoloPeca(soloCtx, p, p.Position.Y + extensaoEm(p, Vector3.yAxis))))
                end
                if d > 0.05 and criarExtensao(pastaExt, p, d) then
                    paredesEstendidas += 1
                end
            end
        end
        pausar()
    end
    rel.tetosSubidos = tetosSubidos
    rel.paredesEstendidas = paredesEstendidas
    rel.malhasEsticadas = malhasEsticadas
    return faces
end

-- Geometria nova ---------------------------------------------------------------------------------

local LARGURA_TUNEL = 27 -- 18 * 1,5.
local ESPESSURA = 5 -- Paredes novas grossas: sobrepõem as peças existentes sem fresta.
local FOLGA_PISO = 0.03 -- Evita superfícies coplanares (z-fighting), como AcabamentoConexoesMina.

local function novaPeca(
    pai: Instance,
    nome: string,
    tamanho: Vector3,
    quadro: CFrame,
    material: Enum.Material,
    cor: Color3
): Part
    local p = Instance.new("Part")
    p.Name = nome
    p.Size = Vector3.new(math.max(tamanho.X, 0.05), math.max(tamanho.Y, 0.05), math.max(tamanho.Z, 0.05))
    p.CFrame = quadro
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, true, true, false
    p.Material, p.Color = material, cor
    p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    p:SetAttribute("ExpansaoNova", true)
    p.Parent = pai
    return p
end

-- Caixa alinhada ao referencial O (x0..x1, y0..y1, z0..z1 locais).
local function caixa(
    pai: Instance,
    O: CFrame,
    nome: string,
    x0: number,
    x1: number,
    y0: number,
    y1: number,
    z0: number,
    z1: number,
    piso: boolean?
): Part
    return novaPeca(
        pai,
        nome,
        Vector3.new(x1 - x0, y1 - y0, z1 - z0),
        O * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
        if piso then Enum.Material.Slate else Enum.Material.Rock,
        if piso then COR_PISO else COR_ROCHA
    )
end

-- Laje inclinada cuja face superior passa pela reta de -> ate (pontos locais).
local function rampa(pai: Instance, O: CFrame, nome: string, de: Vector3, ate: Vector3, largura: number): Part
    local meio = (de + ate) / 2
    local quadro = O * CFrame.lookAt(meio, ate)
    return novaPeca(
        pai,
        nome,
        Vector3.new(largura, 2, (ate - de).Magnitude + 1),
        quadro * CFrame.new(0, -1, 0),
        Enum.Material.Slate,
        COR_PISO
    )
end

-- Parede fina em X (fina = true: espessura em X, extensão em Z) ou em Z, com uma abertura opcional.
local function paredeComAbertura(
    pai: Instance,
    O: CFrame,
    nome: string,
    finaEmX: boolean,
    f0: number,
    f1: number,
    v0: number,
    v1: number,
    y0: number,
    y1: number,
    abertura: { a: number, b: number, ya: number, yb: number }?
)
    local function bloco(va: number, vb: number, ya: number, yb: number)
        if vb - va < 0.05 or yb - ya < 0.05 then
            return
        end
        if finaEmX then
            caixa(pai, O, nome, f0, f1, ya, yb, va, vb)
        else
            caixa(pai, O, nome, va, vb, ya, yb, f0, f1)
        end
    end
    if not abertura then
        bloco(v0, v1, y0, y1)
        return
    end
    bloco(v0, abertura.a, y0, y1)
    bloco(abertura.b, v1, y0, y1)
    bloco(abertura.a, abertura.b, y0, abertura.ya)
    bloco(abertura.a, abertura.b, abertura.yb, y1)
end

-- Túnel ao longo de X: piso inclinado de (x0, y0) a (x1, y1), paredes e teto grossos.
local function tunel(
    pai: Instance,
    O: CFrame,
    nome: string,
    x0: number,
    y0: number,
    x1: number,
    y1: number,
    zc: number,
    tetoY: number,
    xMin: number,
    xMax: number
)
    rampa(pai, O, nome .. "Piso", Vector3.new(x0, y0, zc), Vector3.new(x1, y1, zc), LARGURA_TUNEL + 2 * ESPESSURA)
    local yb = math.min(y0, y1) - 4
    for _, lado in { -1, 1 } do
        local c = zc + lado * (LARGURA_TUNEL / 2 + ESPESSURA / 2)
        caixa(pai, O, nome .. "Parede", xMin, xMax, yb, tetoY + 2, c - ESPESSURA / 2, c + ESPESSURA / 2)
    end
    caixa(pai, O, nome .. "Teto", xMin, xMax, tetoY, tetoY + 2, zc - LARGURA_TUNEL / 2 - ESPESSURA, zc + LARGURA_TUNEL / 2 + ESPESSURA)
end

-- Props do mapa contra os quais colunas e revestimento são testados (definido em construirCamaras).
type ContextoProps = { params: OverlapParams, quantidade: number }
local contextoProps: ContextoProps? = nil
local colunasDescartadas, colunasReposicionadas, revestimentosRecuados, revestimentosDescartados = 0, 0, 0, 0

-- Cria a coluna; se atravessar um prop (> ~0,3 stud) tenta até 3 posições a 3 studs, senão descarta.
local function coluna(
    pai: Instance,
    O: CFrame,
    x: number,
    z: number,
    y0: number,
    y1: number,
    diametro: number
): boolean
    local function quadro(dx: number, dz: number): CFrame
        return O * CFrame.new(x + dx, (y0 + y1) / 2, z + dz) * CFrame.Angles(0, 0, math.pi / 2)
    end
    local p = novaPeca(
        pai,
        "ColunaRocha",
        Vector3.new(y1 - y0 + 1, diametro, diametro),
        quadro(0, 0),
        Enum.Material.Rock,
        COR_ROCHA
    )
    p.Shape = Enum.PartType.Cylinder
    local ctx = contextoProps
    if ctx and Sobreposicao.Interpenetra(p, ctx.params, { [p] = true }) then
        local livre = false
        for k = 0, 2 do
            local ang = math.pi / 2 + k * 2 * math.pi / 3
            p.CFrame = quadro(math.cos(ang) * 3, math.sin(ang) * 3)
            if not Sobreposicao.Interpenetra(p, ctx.params, { [p] = true }) then
                livre = true
                break
            end
        end
        if not livre then
            p:Destroy()
            colunasDescartadas += 1
            return false
        end
        colunasReposicionadas += 1
    end
    return true
end

local function kit(nome: string): Model?
    local c = ServerStorage:FindFirstChild("Content")
    local pr = c and c:FindFirstChild("Props")
    local cv = pr and pr:FindFirstChild("Cave")
    local k = cv and cv:FindFirstChild("KitBlenderMina")
    local m = k and k:FindFirstChild(nome)
    if m and m:IsA("Model") then
        return m
    end
    return nil
end

-- Revestimento visual (malhas do kit, sem colisão) ao longo de uma parede; o colisor é a caixa.
local function revestir(
    pai: Instance,
    O: CFrame,
    p0: Vector3,
    p1: Vector3,
    interior: Vector3,
    y0: number,
    altura: number
): number
    local fonte = kit("ParedeEstratificada")
    if not fonte then
        return 0
    end
    local total = (p1 - p0).Magnitude
    local n = math.max(1, math.ceil(total / 20))
    local seg = total / n
    for i = 1, n do
        local centro = p0 + (p1 - p0) * ((i - 0.5) / n) + Vector3.new(0, y0, 0) - interior * 1
        local quadro = O * CFrame.lookAt(centro, centro + interior)
        local copia = fonte:Clone()
        local _, tam = copia:GetBoundingBox()
        copia:ScaleTo(copia:GetScale() * altura / tam.Y)
        copia:PivotTo(quadro * CFrame.new(0, altura / 2, 0) * CFrame.Angles(0, math.pi / 2, 0))
        for _, d in copia:GetDescendants() do
            if d:IsA("BasePart") then
                d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
                d.Color, d.Material = COR_ROCHA, Enum.Material.Slate
            end
        end
        local malha = copia:FindFirstChildWhichIsA("MeshPart", true)
        if malha then
            malha.Size = Vector3.new(5, altura, seg + 2)
            malha.CFrame = quadro * CFrame.new(0, altura / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
        end
        copia.Name = "RevestimentoParede"
        copia:SetAttribute("ExpansaoNova", true)
        copia.Parent = pai
        -- Props que atravessam o revestimento: recua o segmento para dentro da parede (até 3 vezes,
        -- 1 stud cada) e, se ainda houver interpenetração, descarta o segmento (a caixa colisora fica).
        local ctx = contextoProps
        if ctx then
            local params = ctx.params
            local function atravessa(): boolean
                for _, d in copia:GetDescendants() do
                    if d:IsA("BasePart") and Sobreposicao.Interpenetra(d, params, { [d] = true }) then
                        return true
                    end
                end
                return false
            end
            if atravessa() then
                local livre = false
                for _ = 1, 3 do
                    copia:PivotTo(copia:GetPivot() - O:VectorToWorldSpace(interior) * 1)
                    if not atravessa() then
                        livre = true
                        break
                    end
                end
                if livre then
                    revestimentosRecuados += 1
                else
                    copia:Destroy()
                    revestimentosDescartados += 1
                    n -= 1
                end
            end
        end
        pausar()
    end
    return n
end

-- Pontos de decoração ---------------------------------------------------------------------------

type Ctx = { pasta: Folder, O: CFrame, rng: Random, total: number, porTipo: { [string]: number } }

local PESOS_PISO: { { any } } =
    { { "CristalGrande", 0.15 }, { "CristalPequeno", 0.3 }, { "Musgo", 0.25 }, { "Rocha", 0.3 } }
local PESOS_PAREDE: { { any } } = { { "CristalPequeno", 0.5 }, { "Musgo", 0.35 }, { "Rocha", 0.15 } }
local ESCALAS: { [string]: { number } } = {
    CristalGrande = { 1.5, 3 },
    CristalPequeno = { 0.6, 1.4 },
    Musgo = { 0.8, 1.6 },
    Rocha = { 0.8, 2.2 },
    Estalactite = { 1, 3 },
}

local function sortear(rng: Random, pesos: { { any } }): string
    local r, acc = rng:NextNumber(), 0
    for _, par in pesos do
        acc += par[2] :: number
        if r <= acc then
            return par[1] :: string
        end
    end
    return pesos[#pesos][1] :: string
end

local function marcar(ctx: Ctx, mundo: Vector3, normal: Vector3, tipo: string, superficie: string)
    local n = normal.Unit
    local ref = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
    local direita = ref:Cross(n).Unit
    local faixa = ESCALAS[tipo]
    local p = Instance.new("Part")
    p.Name = "PontoDecoracao"
    p.Size = Vector3.one * 0.5
    p.CFrame = CFrame.fromMatrix(mundo, direita, n)
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
    p.Transparency = 1
    p:SetAttribute("Tipo", tipo)
    p:SetAttribute("Escala", math.floor(ctx.rng:NextNumber(faixa[1], faixa[2]) * 100) / 100)
    p:SetAttribute("Superficie", superficie)
    p.Parent = ctx.pasta
    ctx.total += 1
    ctx.porTipo[tipo] = (ctx.porTipo[tipo] or 0) + 1
    pausar()
end

local function marcarLocal(ctx: Ctx, pos: Vector3, normal: Vector3, tipo: string, superficie: string)
    marcar(ctx, ctx.O * pos, ctx.O:VectorToWorldSpace(normal), tipo, superficie)
end

local function espalharPiso(
    ctx: Ctx,
    x0: number,
    x1: number,
    z0: number,
    z1: number,
    y: number,
    n: number,
    excluir: { { number } }
)
    local feitos = 0
    for _ = 1, n * 5 do
        if feitos >= n then
            break
        end
        local x, z = ctx.rng:NextNumber(x0, x1), ctx.rng:NextNumber(z0, z1)
        local livre = true
        for _, r in excluir do
            if x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then
                livre = false
                break
            end
        end
        if livre then
            marcarLocal(ctx, Vector3.new(x, y, z), Vector3.yAxis, sortear(ctx.rng, PESOS_PISO), "Piso")
            feitos += 1
        end
    end
end

local function espalharParede(
    ctx: Ctx,
    p0: Vector3,
    p1: Vector3,
    normal: Vector3,
    y0: number,
    y1: number,
    n: number,
    vaoA: number?,
    vaoB: number?
)
    for _ = 1, n do
        local t = ctx.rng:NextNumber()
        local pos = p0 + (p1 - p0) * t
        local lateral = pos.Z
        if math.abs(normal.Z) > 0.5 then
            lateral = pos.X
        end
        if not (vaoA and vaoB and lateral > vaoA and lateral < vaoB) then
            local y = ctx.rng:NextNumber(y0 + 1, y1 - 1)
            marcarLocal(ctx, Vector3.new(pos.X, y, pos.Z) + normal * 0.1, normal, sortear(ctx.rng, PESOS_PAREDE), "Parede")
        end
    end
end

local function espalharTeto(ctx: Ctx, x0: number, x1: number, z0: number, z1: number, y: number, n: number)
    for _ = 1, n do
        marcarLocal(
            ctx,
            Vector3.new(ctx.rng:NextNumber(x0, x1), y - 0.1, ctx.rng:NextNumber(z0, z1)),
            -Vector3.yAxis,
            "Estalactite",
            "Teto"
        )
    end
end

-- Pontos nas superfícies antigas: pisos laterais, faces internas dos corredores e tetos.
local function marcarAntigas(ctx: Ctx, caverna: Model, faces: { FaceInterna }, pontos: { Vector3 }): number
    local limite = ctx.total + 480
    for _, o in caverna:GetDescendants() do
        if ctx.total >= limite then
            break
        end
        if o:IsA("Part") and o.Shape == Enum.PartType.Block and not preservada(o) then
            local cf, s = o.CFrame, o.Size
            local piso = o.Name == "PisoTransitavel" or o.Name == "PisoCorredor" or o.Name == "GalleryFloor"
            local teto = comeca(o.Name, "Teto") and o.Name ~= "TetoCamara" or o.Name == "GalleryCeiling"
            if (piso and cf.UpVector.Y > 0.8) or (teto and cf.UpVector.Y > 0.8) then
                local n = math.clamp(math.floor(s.X * s.Z / (if piso then 260 else 200)), 1, 8)
                for _ = 1, n do
                    local u = ctx.rng:NextNumber(-0.92, 0.92) * s.X / 2
                    if piso then
                        u = (if ctx.rng:NextNumber() < 0.5 then -1 else 1) * ctx.rng:NextNumber(0.55, 0.92) * s.X / 2
                    end
                    local v = ctx.rng:NextNumber(-0.9, 0.9) * s.Z / 2
                    local lado = if piso then 1 else -1
                    local mundo = cf * Vector3.new(u, lado * s.Y / 2, v)
                    if not perto(pontos, mundo, 12) then
                        if piso then
                            marcar(ctx, mundo, cf.UpVector, sortear(ctx.rng, PESOS_PISO), "Piso")
                        else
                            marcar(ctx, mundo - Vector3.new(0, 0.1, 0), -cf.UpVector, "Estalactite", "Teto")
                        end
                    end
                end
            end
        end
    end
    for _, f in faces do
        local n = math.clamp(math.floor(f.comprimento / 22), 1, 6)
        for _ = 1, n do
            local pos = f.posicao
                + f.olhar * ctx.rng:NextNumber(-0.45, 0.45) * f.comprimento
                + Vector3.new(0, ctx.rng:NextNumber(-f.altura / 2 + 2, math.min(f.altura / 2 - 2, -f.altura / 2 + 12)), 0)
            if not perto(pontos, pos, 12) then
                marcar(ctx, pos, f.normal, sortear(ctx.rng, PESOS_PAREDE), "Parede")
            end
        end
    end
    return ctx.total
end

-- Câmaras ----------------------------------------------------------------------------------------

type InfoSala = { cx: number, cz: number, R: number, topY: number, tetoTopY: number }

-- Corta a parede circular na direção alvo (ângulo como em DiversidadeMina: x = sin * R, z = cos * R).
local function cortarBoca(sala: Model, O: CFrame, alvo: number): InfoSala?
    local piso = sala:FindFirstChild("PisoCircular")
    if not (piso and piso:IsA("Part")) then
        return nil
    end
    local centro = O:PointToObjectSpace(piso.Position)
    local raio = sala:GetAttribute("RaioExploravel")
    local R = if type(raio) == "number" then raio else piso.Size.Y / 2 - 3
    local limite = math.asin(math.min(0.95, (LARGURA_TUNEL / 2 + 1.5) / R))
    local function diferenca(posMundo: Vector3): (number, number)
        local rel = O:PointToObjectSpace(posMundo) - centro
        local ang = math.atan2(rel.X, rel.Z)
        local d = math.atan2(math.sin(ang - alvo), math.cos(ang - alvo))
        return math.abs(d), Vector3.new(rel.X, 0, rel.Z).Magnitude
    end
    local alvos: { Instance } = {}
    for _, filho in sala:GetChildren() do
        if filho:IsA("BasePart") and filho.Name == "LimiteCamara" then
            if (diferenca(filho.Position)) <= limite then
                table.insert(alvos, filho)
            end
        elseif filho:IsA("Model") then
            local n = filho.Name
            if n == "ParedeEstratificada" then
                if (diferenca(filho:GetPivot().Position)) <= limite then
                    table.insert(alvos, filho)
                end
            elseif comeca(n, "Cristais") or n == "PedrasSoltas" then
                local d, r = diferenca(filho:GetPivot().Position)
                if d <= limite + 0.35 and r > R * 0.5 then
                    table.insert(alvos, filho)
                end
            end
        end
    end
    for _, o in alvos do
        arquivar(o)
    end
    local teto = sala:FindFirstChild("TetoCamara")
    local tetoTop = if teto and teto:IsA("BasePart")
        then O:PointToObjectSpace(teto.Position).Y + teto.Size.X / 2
        else centro.Y + 20
    return {
        cx = centro.X,
        cz = centro.Z,
        R = R,
        topY = centro.Y + piso.Size.X / 2,
        tetoTopY = tetoTop,
    }
end

local function fechoSobreBoca(pai: Instance, O: CFrame, info: InfoSala, sx: number, tetoY: number)
    local mouthX = info.cx + sx * info.R
    if info.tetoTopY > tetoY + 2.5 then
        caixa(
            pai,
            O,
            "FechoSobreBocaNova",
            math.min(mouthX - 1, mouthX + 3 * -sx) - 0,
            math.max(mouthX + 1, mouthX + 3 * -sx),
            tetoY + 1.5,
            info.tetoTopY + 0.5,
            info.cz - LARGURA_TUNEL / 2 - ESPESSURA,
            info.cz + LARGURA_TUNEL / 2 + ESPESSURA
        )
    end
end

local function camaraCristais(pasta: Folder, O: CFrame, ctx: Ctx, info: InfoSala, tetoY: number, rel: Relatorio)
    local pai = obterPasta(pasta, "CavernaDosCristais")
    local topY, zc = info.topY, info.cz
    local mouthX = info.cx - info.R
    local xe = mouthX - 34 -- Face interna leste do salão.
    local yBase = topY - 28
    local xw = xe - 164
    local z0, z1 = zc - 90, zc + 80
    local nivel2 = topY - 14
    -- Túnel plano (altura de conexão), com sobreposição de 0,5+ com salão e parede.
    tunel(pai, O, "TunelCristais", mouthX + 2, topY, xe - 2, topY, zc, tetoY, xe - 1, mouthX + 4)
    fechoSobreBoca(pai, O, info, -1, tetoY)
    -- Salão: piso, teto, quatro paredes (a leste com abertura para o túnel).
    caixa(pai, O, "PisoSalao", xw - ESPESSURA, xe + 1, yBase - 4, yBase, z0 - ESPESSURA, z1 + ESPESSURA, true)
    caixa(pai, O, "TetoSalao", xw - ESPESSURA, xe + ESPESSURA, tetoY, tetoY + 2, z0 - ESPESSURA, z1 + ESPESSURA)
    paredeComAbertura(pai, O, "ParedeOeste", true, xw - ESPESSURA, xw, z0 - ESPESSURA, z1 + ESPESSURA, yBase - 4, tetoY + 2, nil)
    paredeComAbertura(pai, O, "ParedeSul", false, z0 - ESPESSURA, z0, xw - ESPESSURA, xe + ESPESSURA, yBase - 4, tetoY + 2, nil)
    paredeComAbertura(pai, O, "ParedeNorte", false, z1, z1 + ESPESSURA, xw - ESPESSURA, xe + ESPESSURA, yBase - 4, tetoY + 2, nil)
    paredeComAbertura(
        pai, O, "ParedeLeste", true, xe, xe + ESPESSURA, z0 - ESPESSURA, z1 + ESPESSURA, yBase - 4, tetoY + 2,
        { a = zc - LARGURA_TUNEL / 2, b = zc + LARGURA_TUNEL / 2, ya = topY, yb = tetoY }
    )
    -- Níveis: N1 (topY) junto ao túnel, rampa 1:3 até N2 (topY-14), rampa 1:3 até o piso (topY-28).
    caixa(pai, O, "PlataformaAlta", xe - 30, xe, yBase - 1, topY - FOLGA_PISO, zc - 27, zc + 27, true)
    rampa(pai, O, "Rampa1", Vector3.new(xe - 30, topY, zc), Vector3.new(xe - 72, nivel2, zc), 24)
    caixa(pai, O, "PlataformaMedia", xe - 102, xe - 72, yBase - 1, nivel2 - FOLGA_PISO, zc - 30, zc + 30, true)
    rampa(pai, O, "Rampa2", Vector3.new(xe - 102, nivel2, zc), Vector3.new(xe - 144, yBase, zc), 24)
    for _, p in { { xe - 40, zc - 62 }, { xe - 40, zc + 62 }, { xe - 90, zc - 68 }, { xe - 90, zc + 68 }, { xe - 130, zc - 60 }, { xe - 130, zc + 60 } } do
        coluna(pai, O, p[1], p[2], yBase - 0.5, tetoY + 1, 9)
    end
    -- Revestimento visual do kit nas quatro paredes.
    local altura = tetoY - yBase
    local rev = obterPasta(pai, "Revestimentos")
    local n = revestir(rev, O, Vector3.new(xw, 0, z0), Vector3.new(xw, 0, z1), Vector3.xAxis, yBase, altura)
    n += revestir(rev, O, Vector3.new(xw, 0, z0), Vector3.new(xe, 0, z0), Vector3.zAxis, yBase, altura)
    n += revestir(rev, O, Vector3.new(xw, 0, z1), Vector3.new(xe, 0, z1), -Vector3.zAxis, yBase, altura)
    n += revestir(rev, O, Vector3.new(xe, 0, z0), Vector3.new(xe, 0, zc - LARGURA_TUNEL / 2), -Vector3.xAxis, yBase, altura)
    n += revestir(rev, O, Vector3.new(xe, 0, zc + LARGURA_TUNEL / 2), Vector3.new(xe, 0, z1), -Vector3.xAxis, yBase, altura)
    -- Marcadores.
    local excluir = {
        { xe - 30, xe, zc - 27, zc + 27 },
        { xe - 72, xe - 30, zc - 12, zc + 12 },
        { xe - 102, xe - 72, zc - 30, zc + 30 },
        { xe - 144, xe - 102, zc - 12, zc + 12 },
    }
    espalharPiso(ctx, xw + 2, xe - 2, z0 + 2, z1 - 2, yBase, 70, excluir)
    espalharPiso(ctx, xe - 100, xe - 74, zc - 28, zc + 28, nivel2, 6, {})
    espalharPiso(ctx, xe - 28, xe - 2, zc - 25, zc + 25, topY, 5, {})
    espalharParede(ctx, Vector3.new(xw, 0, z0), Vector3.new(xw, 0, z1), Vector3.xAxis, yBase, tetoY, 16, nil, nil)
    espalharParede(ctx, Vector3.new(xw, 0, z0), Vector3.new(xe, 0, z0), Vector3.zAxis, yBase, tetoY, 14, nil, nil)
    espalharParede(ctx, Vector3.new(xw, 0, z1), Vector3.new(xe, 0, z1), -Vector3.zAxis, yBase, tetoY, 14, nil, nil)
    espalharParede(ctx, Vector3.new(xe, 0, z0), Vector3.new(xe, 0, z1), -Vector3.xAxis, yBase, tetoY, 12, zc - 16, zc + 16)
    espalharTeto(ctx, xw + 2, xe - 2, z0 + 2, z1 - 2, tetoY, 60)
    rel.cavernaDosCristais = {
        interior = { x = { xw, xe }, z = { z0, z1 } },
        pisoBaseY = yBase,
        plataformas = { alta = topY, media = nivel2, base = yBase },
        tetoY = tetoY,
        alturaTotal = tetoY - yBase,
        tunel = { de = mouthX, ate = xe, largura = LARGURA_TUNEL, zCentro = zc },
        revestimentos = n,
        coordenadasMundo = O:PointToWorldSpace(Vector3.new((xw + xe) / 2, yBase, zc)),
    }
end

local function galeriaEstalactites(pasta: Folder, O: CFrame, ctx: Ctx, info: InfoSala, tetoY: number, rel: Relatorio)
    local pai = obterPasta(pasta, "GaleriaDasEstalactites")
    local topY, zc = info.topY, info.cz
    local mouthX = info.cx + info.R
    local xg0 = mouthX + 40
    local xg1 = xg0 + 48
    local yP = topY - 16
    local z0, z1 = zc - 165, zc + 85
    -- Túnel descendente (1:2,75) até o piso da galeria.
    tunel(pai, O, "TunelEstalactites", mouthX - 2, topY, xg0 + 2, yP, zc, tetoY, mouthX - 4, xg0 + 1)
    fechoSobreBoca(pai, O, info, 1, tetoY)
    caixa(pai, O, "PisoGaleria", xg0 - 1, xg1 + ESPESSURA, yP - 4, yP, z0 - ESPESSURA, z1 + ESPESSURA, true)
    caixa(pai, O, "TetoGaleria", xg0 - ESPESSURA, xg1 + ESPESSURA, tetoY, tetoY + 2, z0 - ESPESSURA, z1 + ESPESSURA)
    paredeComAbertura(
        pai, O, "ParedeOeste", true, xg0 - ESPESSURA, xg0, z0 - ESPESSURA, z1 + ESPESSURA, yP - 4, tetoY + 2,
        { a = zc - LARGURA_TUNEL / 2, b = zc + LARGURA_TUNEL / 2, ya = yP, yb = tetoY }
    )
    paredeComAbertura(pai, O, "ParedeLeste", true, xg1, xg1 + ESPESSURA, z0 - ESPESSURA, z1 + ESPESSURA, yP - 4, tetoY + 2, nil)
    paredeComAbertura(pai, O, "ParedeSul", false, z0 - ESPESSURA, z0, xg0 - ESPESSURA, xg1 + ESPESSURA, yP - 4, tetoY + 2, nil)
    paredeComAbertura(pai, O, "ParedeNorte", false, z1, z1 + ESPESSURA, xg0 - ESPESSURA, xg1 + ESPESSURA, yP - 4, tetoY + 2, nil)
    -- Colunas (estalagmites gigantes) alternadas, fora do eixo de entrada.
    local contagem = 0
    -- Distribuídas dentro de [z0 + 12, z1 - 12]. (A grade anterior, z0 + 20 + i * 34, colocava a última
    -- coluna em z1 + 8, atravessando a parede norte e saindo da galeria.)
    local passoColuna = (z1 - z0 - 24) / 7
    for i = 0, 7 do
        local z = z0 + 12 + i * passoColuna
        local x = if i % 2 == 0 then xg0 + 11 else xg1 - 11
        if not (x < xg0 + 20 and math.abs(z - zc) < 24) then
            if coluna(pai, O, x, z, yP - 0.5, tetoY + 1, 7) then
                contagem += 1
            end
        end
    end
    local altura = tetoY - yP
    local rev = obterPasta(pai, "Revestimentos")
    local n = revestir(rev, O, Vector3.new(xg0, 0, z0), Vector3.new(xg0, 0, zc - LARGURA_TUNEL / 2), Vector3.xAxis, yP, altura)
    n += revestir(rev, O, Vector3.new(xg0, 0, zc + LARGURA_TUNEL / 2), Vector3.new(xg0, 0, z1), Vector3.xAxis, yP, altura)
    n += revestir(rev, O, Vector3.new(xg1, 0, z0), Vector3.new(xg1, 0, z1), -Vector3.xAxis, yP, altura)
    n += revestir(rev, O, Vector3.new(xg0, 0, z0), Vector3.new(xg1, 0, z0), Vector3.zAxis, yP, altura)
    n += revestir(rev, O, Vector3.new(xg0, 0, z1), Vector3.new(xg1, 0, z1), -Vector3.zAxis, yP, altura)
    espalharTeto(ctx, xg0 + 1, xg1 - 1, z0 + 1, z1 - 1, tetoY, 110)
    espalharPiso(ctx, xg0 + 2, xg1 - 2, z0 + 2, z1 - 2, yP, 40, { { xg0, xg0 + 8, zc - 16, zc + 16 } })
    espalharParede(ctx, Vector3.new(xg0, 0, z0), Vector3.new(xg0, 0, z1), Vector3.xAxis, yP, tetoY, 18, zc - 16, zc + 16)
    espalharParede(ctx, Vector3.new(xg1, 0, z0), Vector3.new(xg1, 0, z1), -Vector3.xAxis, yP, tetoY, 22, nil, nil)
    rel.galeriaDasEstalactites = {
        interior = { x = { xg0, xg1 }, z = { z0, z1 } },
        pisoY = yP,
        tetoY = tetoY,
        altura = altura,
        comprimento = z1 - z0,
        largura = xg1 - xg0,
        colunas = contagem,
        tunel = { de = mouthX, ate = xg0, largura = LARGURA_TUNEL, zCentro = zc, desnivel = topY - yP },
        revestimentos = n,
        coordenadasMundo = O:PointToWorldSpace(Vector3.new((xg0 + xg1) / 2, yP, (z0 + z1) / 2)),
    }
end

local function construirCamaras(rum: Model, caverna: Model, pasta: Folder, O: CFrame, ctx: Ctx, rel: Relatorio)
    local rede = caverna:FindFirstChild("RedeExploracao")
    local salaR = rede and rede:FindFirstChild("CamaraDasRuinas")
    local salaJ = rede and rede:FindFirstChild("JardimDosCristais")
    if not (salaR and salaJ and salaR:IsA("Model") and salaJ:IsA("Model")) then
        rel.camaras = "CamaraDasRuinas/JardimDosCristais ausentes: câmaras novas não criadas"
        return
    end
    -- Mede o solo antes de cortar qualquer coisa.
    local acima = parametrosAcima(rum, caverna)
    local pisoR, pisoJ = salaR:FindFirstChild("PisoCircular"), salaJ:FindFirstChild("PisoCircular")
    if not (pisoR and pisoJ and pisoR:IsA("BasePart") and pisoJ:IsA("BasePart")) then
        rel.camaras = "PisoCircular ausente"
        return
    end
    local topoR = O:PointToObjectSpace(pisoR.Position).Y + pisoR.Size.X / 2
    local folga = math.huge
    for _, ponto in { O:PointToWorldSpace(Vector3.new(-290, topoR + 1, -235)), O:PointToWorldSpace(Vector3.new(230, topoR + 1, -235)) } do
        folga = math.min(folga, folgaAcima(rum, ponto, acima))
    end
    local tetoY = math.min(topoR + ALTURA_CONEXAO, topoR + 1 + folga - (MARGEM_SUPERFICIE + 3))
    -- Solo exterior real sobre as duas câmaras (grade 9x9 em cada pegada, incluindo as paredes).
    local soloCtx = novoContextoSolo(rum, caverna)
    local function raioDe(sala: Model, piso: BasePart): number
        local raio = sala:GetAttribute("RaioExploravel")
        return if type(raio) == "number" then raio else piso.Size.Y / 2 - 3
    end
    local cR, cJ = O:PointToObjectSpace(pisoR.Position), O:PointToObjectSpace(pisoJ.Position)
    local bocaR, bocaJ = cR.X - raioDe(salaR, pisoR), cJ.X + raioDe(salaJ, pisoJ)
    local pegadas = {
        { bocaR - 34 - 164 - ESPESSURA, bocaR, cR.Z - 90 - ESPESSURA, cR.Z + 80 + ESPESSURA },
        { bocaJ, bocaJ + 40 + 48 + ESPESSURA, cJ.Z - 165 - ESPESSURA, cJ.Z + 85 + ESPESSURA },
    }
    local menorSolo = math.huge
    for _, g in pegadas do
        for i = 0, 8 do
            for j = 0, 8 do
                local ponto = O:PointToWorldSpace(
                    Vector3.new(g[1] + (g[2] - g[1]) * i / 8, 0, g[3] + (g[4] - g[3]) * j / 8)
                )
                local altura = alturaSolo(soloCtx, ponto.X, ponto.Z)
                if altura then
                    menorSolo = math.min(menorSolo, altura)
                end
            end
        end
    end
    if menorSolo < math.huge then
        local topoMundo = O:PointToWorldSpace(Vector3.new(0, topoR, 0)).Y
        -- Topo do teto novo (tetoY + 2) fica MARGEM_SOLO abaixo do solo.
        tetoY = math.min(tetoY, topoR + (menorSolo - MARGEM_SOLO - 2 - topoMundo))
        rel.soloExteriorMinimoY = menorSolo
    end
    rel.tetoNovoY = tetoY
    rel.folgaSoloCamaras = folga
    if tetoY < topoR + 16 then
        rel.camaras = string.format("sem espaço vertical sob o solo (folga %.1f): câmaras não criadas", folga)
        return
    end
    local ir = cortarBoca(salaR :: Model, O, -math.pi / 2)
    local ij = cortarBoca(salaJ :: Model, O, math.pi / 2)
    if not (ir and ij) then
        rel.camaras = "não foi possível abrir as bocas"
        return
    end
    -- Props existentes (após as bocas cortadas): colunas e revestimento novos não podem atravessá-los.
    local props = Sobreposicao.ColetarProps(rum, { pasta })
    local listaProps: { Instance } = {}
    for _, p in props do
        table.insert(listaProps, p)
    end
    contextoProps = { params = Sobreposicao.Parametros(listaProps), quantidade = #props }
    colunasDescartadas, colunasReposicionadas, revestimentosRecuados, revestimentosDescartados = 0, 0, 0, 0
    task.wait()
    local ok, erro = pcall(function()
        camaraCristais(pasta, O, ctx, ir, tetoY, rel)
        task.wait()
        galeriaEstalactites(pasta, O, ctx, ij, tetoY, rel)
    end)
    local contexto = contextoProps :: ContextoProps
    contextoProps = nil
    if not ok then
        error(erro, 0)
    end
    rel.sobreposicao = {
        propsConsiderados = contexto.quantidade,
        colunasReposicionadas = colunasReposicionadas,
        colunasDescartadas = colunasDescartadas,
        revestimentosRecuados = revestimentosRecuados,
        revestimentosDescartados = revestimentosDescartados,
    }

    -- Diagnóstico: blocos colisores novos (túneis, salões, rampas) que ainda cortam props existentes.
    local cortados: { string } = {}
    for _, bloco in pasta:GetDescendants() do
        if
            bloco:IsA("Part")
            and bloco:GetAttribute("ExpansaoNova") == true
            and bloco.CanCollide
            and bloco.Name ~= "ColunaRocha"
        then
            for _, prop in Sobreposicao.Penetrantes(bloco, contexto.params, nil, 0.5) do
                if #cortados < 25 then
                    table.insert(cortados, bloco.Name .. " x " .. prop:GetFullName())
                end
            end
        end
    end
    rel.propsCortadosPorBlocosNovos = cortados
end

-- API ----------------------------------------------------------------------------------------------

local function restaurar(caverna: Model): Relatorio
    local pecas, modelos, devolvidos = 0, 0, 0
    for _, o in caverna:GetDescendants() do
        if o:IsA("BasePart") and o:GetAttribute(ATTR_TAMANHO) ~= nil then
            local s, cf = o:GetAttribute(ATTR_TAMANHO), o:GetAttribute(ATTR_CF)
            if typeof(s) == "Vector3" then
                o.Size = s
            end
            if typeof(cf) == "CFrame" then
                o.CFrame = cf
            end
            o:SetAttribute(ATTR_TAMANHO, nil)
            o:SetAttribute(ATTR_CF, nil)
            pecas += 1
        elseif o:IsA("Model") and o:GetAttribute(ATTR_PIVO) ~= nil then
            local pivo = o:GetAttribute(ATTR_PIVO)
            if typeof(pivo) == "CFrame" then
                o:PivotTo(pivo)
            end
            o:SetAttribute(ATTR_PIVO, nil)
            modelos += 1
        end
        pausar()
    end
    local arquivo = ServerStorage:FindFirstChild(PASTA_ARQUIVO)
    if arquivo then
        for _, item in arquivo:GetChildren() do
            local ref = item:FindFirstChild("Pai")
            local pai = if ref and ref:IsA("ObjectValue") then ref.Value else nil
            for _, filho in item:GetChildren() do
                if filho ~= ref and pai then
                    filho.Parent = pai
                    devolvidos += 1
                end
            end
        end
        arquivo:Destroy()
    end
    local nova = caverna:FindFirstChild(PASTA_NOVA)
    if nova then
        nova:Destroy()
    end
    caverna:SetAttribute(ATTR_VERSAO, nil)
    return { pecasRestauradas = pecas, modelosRestaurados = modelos, arquivadosDevolvidos = devolvidos }
end

function ExpansaoCaverna.Reverter(): Relatorio
    assert(not RunService:IsRunning(), "Expansao da caverna somente em Edit")
    local _, caverna = raizes()
    local r = restaurar(caverna)
    r.proximoPasso = "Rode CorrecaoCenarioCaverna.MedirBuracos() e TamparBuracos() para reconciliar BarreirasVoid."
    return r
end

-- medir = true: ao final chama CorrecaoCenarioCaverna.MedirBuracos() e devolve as estatísticas.
function ExpansaoCaverna.Aplicar(medir: boolean?): Relatorio
    assert(not RunService:IsRunning(), "Expansao da caverna somente em Edit")
    local rum, caverna = raizes()
    if caverna:GetAttribute(ATTR_VERSAO) == VERSAO then
        return { jaAplicada = true, mensagem = "Expansão já aplicada; use Reverter() antes de reaplicar." }
    end
    restaurar(caverna) -- Limpa execução parcial anterior (idempotência após erro).
    local galeria = caverna:FindFirstChild("MainGallery")
    local pisoGaleria = galeria and galeria:FindFirstChild("GalleryFloor")
    assert(pisoGaleria and pisoGaleria:IsA("BasePart"), "MainGallery.GalleryFloor ausente")
    local O = pisoGaleria.CFrame * CFrame.new(0, pisoGaleria.Size.Y / 2, 156) -- Mesma origem dos geradores.
    local pasta = obterPasta(caverna, PASTA_NOVA)
    local rel: Relatorio = {}
    local ctx: Ctx = {
        pasta = obterPasta(pasta, "PontosDecoracao"),
        O = O,
        rng = Random.new(20261125),
        total = 0,
        porTipo = {},
    }
    local faces = expandirEstrutura(rum, caverna, pasta, rel)
    task.wait()
    construirCamaras(rum, caverna, pasta, O, ctx, rel)
    task.wait()
    local novos = ctx.total
    marcarAntigas(ctx, caverna, faces, pontosPreservados())
    rel.pontosDecoracao = { novos = novos, antigos = ctx.total - novos, total = ctx.total, porTipo = ctx.porTipo }
    caverna:SetAttribute(ATTR_VERSAO, VERSAO)
    rel.preservado = "EncounterSocket, CaveExtractionZone, SpawnLocation, MinimalDetails, zonas/gatilhos/névoa nunca são tocados"
    rel.proximoPasso =
        "Rode CorrecaoCenarioCaverna.Aplicar() (colisão), MedirBuracos() e TamparBuracos(); BarreirasVoid antigas podem estar defasadas."
    if medir then
        local ok, resultado = pcall(function()
            return require(script.Parent.CorrecaoCenarioCaverna).MedirBuracos()
        end)
        rel.medicao = if ok then (resultado :: any).estatisticas else "falhou: " .. tostring(resultado)
    end
    return rel
end

return ExpansaoCaverna

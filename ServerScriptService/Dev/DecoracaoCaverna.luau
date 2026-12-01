--!strict

-- Decoração da caverna a partir do kit autoral (ServerStorage.Content.Props.Cave.KitDecoracaoCaverna)
-- e dos pontos criados por ExpansaoCaverna (CaveSector.ExpansaoCaverna.PontosDecoracao).
-- Uso (Edit mode, via MCP):
--   local Decoracao = require(game.ServerScriptService.Dev.DecoracaoCaverna)
--   print(Decoracao.Aplicar())   -- idempotente: recria CaveSector.DecoracaoCaverna
--   Decoracao.Remover()
-- Resultado reprodutível (Random com semente fixa). Contrato: Shared/Config/ConfiguracaoDecoracaoCaverna.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config.ConfiguracaoDecoracaoCaverna)
local Sobreposicao = require(script.Parent.SobreposicaoCaverna)

local DecoracaoCaverna = {}

type Relatorio = { [string]: any }

local SEMENTE = 20261126
local NOME_PASTA = "DecoracaoCaverna"
local ENTERRAR = { 0.15, 0.3 }
local ESCALA_ALEATORIA = { 0.8, 1.25 }
local DISTANCIA_CIRCULACAO = 6 -- Studs entre peça colidível e eixo de circulação.
local DISTANCIA_CHEFE = 10 -- Nenhuma peça (colidível ou não) a menos disto de EncounterSocket/porta de chefe.
local RAIO_ROTA = 5 -- Peças colidíveis ficam fora deste raio (XZ) dos trechos de rota de DiversidadeMina.
local DISTANCIA_PAREDE_CORREDOR = 3 -- Em corredor, peça de piso só é colidível encostada na parede.
local ROCHA_GRANDE = 1.0 -- Escala final acima da qual Rocha solta em corredor é descartada.
local ESCALA_MAX_ROCHA = 1.3 -- Teto para Rocha/RochaParede/Estalagmite.
local MARGEM_Y_ABAIXO, MARGEM_Y_ACIMA = 5, 15 -- Faixa Y das zonas: piso-5 até teto+15.
local MEIA_LARGURA_PECA = 1 -- Blockcast 2x5x2 -> meia largura 1.
local ALTURA_PECA = 5
local ESPACO_LUZES = 14
local LARGURA_MIN_TUNEL = 12
local MAX_EMISSORES = 80
local ALTURA_EMISSOR = 24
local PAUSA_A_CADA = 20
local TENTATIVAS_REPOSICAO = 3 -- Reposicionamentos antes de descartar por sobreposição.
local RAIO_REPOSICAO = 3 -- Studs (no plano da superfície) do ponto original.
local FATOR_ESPACO_ESPELEOTEMA = 1.5 -- Distância mínima entre espeleotemas = 1,5x o raio da maior.
local ESPELEOTEMAS: { [string]: boolean } = { Estalagmite = true, Estalactite = true }

local COLIDIVEIS: { [string]: boolean } = {
    CristalGrande = true,
    Rocha = true,
    RochaParede = true,
    Estalagmite = true,
}

local NOMES_CIRC = { "EncounterSocket", "PreviaPortasChefes", "PortaNevoaChefe" }
local PREFIXOS_CHEFE = { "EncounterSocket", "PortaNevoaChefe", "PreviaPortasChefes" }

-- Trechos de rota de Dev/DiversidadeMina (espaço local de origem = GalleryFloor * (0,1,156)).
-- Mantenha em sincronia com DiversidadeMina.Aplicar.
local function trechosDeRota(): { { Vector3 } }
    local v = Vector3.new
    local t: { { Vector3 } } = {}
    for _, lado in { -1, 1 } do
        local x = lado * 128
        table.insert(t, { v(lado * 16, 0, -50), v(x - lado * 12, 0, -50) })
        table.insert(t, { v(x, 0, -62), v(x, -8, if lado < 0 then -201 else -197) })
        table.insert(t, { v(lado * 16, 0, -235), v(x - lado * (if lado < 0 then 34 else 38), -8, -235) })
        table.insert(t, { v(x, 0, -50), v(x, 0, -62) })
        if lado < 0 then
            table.insert(t, { v(x, -8, -269), v(x, -12, -351) })
            table.insert(t, { v(x + 14, -12, -365), v(-14, -12, -365) })
            table.insert(t, { v(0, -12, -330), v(0, -12, -353) })
        else
            table.insert(t, { v(x, -8, -273), v(x, -12, -302) })
            table.insert(t, { v(78, -12, -317), v(x - 15, -12, -317) })
            table.insert(t, { v(x, -12, -332), v(x, -24, -385) })
            table.insert(t, { v(80, -24, -399), v(x - 14, -24, -399) })
            table.insert(t, { v(x, -24, -385), v(x, -24, -399) })
        end
    end
    return t
end
local PREFIXOS_CIRC = { "Escada", "Rampa", "Degrau", "Trilho", "Rail", "Track", "PortaNevoaChefe", "PreviaPortasChefes" }

type Zona = {
    nome: string,
    min: Vector3,
    max: Vector3,
    paleta: { string },
    volume: number,
}

type Cristal = { peca: MeshPart, tipo: string, escala: number, cor: Color3 }

local function raizes(): (Folder?, Instance, Instance)
    local rum = workspace:FindFirstChild("RUM_MVP")
    local caverna = rum and rum:FindFirstChild("CaveSector")
    assert(caverna, "Workspace.RUM_MVP.CaveSector ausente")
    local pasta = caverna:FindFirstChild(NOME_PASTA)
    return pasta :: Folder?, caverna, rum :: Instance
end

local function comeca(texto: string, prefixo: string): boolean
    return string.sub(texto, 1, #prefixo) == prefixo
end

local function obterKit(): Instance
    local atual: Instance? = ServerStorage
    for _, nome in { "Content", "Props", "Cave", "KitDecoracaoCaverna" } do
        atual = atual and atual:FindFirstChild(nome)
    end
    if not atual then
        error(
            "DecoracaoCaverna: kit ausente em ServerStorage.Content.Props.Cave.KitDecoracaoCaverna "
                .. "(importar o Model do asset "
                .. tostring(Config.KitModelo)
                .. " para esse caminho)",
            2
        )
    end
    return atual
end

-- Geometria -------------------------------------------------------------------------------------

local function aabbDe(raiz: Instance): (Vector3?, Vector3?)
    local mn: Vector3? = nil
    local mx: Vector3? = nil
    local lista = raiz:GetDescendants()
    table.insert(lista, raiz)
    for _, o in lista do
        if o:IsA("BasePart") then
            local cf, s = o.CFrame, o.Size
            local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
            local meio = Vector3.new(
                math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
                math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
                math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
            ) / 2
            local a, b = cf.Position - meio, cf.Position + meio
            mn = if mn then mn:Min(a) else a
            mx = if mx then mx:Max(b) else b
        end
    end
    return mn, mx
end

-- Distância de um ponto à caixa orientada de uma parte (0 se dentro).
local function distanciaAParte(ponto: Vector3, parte: BasePart): number
    local local_ = parte.CFrame:PointToObjectSpace(ponto)
    local meio = parte.Size / 2
    local fora = Vector3.new(
        math.max(math.abs(local_.X) - meio.X, 0),
        math.max(math.abs(local_.Y) - meio.Y, 0),
        math.max(math.abs(local_.Z) - meio.Z, 0)
    )
    return fora.Magnitude
end

local function coletarCirculacao(caverna: Instance, rum: Instance): { BasePart }
    local alvos: { BasePart } = {}
    local function adicionar(o: Instance)
        if o:IsA("BasePart") then
            table.insert(alvos, o)
        end
        for _, d in o:GetDescendants() do
            if d:IsA("BasePart") then
                table.insert(alvos, d)
            end
        end
    end
    local n = 0
    for _, o in rum:GetDescendants() do
        n += 1
        if n % 2000 == 0 then
            task.wait()
        end
        local nome = o.Name
        local casa = o:IsA("SpawnLocation") or table.find(NOMES_CIRC, nome) ~= nil
        if not casa then
            for _, p in PREFIXOS_CIRC do
                if comeca(nome, p) then
                    casa = true
                    break
                end
            end
        end
        if casa and (o:IsA("BasePart") or o:IsA("Model") or o:IsA("Folder")) then
            adicionar(o)
        end
    end
    return alvos
end

-- Partes e pontos de EncounterSocket / portas de chefe (zona de exclusão total).
local function coletarChefes(rum: Instance): ({ BasePart }, { Vector3 })
    local partes: { BasePart } = {}
    local pontos: { Vector3 } = {}
    local n = 0
    for _, o in rum:GetDescendants() do
        n += 1
        if n % 2000 == 0 then
            task.wait()
        end
        local casa = false
        for _, p in PREFIXOS_CHEFE do
            if comeca(o.Name, p) then
                casa = true
                break
            end
        end
        if not casa then
            continue
        end
        if o:IsA("BasePart") then
            table.insert(partes, o)
        elseif o:IsA("Attachment") then
            table.insert(pontos, o.WorldPosition)
        elseif o:IsA("Model") then
            local achou = false
            for _, d in o:GetDescendants() do
                if d:IsA("BasePart") then
                    table.insert(partes, d)
                    achou = true
                end
            end
            if not achou then
                table.insert(pontos, o:GetPivot().Position)
            end
        end
    end
    return partes, pontos
end

-- Distância horizontal (XZ) de um ponto a um segmento; também devolve a diferença de Y ao segmento.
local function distanciaASegmentoXZ(p: Vector3, a: Vector3, b: Vector3): (number, number)
    local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
    local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
    local len2 = ab:Dot(ab)
    local t = if len2 > 0 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
    local q = a:Lerp(b, t)
    return Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude, math.abs(p.Y - q.Y)
end

-- Zonas / regiões ----------------------------------------------------------------------------------

local PALETA_MISTA = { "Turquesa", "Ambar", "Violeta", "Turquesa" }

local function paletaDe(nome: string): { string }
    if nome == "CavernaDosCristais" then
        return { "Violeta", "Turquesa" }
    elseif nome == "JardimDosCristais" then
        return { "Turquesa" }
    elseif nome == "CamaraDasRuinas" then
        return { "Ambar" }
    elseif nome == "GaleriaDasEstalactites" then
        return { "Ambar", "Violeta" }
    end
    return PALETA_MISTA
end

local function coletarZonas(caverna: Instance): { Zona }
    local zonas: { Zona } = {}
    local function registrar(inst: Instance?)
        if not inst then
            return
        end
        local mn, mx = aabbDe(inst)
        if mn and mx then
            local d = mx - mn
            table.insert(zonas, {
                nome = inst.Name,
                min = mn,
                max = mx,
                paleta = paletaDe(inst.Name),
                volume = d.X * d.Y * d.Z,
            })
        end
    end
    local rede = caverna:FindFirstChild("RedeExploracao")
    if rede then
        for _, sala in rede:GetChildren() do
            if sala:IsA("Model") and sala:FindFirstChild("PisoCircular") then
                registrar(sala)
            end
        end
    end
    local expansao = caverna:FindFirstChild("ExpansaoCaverna")
    if expansao then
        registrar(expansao:FindFirstChild("CavernaDosCristais"))
        registrar(expansao:FindFirstChild("GaleriaDasEstalactites"))
    end
    registrar(caverna:FindFirstChild("MainGallery"))
    return zonas
end

local function zonaDoPonto(zonas: { Zona }, p: Vector3): Zona?
    local melhor: Zona? = nil
    for _, z in zonas do
        -- Contenção horizontal (XZ) com margem; Y amplo para pontos de teto não caírem fora da sala.
        local m = 3
        if
            p.X >= z.min.X - m
            and p.X <= z.max.X + m
            and p.Z >= z.min.Z - m
            and p.Z <= z.max.Z + m
            and p.Y >= z.min.Y - MARGEM_Y_ABAIXO
            and p.Y <= z.max.Y + MARGEM_Y_ACIMA
        then
            if not melhor or z.volume < melhor.volume then
                melhor = z
            end
        end
    end
    return melhor
end

-- Cor determinística por região: células de 18 studs dentro da zona alternam a paleta.
local function corRegiao(zona: Zona?, p: Vector3): string
    local paleta = if zona then zona.paleta else PALETA_MISTA
    if #paleta == 1 then
        return paleta[1]
    end
    local celula = if zona and zona.paleta ~= PALETA_MISTA then 18 else 45
    local idx = (math.floor(p.X / celula) * 7 + math.floor(p.Z / celula) * 13) % #paleta
    return paleta[idx + 1]
end

-- Escolha de peça ------------------------------------------------------------------------------------

local function escolherTipoPeca(rng: Random, tipo: string, sup: string): string
    local r = rng:NextNumber()
    if sup == "Piso" then
        if tipo == "Estalactite" then
            return if r < 0.65 then "Estalagmite" else "Rocha"
        elseif tipo == "CristalGrande" or tipo == "CristalPequeno" or tipo == "Rocha" or tipo == "Musgo" then
            return tipo
        end
        return "Rocha"
    elseif sup == "Teto" then
        if tipo == "CristalGrande" or tipo == "CristalPequeno" then
            return "CristalTeto"
        elseif tipo == "Musgo" then
            return "MusgoPendente"
        end
        if r < 0.7 then
            return "Estalactite"
        elseif r < 0.9 then
            return "CristalTeto"
        end
        return "MusgoPendente"
    end
    -- Parede
    if tipo == "Musgo" then
        return "Musgo"
    elseif tipo == "CristalPequeno" or tipo == "CristalGrande" then
        return "CristalPequeno"
    end
    return "RochaParede"
end

local function escolherModelo(rng: Random, kit: Instance, tipoPeca: string, cor: string): MeshPart?
    local nomes = (Config.Pecas :: any)[tipoPeca] :: { string }?
    if not nomes then
        return nil
    end
    local candidatos = nomes
    if string.sub(tipoPeca, 1, 7) == "Cristal" then
        local filtrados: { string } = {}
        for _, n in nomes do
            if string.find(n, cor, 1, true) then
                table.insert(filtrados, n)
            end
        end
        if #filtrados > 0 then
            candidatos = filtrados
        end
    end
    local nome = candidatos[rng:NextInteger(1, #candidatos)]
    local m = kit:FindFirstChild(nome, true)
    if m and m:IsA("MeshPart") then
        return m
    end
    return nil
end

local function aplicarEstilo(peca: MeshPart, tipoPeca: string, cor: string)
    if string.sub(tipoPeca, 1, 7) == "Cristal" then
        peca.Material = Config.Cristais.Material
        peca.Transparency = Config.Cristais.Transparencia
        peca.Color = (Config.Cristais.Cores :: any)[cor]
    elseif tipoPeca == "Rocha" or tipoPeca == "RochaParede" or tipoPeca == "Estalactite" or tipoPeca == "Estalagmite" then
        peca.Material = Config.Rochas.Material
        peca.Color = Config.Rochas.Cor
    else
        peca.Material = Config.Musgo.Material
        peca.Color = Config.Musgo.Cor
    end
end

local function baseOrtonormal(up: Vector3, giro: number): CFrame
    local ref = if math.abs(up.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
    local direita = ref:Cross(up).Unit
    return CFrame.fromMatrix(Vector3.zero, direita, up) * CFrame.Angles(0, giro, 0)
end

-- Cobertura de luz ----------------------------------------------------------------------------------
-- A iluminação interna isola a caverna do sol: onde nenhuma luz alcança fica preto. Em vez de luz
-- ambiente, adiciona fontes visíveis (lanternas em corredores, cristais pequenos em câmaras) até que a
-- fração de piso sem luz caia para FRACAO_ESCURA_ALVO (o resto fica propositalmente escuro).
-- Amostras de piso: grade própria (colunas de raycast + BFS de alcançabilidade a partir de sockets,
-- extração e spawns, como CorrecaoCenarioCaverna), uma amostra a cada ~8 studs. Não dependem dos
-- PontoDecoracao, então cobrem MainGallery e corredores antigos.
-- Colocação: câmara => cristal no piso; senão lanterna na parede (busca 18 studs) ou pendurada no teto.
-- Diagnóstico da versão anterior (fração 0,403, 23 fontes): amostras só de PontoDecoracao (sem pontos
-- na MainGallery), espaçamento 18 > raio coberto (anel morto em volta de cada fonte nova), parede só
-- até 12 studs, sem teto, e a primeira rodada sem candidato válido encerrava o laço inteiro.

local FRACAO_ESCURA_ALVO = 0.22
local PASSO_BFS = 4
local ESPACAMENTO_AMOSTRAS = 8
local FATOR_COBERTURA = 0.8 -- Coberto se distância < 0,8 × Range.
local ESPACO_FONTES_NOVAS = 10
local MAX_FONTES_NOVAS = 200
local MAX_RODADAS = 3000
local CANDIDATOS_POR_RODADA = 40
local GANHO_MINIMO = 3 -- Amostras novas cobertas abaixo disto: a fonte não vale a pena.
local ALTURA_LANTERNA = 6.5
local ALCANCE_PAREDE = 18
local ALCANCE_TETO = 40
local DESCIDA_TETO = 1.2 -- Lanterna pendurada fica tanto abaixo do teto.
local BONUS_CORREDOR = 1.5
local CELULA_INDICE = 12
local MARGEM_CAIXA = 10
local MAXIMO_COLUNAS = 60000
local MAXIMO_CELULAS = 250000
local RAIOS_POR_PAUSA = 1500
local SUBIDA_MAXIMA = 2.5
local NORMAL_MINIMA = 0.6
local ALTURA_LIVRE = 5
local ALCANCE_ORIGEM, RAIO_BUSCA_ORIGEM = 6, 3
local TRECHOS_ZONA = { "Trigger", "Zona", "Nevoa", "Hitbox" }
local DIRECOES_BFS = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
local LANTERNA = { cor = Color3.fromRGB(255, 170, 95), brilho = 1.2, alcance = 22 }

type Amostra = { pos: Vector3, zona: Zona?, coberta: boolean, tentada: boolean }

local function posicaoDaLuz(luz: PointLight): Vector3?
    local pai = luz.Parent
    if pai and pai:IsA("BasePart") then
        return pai.Position
    elseif pai and pai:IsA("Attachment") then
        return pai.WorldPosition
    end
    return nil
end

local function coletarLuzes(rum: Instance): { { pos: Vector3, alcance: number } }
    local luzes: { { pos: Vector3, alcance: number } } = {}
    for _, o in rum:GetDescendants() do
        if o:IsA("PointLight") and o.Enabled then
            local p = posicaoDaLuz(o)
            if p then
                table.insert(luzes, { pos = p, alcance = o.Range })
            end
        end
    end
    return luzes
end

local function fracaoEscura(amostras: { Amostra }): number
    local escuras = 0
    for _, a in amostras do
        if not a.coberta then
            escuras += 1
        end
    end
    return if #amostras > 0 then escuras / #amostras else 0
end

local function criarLanterna(
    molde: Instance?,
    pos: Vector3,
    normal: Vector3,
    pasta: Instance,
    pendurada: boolean
): Instance
    local lanterna: Instance
    if molde then
        lanterna = molde:Clone()
        for _, d in lanterna:GetDescendants() do
            if d:IsA("Light") then
                d:Destroy()
            end
        end
    else
        local p = Instance.new("Part")
        p.Size = Vector3.new(0.8, 1.4, 0.8)
        p.Material = Enum.Material.Neon
        p.Color = LANTERNA.cor
        lanterna = p
    end
    lanterna.Name = "LanternaCobertura"
    local alvoLuz: BasePart? = nil
    local lista = lanterna:GetDescendants()
    table.insert(lista, lanterna)
    for _, d in lista do
        if d:IsA("BasePart") then
            d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
            alvoLuz = alvoLuz or d
        end
    end
    if lanterna:IsA("Model") or lanterna:IsA("BasePart") then
        (lanterna :: any):PivotTo(if pendurada then CFrame.new(pos) else CFrame.lookAt(pos, pos + normal))
    end
    if alvoLuz then
        local luz = Instance.new("PointLight")
        luz.Color = LANTERNA.cor
        luz.Brightness = LANTERNA.brilho
        luz.Range = LANTERNA.alcance
        luz.Shadows = false -- Sombra dinâmica é gerida pelo cliente.
        luz.Parent = alvoLuz
    end
    lanterna.Parent = pasta
    return lanterna
end

local function contem(nome: string, trecho: string): boolean
    return string.find(string.lower(nome), string.lower(trecho), 1, true) ~= nil
end

-- Amostras de piso alcançável (colunas de raycast + BFS a partir de sockets/extração/spawns).
local function amostrarPiso(
    rum: Instance,
    caverna: Instance,
    excluir: { Instance },
    zonas: { Zona }
): ({ Amostra }, Relatorio)
    local ignorar = table.clone(excluir)
    for _, nome in { "SurfaceGround", "ExteriorPaisagismo", "Bases" } do
        local x = rum:FindFirstChild(nome)
        if x then
            table.insert(ignorar, x)
        end
    end
    for _, nome in { "PreviaPortasChefes", "PreviaSalasMina", "PreviaArenaGuardiao", "RUM_RuntimeDungeon" } do
        local x = workspace:FindFirstChild(nome)
        if x then
            table.insert(ignorar, x)
        end
    end
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(ignorar, jogador.Character)
        end
    end
    local visitadas = 0
    for _, o in rum:GetDescendants() do
        visitadas += 1
        if visitadas % 2000 == 0 then
            task.wait()
        end
        if o:IsA("BasePart") and o.CanCollide then
            local acima: Instance? = o
            local zona = false
            while acima and acima ~= rum and not zona do
                for _, trecho in TRECHOS_ZONA do
                    if contem(acima.Name, trecho) then
                        zona = true
                        break
                    end
                end
                acima = acima.Parent
            end
            if zona then
                table.insert(ignorar, o)
            end
        end
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignorar
    params.RespectCanCollide = true

    local origens: { Vector3 } = {}
    local function somar(o: Instance, apoio: boolean)
        if o:IsA("BasePart") then
            table.insert(origens, if apoio then o.Position - Vector3.new(0, o.Size.Y / 2, 0) else o.Position)
        end
    end
    for _, o in CollectionService:GetTagged("EncounterSocket") do
        if o:IsDescendantOf(workspace) then
            somar(o, true)
        end
    end
    for _, o in CollectionService:GetTagged("CaveExtractionZone") do
        if o:IsDescendantOf(workspace) then
            somar(o, true)
        end
    end
    for _, o in workspace:GetDescendants() do
        if o:IsA("SpawnLocation") then
            somar(o, true)
        end
    end

    local mn, mx = aabbDe(caverna)
    assert(mn and mx, "CaveSector sem peças")
    local minX, minZ = mn.X - MARGEM_CAIXA, mn.Z - MARGEM_CAIXA
    local topo, fundo = mx.Y + MARGEM_CAIXA, mn.Y - 10
    local largura, profundidade = mx.X - mn.X + 2 * MARGEM_CAIXA, mx.Z - mn.Z + 2 * MARGEM_CAIXA
    local passo = PASSO_BFS
    if (largura / passo) * (profundidade / passo) > MAXIMO_COLUNAS then
        passo = math.ceil(math.sqrt(largura * profundidade / MAXIMO_COLUNAS) * 10) / 10
    end
    local nx, nz = math.floor(largura / passo) + 1, math.floor(profundidade / passo) + 1
    local espaco = math.max(1, math.round(ESPACAMENTO_AMOSTRAS / passo))

    local raios, proximaPausa = 0, RAIOS_POR_PAUSA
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
            local x, z = minX + ix * passo, minZ + iz * passo
            local pisos: { number } = {}
            local y = topo
            for _ = 1, 60 do
                if y <= fundo or #pisos >= 30 then
                    break
                end
                local r = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, fundo - y, 0), params)
                contar(1)
                if not r then
                    break
                end
                local piso = r.Position.Y
                if r.Normal.Y > NORMAL_MINIMA then
                    local bloqueio = workspace:Blockcast(
                        CFrame.new(x, piso + 1.5, z),
                        Vector3.new(2, 0.2, 2),
                        Vector3.new(0, ALTURA_LIVRE - 1.6, 0),
                        params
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

    local visitado: { [number]: boolean } = {}
    local filaColuna: { number } = {}
    local filaNivel: { number } = {}
    local origensIgnoradas = 0
    for _, ponto in origens do
        local cx = math.round((ponto.X - minX) / passo)
        local cz = math.round((ponto.Z - minZ) / passo)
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
    local cabeca = 0
    local limiteAtingido = false
    while cabeca < #filaColuna do
        cabeca += 1
        if cabeca > MAXIMO_CELULAS then
            limiteAtingido = true
            break
        end
        local chave, nivel = filaColuna[cabeca], filaNivel[cabeca]
        local ix, iz = chave // nz, chave % nz
        local y = colunas[chave][nivel]
        local x, z = minX + ix * passo, minZ + iz * passo
        for _, direcao in DIRECOES_BFS do
            local jx, jz = ix + direcao.X, iz + direcao.Z
            if jx >= 0 and jx < nx and jz >= 0 and jz < nz then
                local chaveVizinha = jx * nz + jz
                local vizinha = colunas[chaveVizinha]
                if vizinha then
                    local pouso: number? = nil
                    for n, ny in vizinha do
                        if ny <= y + SUBIDA_MAXIMA + 1e-3 then
                            pouso = n
                            break
                        end
                    end
                    if pouso and not visitado[chaveVizinha * 32 + pouso] then
                        local bloqueado = workspace:Raycast(
                            Vector3.new(x, y + SUBIDA_MAXIMA, z),
                            direcao * passo,
                            params
                        ) ~= nil
                        contar(1)
                        if not bloqueado then
                            visitado[chaveVizinha * 32 + pouso] = true
                            table.insert(filaColuna, chaveVizinha)
                            table.insert(filaNivel, pouso)
                        end
                    end
                end
            end
        end
    end

    local amostras: { Amostra } = {}
    for i = 1, #filaColuna do
        local chave, nivel = filaColuna[i], filaNivel[i]
        local ix, iz = chave // nz, chave % nz
        if ix % espaco == 0 and iz % espaco == 0 then
            local p = Vector3.new(minX + ix * passo, colunas[chave][nivel], minZ + iz * passo)
            table.insert(amostras, { pos = p, zona = zonaDoPonto(zonas, p), coberta = false, tentada = false })
        end
    end
    return amostras,
        {
            passo = passo,
            colunas = totalColunas,
            celulasAlcancaveis = #filaColuna,
            origens = #origens,
            origensIgnoradas = origensIgnoradas,
            limiteAtingido = limiteAtingido,
        }
end

local function coberturaLuz(
    pasta: Folder,
    rum: Instance,
    pontos: Instance,
    kit: Instance,
    zonas: { Zona },
    chefePartes: { BasePart },
    chefePontos: { Vector3 },
    rng: Random
): Relatorio
    local amostras, relBfs = amostrarPiso(rum, pasta.Parent :: Instance, { pasta, pontos }, zonas)
    task.wait()
    -- Índice espacial (células de CELULA_INDICE studs em XZ) para cobrir/contar sem varrer tudo.
    local indice: { [number]: { Amostra } } = {}
    local function chaveCelula(cx: number, cz: number): number
        return (cx + 8192) * 16384 + (cz + 8192)
    end
    for _, a in amostras do
        local k = chaveCelula(math.floor(a.pos.X / CELULA_INDICE), math.floor(a.pos.Z / CELULA_INDICE))
        local lista = indice[k]
        if not lista then
            lista = {}
            indice[k] = lista
        end
        table.insert(lista, a)
    end
    local escuras = #amostras
    -- Percorre as amostras a menos de r de pos; aplica f (devolve true se a amostra conta).
    local function varrer(pos: Vector3, r: number, f: (Amostra) -> ())
        local c0x, c1x = math.floor((pos.X - r) / CELULA_INDICE), math.floor((pos.X + r) / CELULA_INDICE)
        local c0z, c1z = math.floor((pos.Z - r) / CELULA_INDICE), math.floor((pos.Z + r) / CELULA_INDICE)
        for cx = c0x, c1x do
            for cz = c0z, c1z do
                local lista = indice[chaveCelula(cx, cz)]
                if lista then
                    for _, a in lista do
                        if not a.coberta and (a.pos - pos).Magnitude < r then
                            f(a)
                        end
                    end
                end
            end
        end
    end
    local function cobrir(pos: Vector3, alcance: number)
        varrer(pos, alcance * FATOR_COBERTURA, function(a: Amostra)
            a.coberta = true
            escuras -= 1
        end)
    end
    local function ganhoEm(pos: Vector3, alcance: number): number
        local n = 0
        varrer(pos, alcance * FATOR_COBERTURA, function(_: Amostra)
            n += 1
        end)
        return n
    end
    local luzes = coletarLuzes(rum)
    for _, l in luzes do
        cobrir(l.pos, l.alcance)
    end
    local antes = fracaoEscura(amostras)

    local molde: Instance? = nil
    for _, o in rum:GetDescendants() do
        if o.Name == "LanternaEndorsed" and (o:IsA("Model") or o:IsA("BasePart")) then
            local tem = o:IsA("BasePart") or o:FindFirstChildWhichIsA("BasePart", true) ~= nil
            if tem then
                molde = o
                break
            end
        end
    end

    local pastaLuz = Instance.new("Folder")
    pastaLuz.Name = "CoberturaLuz"
    pastaLuz.Parent = pasta
    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances = { pasta, pontos }

    local novas: { Vector3 } = {}
    local porTipo: { [string]: number } = { Lanterna = 0, LanternaTeto = 0, Cristal = 0 }
    local rejeitadas = 0
    local rodadas = 0
    local meta = FRACAO_ESCURA_ALVO

    local function pertoDeChefe(p: Vector3): boolean
        for _, pt in chefePontos do
            if (pt - p).Magnitude <= DISTANCIA_CHEFE then
                return true
            end
        end
        for _, parte in chefePartes do
            if distanciaAParte(p, parte) <= DISTANCIA_CHEFE then
                return true
            end
        end
        return false
    end

    local total = #amostras
    local motivos: { [string]: number } = {}
    local porZona: { [string]: number } = {}
    local function rejeitar(a: Amostra, motivo: string)
        a.tentada = true
        rejeitadas += 1
        motivos[motivo] = (motivos[motivo] or 0) + 1
    end
    local up = Vector3.yAxis
    local raioLanterna = LANTERNA.alcance

    while total > 0 and #novas < MAX_FONTES_NOVAS and escuras / total > meta and rodadas < MAX_RODADAS do
        rodadas += 1
        if rodadas % 4 == 0 then
            task.wait()
        end
        -- Candidatas: amostras escuras ainda não descartadas (sorteio; varredura completa se rarear).
        local cands: { Amostra } = {}
        for _ = 1, 400 do
            if #cands >= CANDIDATOS_POR_RODADA then
                break
            end
            local a = amostras[rng:NextInteger(1, total)]
            if not a.coberta and not a.tentada then
                table.insert(cands, a)
            end
        end
        if #cands == 0 then
            for _, a in amostras do
                if not a.coberta and not a.tentada then
                    table.insert(cands, a)
                    if #cands >= CANDIDATOS_POR_RODADA then
                        break
                    end
                end
            end
            if #cands == 0 then
                break
            end
        end
        -- Melhor = maior ganho (amostras escuras cobertas); corredores (sem zona) pesam mais.
        local melhor: Amostra? = nil
        local melhorPontos = 0
        for _, c in cands do
            local ok = true
            for _, n in novas do
                if (n - c.pos).Magnitude < ESPACO_FONTES_NOVAS then
                    ok = false
                    break
                end
            end
            if not ok then
                rejeitar(c, "espacamento")
            elseif pertoDeChefe(c.pos) then
                rejeitar(c, "perto de chefe")
            else
                local ganho = ganhoEm(c.pos + up * 2, raioLanterna)
                if ganho < GANHO_MINIMO then
                    rejeitar(c, "ganho baixo")
                else
                    local pontosC = ganho * (if c.zona then 1 else BONUS_CORREDOR)
                    if pontosC > melhorPontos then
                        melhor, melhorPontos = c, pontosC
                    end
                end
            end
        end
        if not melhor then
            continue -- Todas as candidatas da rodada foram descartadas; sorteia outras.
        end

        local escolhida: Amostra = melhor
        local pos = escolhida.pos
        local colocada = false
        local tetoHit = workspace:Raycast(pos + up, up * ALCANCE_TETO, ray)
        local alturaTeto = if tetoHit then tetoHit.Position.Y - pos.Y else ALCANCE_TETO
        local origem = pos + up * math.clamp(alturaTeto - 1.5, 2, ALTURA_LANTERNA)

        local function lanternaNaParede(): boolean
            local alvo: RaycastResult? = nil
            for i = 0, 15 do
                local ang = i * math.pi / 8
                local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
                local h = workspace:Raycast(origem, dir * ALCANCE_PAREDE, ray)
                if
                    h
                    and math.abs(h.Normal.Y) < 0.5
                    and h.Instance.Transparency < 0.9
                    and (not alvo or h.Distance < alvo.Distance)
                then
                    alvo = h
                end
            end
            if not alvo then
                return false
            end
            local luzPos = alvo.Position + alvo.Normal * 0.2
            if pertoDeChefe(alvo.Position) or ganhoEm(luzPos, raioLanterna) < GANHO_MINIMO then
                return false
            end
            criarLanterna(molde, luzPos, alvo.Normal, pastaLuz, false)
            porTipo.Lanterna += 1
            cobrir(luzPos, raioLanterna)
            return true
        end

        local function lanternaNoTeto(): boolean
            if not tetoHit or tetoHit.Normal.Y > -0.5 or tetoHit.Instance.Transparency >= 0.9 or alturaTeto < 4 then
                return false
            end
            local luzPos = tetoHit.Position - up * DESCIDA_TETO
            if pertoDeChefe(luzPos) or ganhoEm(luzPos, raioLanterna) < GANHO_MINIMO then
                return false
            end
            criarLanterna(molde, luzPos, -up, pastaLuz, true)
            porTipo.Lanterna += 1
            porTipo.LanternaTeto += 1
            cobrir(luzPos, raioLanterna)
            return true
        end

        local function cristalNoPiso(): boolean
            local cor = corRegiao(escolhida.zona, pos)
            local modelo = escolherModelo(rng, kit, "CristalPequeno", cor)
            if not modelo then
                return false
            end
            local cfg = Config.Cristais.Luz.Grande
            local luzPos = pos + up * 2
            if ganhoEm(luzPos, cfg.Alcance) < GANHO_MINIMO then
                return false
            end
            local cristal = modelo:Clone()
            cristal.Name = "CristalCobertura"
            cristal.Anchored, cristal.CanCollide, cristal.CanQuery, cristal.CanTouch = true, false, false, false
            aplicarEstilo(cristal, "CristalPequeno", cor)
            cristal:PivotTo(CFrame.new(pos - up * 0.15) * baseOrtonormal(up, rng:NextNumber(0, math.pi * 2)))
            local luz = Instance.new("PointLight")
            luz.Color = cristal.Color
            luz.Brightness = cfg.Brilho
            luz.Range = cfg.Alcance
            luz.Shadows = false
            luz.Parent = cristal
            cristal.Parent = pastaLuz
            porTipo.Cristal += 1
            cobrir(luzPos, cfg.Alcance)
            return true
        end

        -- Câmara: cristal; depois parede e teto. Corredor: parede e teto.
        if melhor.zona then
            colocada = cristalNoPiso() or lanternaNaParede() or lanternaNoTeto()
        else
            colocada = lanternaNaParede() or lanternaNoTeto()
        end
        if colocada then
            table.insert(novas, pos)
            local nomeZona = if melhor.zona then melhor.zona.nome else "Corredor"
            porZona[nomeZona] = (porZona[nomeZona] or 0) + 1
            if not melhor.coberta then
                melhor.tentada = true -- A fonte cobriu outras amostras, não esta: não repetir.
            end
        else
            rejeitar(melhor, "sem parede/teto/kit")
        end
    end

    return {
        amostrasDePiso = total,
        pisoAlcancavel = relBfs,
        luzesExistentes = #luzes,
        fontesAdicionadas = porTipo,
        fontesPorZona = porZona,
        fracaoEscuraAntes = antes,
        fracaoEscuraDepois = fracaoEscura(amostras),
        metaFracaoEscura = meta,
        rodadas = rodadas,
        candidatasRejeitadas = rejeitadas,
        motivosRejeicao = motivos,
        moldeLanterna = molde ~= nil,
    }
end

-- API ------------------------------------------------------------------------------------------------

function DecoracaoCaverna.Remover(): boolean
    assert(not RunService:IsRunning(), "DecoracaoCaverna só roda em Edit mode")
    local pasta = raizes()
    if pasta then
        pasta:Destroy()
        return true
    end
    return false
end

function DecoracaoCaverna.Aplicar(): Relatorio
    assert(not RunService:IsRunning(), "DecoracaoCaverna só roda em Edit mode")
    local kit = obterKit()
    DecoracaoCaverna.Remover()
    local _, caverna, rum = raizes()
    local expansao = caverna:FindFirstChild("ExpansaoCaverna")
    local pontos = expansao and expansao:FindFirstChild("PontosDecoracao")
    assert(pontos, "ExpansaoCaverna.PontosDecoracao ausente; rode ExpansaoCaverna.Aplicar() antes")

    local rng = Random.new(SEMENTE)
    local pasta = Instance.new("Folder")
    pasta.Name = NOME_PASTA
    local pastaPecas = Instance.new("Folder")
    pastaPecas.Name = "Pecas"
    pastaPecas.Parent = pasta
    pasta.Parent = caverna

    local circulacao = coletarCirculacao(caverna, rum)
    task.wait()
    local zonas = coletarZonas(caverna)
    task.wait()
    local chefePartes, chefePontos = coletarChefes(rum)
    task.wait()
    local rotas: { { Vector3 } } = {}
    local galeria = caverna:FindFirstChild("MainGallery")
    local piso = galeria and galeria:FindFirstChild("GalleryFloor")
    if piso and piso:IsA("BasePart") then
        local origemRota = piso.CFrame * CFrame.new(0, 1, 156)
        for _, tr in trechosDeRota() do
            table.insert(rotas, { origemRota * tr[1], origemRota * tr[2] })
        end
    end

    local ray = RaycastParams.new()
    ray.FilterType = Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances = { pasta, pontos }

    -- Props do mapa (cristais, rochas, pilastras, arcos, caixas, trilhos, lanternas, ColunaRocha) + peças
    -- da própria decoração: alvo do teste de interpenetração.
    local props = Sobreposicao.ColetarProps(rum, { pasta, pontos })
    task.wait()
    local incluir: { Instance } = { pastaPecas }
    for _, p in props do
        table.insert(incluir, p)
    end
    local paramsSobre = Sobreposicao.Parametros(incluir)
    local naoColidiveis: { BasePart } = {}
    local espeleotemas: { { pos: Vector3, raio: number } } = {}

    local porTipo: { [string]: number } = {}
    local porPeca: { [string]: number } = {}
    local descartes: { [string]: number } = {}
    local cristais: { Cristal } = {}
    local total, contador = 0, 0

    local function descartar(motivo: string)
        descartes[motivo] = (descartes[motivo] or 0) + 1
    end

    for _, ponto in pontos:GetChildren() do
        if not (ponto:IsA("BasePart") and ponto.Name == "PontoDecoracao") then
            continue
        end
        contador += 1
        if contador % PAUSA_A_CADA == 0 then
            task.wait()
        end
        local tipo, sup, esc =
            ponto:GetAttribute("Tipo"), ponto:GetAttribute("Superficie"), ponto:GetAttribute("Escala")
        if type(tipo) ~= "string" or type(sup) ~= "string" or type(esc) ~= "number" then
            descartar("atributos inválidos")
            continue
        end
        local normal = ponto.CFrame.UpVector
        local origem = ponto.Position
        local zona = zonaDoPonto(zonas, origem)
        local cor = corRegiao(zona, origem)
        local tipoPeca = escolherTipoPeca(rng, tipo, sup)
        local modelo = escolherModelo(rng, kit, tipoPeca, cor)
        if not modelo then
            descartar("peça ausente no kit: " .. tipoPeca)
            continue
        end

        local enterrar = rng:NextNumber(ENTERRAR[1], ENTERRAR[2])
        local up = if sup == "Teto" then -normal else normal -- Teto: a peça pende para baixo.
        local escala = esc * rng:NextNumber(ESCALA_ALEATORIA[1], ESCALA_ALEATORIA[2])
        if tipoPeca == "CristalGrande" then
            escala = math.min(escala, Config.Cristais.EscalaMaximaGrande)
        elseif tipoPeca == "Rocha" or tipoPeca == "RochaParede" or tipoPeca == "Estalagmite" then
            escala = math.min(escala, ESCALA_MAX_ROCHA)
        end
        local giro = rng:NextNumber(0, math.pi * 2)
        local altPeca = ALTURA_PECA * math.max(escala, 1)
        local rngTentativa = Random.new(SEMENTE + contador) -- Reposicionamento não consome a semente principal.
        local virouNaoColidivel = false

        -- Assenta numa origem candidata ao longo de -normal e aplica as regras de exclusão.
        -- Devolve (motivo de descarte | nil, base, colidível, hit).
        local function avaliar(cand: Vector3, exigirHit: boolean): (string?, Vector3, boolean, RaycastResult?)
            virouNaoColidivel = false
            local hit = workspace:Raycast(cand + normal * 1.5, -normal * 4, ray)
            if exigirHit and not hit then
                return "reposicionamento sem superfície", cand, false, nil
            end
            local superficie = if hit then hit.Position else cand
            local base = superficie - normal * enterrar
            local colidivel = COLIDIVEIS[tipoPeca] == true

            -- Exclusão total (qualquer peça) perto de EncounterSocket e portas de chefe.
            local pertoChefe = false
            for _, h in { 0, altPeca / 2, altPeca } do
                local amostra = base + up * h
                for _, pt in chefePontos do
                    if (pt - amostra).Magnitude <= DISTANCIA_CHEFE then
                        pertoChefe = true
                        break
                    end
                end
                if not pertoChefe then
                    for _, p in chefePartes do
                        if distanciaAParte(amostra, p) <= DISTANCIA_CHEFE then
                            pertoChefe = true
                            break
                        end
                    end
                end
                if pertoChefe then
                    break
                end
            end
            if pertoChefe then
                return "perto de socket/porta de chefe (<10 studs)", base, colidivel, hit
            end

            -- Corredores (fora de qualquer zona de sala/câmara): piso colidível só encostado na parede.
            if colidivel and sup == "Piso" and not zona then
                local encostada = false
                local centro = base + up * 2
                for i = 0, 7 do
                    local ang = i * math.pi / 4
                    local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
                    local h = workspace:Raycast(centro, dir * DISTANCIA_PAREDE_CORREDOR, ray)
                    if h and math.abs(h.Normal.Y) < 0.5 then
                        encostada = true
                        break
                    end
                end
                if not encostada then
                    if tipoPeca == "Rocha" and escala > ROCHA_GRANDE then
                        return "rocha grande solta em corredor", base, colidivel, hit
                    end
                    colidivel = false
                    virouNaoColidivel = true
                end
            end

            if colidivel then
                local perto = false
                for _, p in circulacao do
                    for _, h in { 0, ALTURA_PECA / 2, ALTURA_PECA } do
                        if distanciaAParte(base + up * h, p) <= DISTANCIA_CIRCULACAO + MEIA_LARGURA_PECA then
                            perto = true
                            break
                        end
                    end
                    if perto then
                        break
                    end
                end
                if perto then
                    return "perto de circulação (<6 studs)", base, colidivel, hit
                end
                for _, tr in rotas do
                    local dxz, dy = distanciaASegmentoXZ(base, tr[1], tr[2])
                    if dxz <= RAIO_ROTA and dy <= ALTURA_PECA * 2 then
                        perto = true
                        break
                    end
                end
                if perto then
                    return "perto de waypoint de rota (<5 studs)", base, colidivel, hit
                end
                if sup == "Piso" and hit and hit.Instance:IsA("BasePart") then
                    local s = hit.Instance.Size
                    local ord = { s.X, s.Y, s.Z }
                    table.sort(ord)
                    local largura = ord[2] -- Laje fina: a largura é a dimensão intermediária.
                    local nomeP, nomePai =
                        hit.Instance.Name, if hit.Instance.Parent then hit.Instance.Parent.Name else ""
                    local tunel = comeca(nomePai, "Tunel") or comeca(nomeP, "Tunel") or nomeP == "PisoCorredor"
                    if tunel and largura < LARGURA_MIN_TUNEL then
                        return "piso de túnel estreito (<12)", base, colidivel, hit
                    end
                end
            end
            return nil, base, colidivel, hit
        end

        local motivo, base, colidivel, hit = avaliar(origem, false)
        if motivo then
            descartar(motivo)
            continue
        end

        local peca = modelo:Clone()
        local po = peca.PivotOffset
        peca.Size = peca.Size * escala
        peca.PivotOffset = CFrame.new(po.Position * escala) * po.Rotation
        peca.Anchored = true
        peca.CanTouch = false
        peca.Name = tipoPeca
        aplicarEstilo(peca, tipoPeca, cor)
        local function aplicarColisao(colide: boolean)
            -- CanQuery fica ligado durante a colocação para o teste de sobreposição enxergar a peça;
            -- as não colidíveis voltam a CanQuery=false ao final.
            peca.CanCollide, peca.CanQuery = colide, true
            if colide then
                pcall(function()
                    peca.CollisionFidelity = Enum.CollisionFidelity.Hull
                end)
            end
        end
        aplicarColisao(colidivel)
        peca:PivotTo(CFrame.new(base) * baseOrtonormal(up, giro))
        peca.Parent = pastaPecas

        -- Sobreposição: contra props do mapa e peças já colocadas (tolerância ~0,3 stud) e espaçamento
        -- mínimo entre espeleotemas (1,5x o raio da maior).
        local raio = math.max(peca.Size.X, peca.Size.Z) / 2
        local function conflita(b: Vector3, superficie: Instance?): boolean
            if ESPELEOTEMAS[tipoPeca] then
                for _, e in espeleotemas do
                    if (e.pos - b).Magnitude < FATOR_ESPACO_ESPELEOTEMA * math.max(e.raio, raio) then
                        return true
                    end
                end
            end
            local ignorar: { [Instance]: boolean } = { [peca] = true }
            if superficie then
                ignorar[superficie] = true
            end
            return Sobreposicao.Interpenetra(peca, paramsSobre, ignorar)
        end
        local livre = not conflita(base, if hit then hit.Instance else nil)
        if not livre then
            local ref = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
            local t1 = ref:Cross(normal).Unit
            local t2 = normal:Cross(t1)
            for _ = 1, TENTATIVAS_REPOSICAO do
                local ang = rngTentativa:NextNumber(0, math.pi * 2)
                local dist = rngTentativa:NextNumber(0.75, RAIO_REPOSICAO)
                local cand = origem + (t1 * math.cos(ang) + t2 * math.sin(ang)) * dist
                local m2, b2, c2, h2 = avaliar(cand, true)
                if not m2 then
                    peca:PivotTo(CFrame.new(b2) * baseOrtonormal(up, giro))
                    aplicarColisao(c2)
                    if not conflita(b2, if h2 then h2.Instance else nil) then
                        livre, base, colidivel, hit = true, b2, c2, h2
                        break
                    end
                end
            end
        end
        if not livre then
            peca:Destroy()
            descartar("sobreposicao")
            continue
        end
        if virouNaoColidivel then
            descartar("corredor: piso não encostado na parede (virou não colidível)")
        end
        if not colidivel then
            table.insert(naoColidiveis, peca)
        end
        if ESPELEOTEMAS[tipoPeca] then
            table.insert(espeleotemas, { pos = base, raio = raio })
        end

        total += 1
        porTipo[tipo] = (porTipo[tipo] or 0) + 1
        porPeca[tipoPeca] = (porPeca[tipoPeca] or 0) + 1
        if tipoPeca == "CristalGrande" or tipoPeca == "CristalTeto" then
            table.insert(cristais, { peca = peca, tipo = tipoPeca, escala = escala, cor = peca.Color })
        end
    end

    for _, p in naoColidiveis do
        p.CanQuery = false
    end

    -- Luzes: prioriza os maiores, com espaçamento mínimo e teto global.
    table.sort(cristais, function(a, b)
        return a.escala > b.escala
    end)
    local luzes: { Vector3 } = {}
    local semLuz = 0
    for _, c in cristais do
        if #luzes >= Config.Cristais.MaximoLuzes then
            semLuz += 1
            continue
        end
        local pos = c.peca.Position
        local livre = true
        for _, l in luzes do
            if (l - pos).Magnitude < ESPACO_LUZES then
                livre = false
                break
            end
        end
        if not livre then
            semLuz += 1
            continue
        end
        local cfg = if c.tipo == "CristalTeto" then Config.Cristais.Luz.Teto else Config.Cristais.Luz.Grande
        local luz = Instance.new("PointLight")
        luz.Color = c.cor
        luz.Brightness = cfg.Brilho
        luz.Range = cfg.Alcance
        luz.Shadows = false
        luz.Parent = c.peca
        table.insert(luzes, pos)
    end
    task.wait()

    -- Poeira: emissores em grade dentro dos volumes das zonas.
    local pastaPoeira = Instance.new("Folder")
    pastaPoeira.Name = "Poeira"
    pastaPoeira.Parent = pasta
    local P = Config.Poeira
    local d = P.DistanciaEntreEmissores
    local candidatos: { { centro: Vector3, tamanho: Vector3 } } = {}
    for _, z in zonas do
        local dim = z.max - z.min
        local altura = math.min(dim.Y, ALTURA_EMISSOR)
        local cy = z.min.Y + altura / 2 + 1
        local x0, x1 = z.min.X + 8, z.max.X - 8
        local z0, z1 = z.min.Z + 8, z.max.Z - 8
        local nx = math.max(1, math.floor((x1 - x0) / d) + 1)
        local nz = math.max(1, math.floor((z1 - z0) / d) + 1)
        for i = 0, nx - 1 do
            for j = 0, nz - 1 do
                local cx = if nx == 1 then (z.min.X + z.max.X) / 2 else x0 + i * d
                local cz = if nz == 1 then (z.min.Z + z.max.Z) / 2 else z0 + j * d
                table.insert(candidatos, {
                    centro = Vector3.new(cx, cy, cz),
                    tamanho = Vector3.new(math.min(d, dim.X), altura, math.min(d, dim.Z)),
                })
            end
        end
    end
    -- Embaralha de forma determinística e corta no limite.
    for i = #candidatos, 2, -1 do
        local j = rng:NextInteger(1, i)
        candidatos[i], candidatos[j] = candidatos[j], candidatos[i]
    end
    local emissores, forasDoAr = 0, 0
    local pontoParams = OverlapParams.new()
    pontoParams.FilterType = Enum.RaycastFilterType.Exclude
    pontoParams.FilterDescendantsInstances = { pasta }
    for _, c in candidatos do
        if emissores >= MAX_EMISSORES then
            break
        end
        if #workspace:GetPartBoundsInRadius(c.centro, 2, pontoParams) > 0 then
            forasDoAr += 1 -- Centro dentro de rocha/estrutura.
            continue
        end
        local e = Instance.new("Part")
        e.Name = "EmissorPoeira"
        e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow = true, false, false, false, false
        e.Transparency = 1
        e.Size = c.tamanho
        e.CFrame = CFrame.new(c.centro)
        local pe = Instance.new("ParticleEmitter")
        pe.Rate = P.Taxa
        pe.Lifetime = P.Vida
        pe.Size = NumberSequence.new(P.Tamanho)
        pe.Transparency = NumberSequence.new(P.Transparencia)
        pe.Speed = P.Velocidade
        pe.Color = ColorSequence.new(P.Cor)
        pe.LightEmission = P.LightEmission
        pe.LockedToPart = false
        pe.Acceleration = Vector3.zero
        pe.Drag = 0
        pe.SpreadAngle = Vector2.new(180, 180)
        pe.Shape = Enum.ParticleEmitterShape.Box
        pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
        pe.Parent = e
        e.Parent = pastaPoeira
        emissores += 1
        if emissores % PAUSA_A_CADA == 0 then
            task.wait()
        end
    end

    local coberturaRel = coberturaLuz(pasta, rum, pontos, kit, zonas, chefePartes, chefePontos, rng)

    return {
        coberturaLuz = coberturaRel,
        pecasCriadas = total,
        porTipoDePonto = porTipo,
        porPeca = porPeca,
        luzes = #luzes,
        cristaisSemLuz = semLuz,
        descartes = descartes,
        propsConsiderados = #props,
        emissores = emissores,
        emissoresForaDoAr = forasDoAr,
        zonas = #zonas,
        partesDeCirculacao = #circulacao,
    }
end

return DecoracaoCaverna

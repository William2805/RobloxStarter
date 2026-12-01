--!strict

-- Correção do cenário da caverna (somente Edit, idempotente). Uso, pela ordem:
--   local Correcao = require(game.ServerScriptService.Dev.CorrecaoCenarioCaverna)
--   local relatorio = Correcao.Aplicar()          -- colisão estrutural + remoção das placas
--   local resultado = Correcao.MedirBuracos()     -- DEPOIS de Aplicar (usa RespectCanCollide)
--   local resumo = Correcao.TamparBuracos(resultado)
--
-- MedirBuracos(origens?) detecta só buracos REAIS, por alcançabilidade: BFS de células
-- (coluna, nível de piso) a partir das origens; ver o bloco "Varredura de buracos".
--
-- ATENÇÃO (cache de require): em Edit o Studio cacheia o resultado de require. Depois de
-- qualquer mudança neste arquivo, para reexecutar é preciso clonar o ModuleScript (e dar
-- require no clone) ou reiniciar a sessão do Studio; senão roda a versão antiga.
--
-- Dois filtros de raycast: NAVEGAÇÃO (BFS; exclui SurfaceGround/ExteriorPaisagismo/Bases, usa
-- folga de Blockcast) e VOID (só exclui personagens, barreiras/colisores da correção e
-- zonas/gatilhos/névoa; sem folga). Cada borda da BFS é confirmada com raios para baixo
-- além dela (ver "3b"); qualquer acerto descarta a borda.
--
-- Geradores-fonte que reintroduzem o problema numa reconstrução (NÃO alterados aqui, pois
-- são invasivos): DiversidadeMina/ExpansaoMina/CaveRemake/VisualExpansion/PaisagismoExterior/
-- AcabamentoExterior/SubstituidorArvoresExterior criam malhas decorativas com
-- CanCollide=false. Após reconstruir o cenário, rode Aplicar() de novo.
-- Não faz parte do escopo: Bases (BaseSlot_XX.WorkshopVisual.Sign/BaseLabel), grama,
-- folhagem, arbustos, partículas, luzes, gatilhos e névoas.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CorrecaoCenarioCaverna = {}

export type Regra = {
    nome: string, -- Prefixo do nome da peça (ou de um ancestral, se herda).
    fidelidade: Enum.CollisionFidelity,
    aceitaCaixa: boolean, -- Se a caixa envolvente (fidelidade padrão) serve quando a fidelidade não pode ser alterada.
    herda: boolean?,
    escopo: string?, -- "Exterior" ou "Caverna"; nil = ambos.
}

export type Borda = {
    posicao: Vector3, -- Ponto médio entre a célula alcançável e o vizinho aberto (na altura do piso).
    direcao: Vector3, -- Sentido horizontal (unitário) do lado aberto.
}

export type Segmento = {
    direcao: Vector3,
    centro: Vector3, -- Meio do segmento, na altura do piso mais baixo dele.
    comprimento: number,
    bordas: number,
}

export type Estatisticas = {
    passo: number,
    colunas: number,
    celulas: number,
    alcancaveis: number,
    bordas: number,
    segmentos: number,
    bordasCandidatas: number, -- Bordas da BFS antes da confirmação.
    bordasDescartadasConfirmacao: number, -- Descartadas porque algum raio achou superfície.
    bordasVoid: number, -- Confirmadas como void real.
    origensUsadas: { string },
    origensIgnoradas: number,
    limiteAtingido: boolean,
}

export type Resultado = {
    bordas: { Borda },
    segmentos: { Segmento },
    estatisticas: Estatisticas,
}

local PRECISA = Enum.CollisionFidelity.PreciseConvexDecomposition
local CASCO = Enum.CollisionFidelity.Hull

local REGRAS: { Regra } = {
    { nome = "ParedeEstratificada", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "AbobadaGaleria", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "CristaisTurquesa", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "CristaisAmbar", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "ArcoRuina", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "ArcoMadeira", fidelidade = PRECISA, aceitaCaixa = false },
    { nome = "PilastraRuina", fidelidade = CASCO, aceitaCaixa = true },
    { nome = "MaoFrancesa", fidelidade = CASCO, aceitaCaixa = true },
    { nome = "Wood Crate", fidelidade = CASCO, aceitaCaixa = true, herda = true },
    { nome = "CaixaQuenty", fidelidade = CASCO, aceitaCaixa = true, herda = true },
    -- Postes de cristal: só estrutura e pedestal; ferragens e runas são detalhe pequeno.
    { nome = "EstruturaMadeira", fidelidade = CASCO, aceitaCaixa = true, escopo = "Exterior" },
    { nome = "PedestalPedra", fidelidade = CASCO, aceitaCaixa = true, escopo = "Exterior" },
}

-- Dormente e TrilhoFerro ficam de fora de propósito: são trilhos no chão e travariam o jogador.
local NOMES_EXCLUIDOS = { "Trigger", "Zona", "Nevoa", "Hitbox", "Spawn" }
local ALTURA_MINIMA_TRONCO = 4
local PASTA_COLISORES = "ColisoresCorrecao"
local PASTA_BARREIRAS = "BarreirasVoid"

local function tem(nome: string, trecho: string): boolean
    return string.find(string.lower(nome), string.lower(trecho), 1, true) ~= nil
end

local function raizes(): (Model, Instance, Instance)
    local rum = workspace:FindFirstChild("RUM_MVP")
    assert(rum and rum:IsA("Model"), "Workspace.RUM_MVP ausente")
    local caverna = rum:FindFirstChild("CaveSector")
    local exterior = rum:FindFirstChild("ExteriorPaisagismo")
    assert(caverna and exterior, "CaveSector/ExteriorPaisagismo ausentes")
    return rum, caverna, exterior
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

local function excluida(peca: BasePart): boolean
    if peca.Transparency >= 0.95 then
        return true
    end
    local objeto: Instance? = peca
    while objeto and objeto ~= workspace do
        for _, trecho in NOMES_EXCLUIDOS do
            if tem(objeto.Name, trecho) then
                return true
            end
        end
        if objeto.Name == PASTA_COLISORES or objeto.Name == PASTA_BARREIRAS then
            return true
        end
        objeto = objeto.Parent
    end
    local maior = math.max(peca.Size.X, peca.Size.Y, peca.Size.Z)
    return maior < 1
end

local function casar(peca: BasePart, raiz: Instance, escopo: string): Regra?
    for _, regra in REGRAS do
        if regra.escopo == nil or regra.escopo == escopo then
            local objeto: Instance? = peca
            while objeto and objeto ~= raiz do
                if string.sub(objeto.Name, 1, #regra.nome) == regra.nome then
                    return regra
                end
                if not regra.herda then
                    break
                end
                objeto = objeto.Parent
            end
        end
    end
    if escopo == "Exterior" and (tem(peca.Name, "Trunk") or tem(peca.Name, "Tronco")) then
        local ehArbusto = false
        local objeto: Instance? = peca
        while objeto and objeto ~= raiz do
            if string.sub(objeto.Name, 1, 4) == "Bush" then
                ehArbusto = true
            end
            objeto = objeto.Parent
        end
        if not ehArbusto and peca.Size.Y >= ALTURA_MINIMA_TRONCO then
            return { nome = "Tronco", fidelidade = CASCO, aceitaCaixa = true }
        end
    end
    return nil
end

local function removerPlacas(caverna: Instance): { string }
    local alvos: { Instance } = {}
    for _, objeto in caverna:GetDescendants() do
        if (objeto:IsA("Model") or objeto:IsA("BasePart")) and tem(objeto.Name, "Placa") then
            -- Só o ancestral mais alto: os filhos caem junto.
            local dentro = false
            local pai = objeto.Parent
            while pai and pai ~= caverna do
                if tem(pai.Name, "Placa") then
                    dentro = true
                    break
                end
                pai = pai.Parent
            end
            if not dentro then
                table.insert(alvos, objeto)
            end
        end
    end
    local removidas: { string } = {}
    for _, alvo in alvos do
        table.insert(removidas, alvo:GetFullName())
        alvo:Destroy()
    end
    return removidas
end

function CorrecaoCenarioCaverna.Aplicar(): { [string]: any }
    assert(not RunService:IsRunning(), "Correcao do cenario somente em Edit")
    local _, caverna, exterior = raizes()
    local ligadas, jaSolidas = 0, 0
    local fidelidadeAjustada = 0
    local porRegra: { [string]: number } = {}
    local pendentes: { string } = {}
    for _, par in { { caverna, "Caverna" }, { exterior, "Exterior" } } do
        local raiz, escopo = par[1] :: Instance, par[2] :: string
        for _, objeto in raiz:GetDescendants() do
            if objeto:IsA("BasePart") and not excluida(objeto) then
                local regra = casar(objeto, raiz, escopo)
                if regra then
                    local pronto = true
                    if objeto:IsA("MeshPart") and objeto.CollisionFidelity ~= regra.fidelidade then
                        local ok = pcall(function()
                            objeto.CollisionFidelity = regra.fidelidade
                        end)
                        if ok and objeto.CollisionFidelity == regra.fidelidade then
                            fidelidadeAjustada += 1
                        elseif not regra.aceitaCaixa then
                            -- Caixa envolvente bloquearia vãos de arcos/paredes: não liga colisão.
                            pronto = false
                            table.insert(pendentes, objeto:GetFullName())
                        end
                    end
                    if pronto then
                        if objeto:GetAttribute("CorrecaoCanCollideOriginal") == nil then
                            objeto:SetAttribute("CorrecaoCanCollideOriginal", objeto.CanCollide)
                        end
                        if objeto.CanCollide and objeto.CanQuery then
                            jaSolidas += 1
                        else
                            ligadas += 1
                        end
                        objeto.CanCollide, objeto.CanQuery = true, true
                        porRegra[regra.nome] = (porRegra[regra.nome] or 0) + 1
                    end
                end
            end
        end
    end
    local placas = removerPlacas(caverna)
    return {
        colisaoLigada = ligadas,
        jaSolidas = jaSolidas,
        fidelidadeAjustada = fidelidadeAjustada,
        porRegra = porRegra,
        -- Malhas que precisam de CollisionFidelity manual no Studio (não ganharam colisão).
        pendentesFidelidade = pendentes,
        placasRemovidas = placas,
    }
end

-- Varredura de buracos --------------------------------------------------------------------
-- 1. Grade sobre a caixa envolvente de CaveSector (+ margem). Por coluna, raycasts para baixo
--    multi-hit listam todos os pisos caminháveis (normal.Y > 0.6) com >= ALTURA_LIVRE livre.
-- 2. BFS sobre células (coluna, nível) a partir das origens. Vizinho alcançável: sobe <= 2.5
--    ou desce caindo em outro piso, e o trajeto (raycast a piso+2.5) não está bloqueado.
-- 3. Buraco real = célula alcançável cujo vizinho livre não tem piso abaixo (até a altura de
--    destruição). Bordas colineares contíguas viram segmentos (uma parede por segmento).

-- Configuração (ajuste aqui).
local PASSO = 3 -- Lado da célula (2 a 3 studs); aumenta sozinho se passar de MAXIMO_COLUNAS.
local MARGEM = 10 -- Margem da caixa de CaveSector.
local MAXIMO_COLUNAS = 60000
local MAXIMO_CELULAS = 250000 -- Limite de células na BFS (o resultado fica parcial se atingir).
local ALTURA_LIVRE = 5 -- Espaço livre mínimo acima do piso.
local NORMAL_MINIMA = 0.6
local SUBIDA_MAXIMA = 2.5
local MAXIMO_NIVEIS = 30 -- Por coluna (índice de célula usa base 32).
local MAXIMO_ACERTOS = 60 -- Raycasts por coluna.
local RAIOS_POR_PAUSA = 1500
local ALCANCE_ORIGEM = 6 -- Distância vertical máxima para encaixar uma origem num piso.
local RAIO_BUSCA_ORIGEM = 3 -- Colunas ao redor da origem.
local DIRECOES = {
    Vector3.new(1, 0, 0),
    Vector3.new(-1, 0, 0),
    Vector3.new(0, 0, 1),
    Vector3.new(0, 0, -1),
}
local TRECHOS_ZONA = { "Trigger", "Zona", "Nevoa", "Hitbox" }
local CONFIRMA_ALEM = { 0.75, 1.5, 3 } -- Studs além da borda, na direção dela.
local CONFIRMA_LATERAL = { -1, 0, 1 } -- Deslocamento lateral em studs.
local CONFIRMA_ALTURA = 3 -- Início dos raios acima do piso.

local function limiteQueda(): number
    local ok, altura = pcall(function()
        return workspace.FallenPartsDestroyHeight
    end)
    if ok and type(altura) == "number" and altura > -5000 then
        return altura
    end
    return -500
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

-- paraVoid = false: filtro de NAVEGAÇÃO (BFS), ignora SurfaceGround/ExteriorPaisagismo/Bases/prévia.
-- paraVoid = true: filtro de VOID, exclui só personagens, barreiras/colisores da correção e
-- zonas/gatilhos/névoa; qualquer outra superfície colidível conta como "não é void".
local function parametrosRaio(rum: Instance, paraVoid: boolean): RaycastParams
    local ignorar: { Instance } = {}
    local nomes = { PASTA_BARREIRAS, PASTA_COLISORES }
    if not paraVoid then
        table.insert(nomes, "SurfaceGround")
        table.insert(nomes, "ExteriorPaisagismo")
        table.insert(nomes, "Bases")
    end
    for _, nome in nomes do
        local item = rum:FindFirstChild(nome)
        if item then
            table.insert(ignorar, item)
        end
    end
    local previa = workspace:FindFirstChild("PreviaPortasChefes")
    if previa and not paraVoid then
        table.insert(ignorar, previa)
    end
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(ignorar, jogador.Character)
        end
    end
    -- Zonas/gatilhos sólidos (CanCollide ligado por engano) não podem contar como piso/parede.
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
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = ignorar
    parametros.RespectCanCollide = true
    return parametros
end

-- Origens padrão (documentadas): tag "EncounterSocket" (ExpansaoMina/NativeCave/WorldBuilder),
-- tag "CaveExtractionZone" (saída/entrada da caverna, NativeCave) e todo SpawnLocation do
-- Workspace (hub/bases). Posição de referência = base da peça. Origem fora da caixa é ignorada.
local function origensPadrao(): ({ Vector3 }, { string })
    local pontos: { Vector3 } = {}
    local fontes: { [string]: number } = {}
    local function somar(objeto: Instance, fonte: string)
        if objeto:IsA("BasePart") then
            table.insert(pontos, objeto.Position - Vector3.new(0, objeto.Size.Y / 2, 0))
            fontes[fonte] = (fontes[fonte] or 0) + 1
        end
    end
    for _, tag in { "EncounterSocket", "CaveExtractionZone" } do
        for _, objeto in CollectionService:GetTagged(tag) do
            if objeto:IsDescendantOf(workspace) then
                somar(objeto, "tag:" .. tag)
            end
        end
    end
    for _, objeto in workspace:GetDescendants() do
        if objeto:IsA("SpawnLocation") then
            somar(objeto, "SpawnLocation")
        end
    end
    local nomes: { string } = {}
    for fonte, n in fontes do
        table.insert(nomes, string.format("%s x%d", fonte, n))
    end
    table.sort(nomes)
    return pontos, nomes
end

-- Busca de pisos: devolve { y1 > y2 > ... } de uma coluna (X, Z).
local function pisosDaColuna(
    x: number,
    z: number,
    topo: number,
    fundo: number,
    parametros: RaycastParams,
    contadorRaios: { number }
): { number }
    local pisos: { number } = {}
    local y = topo
    for _ = 1, MAXIMO_ACERTOS do
        if y <= fundo or #pisos >= MAXIMO_NIVEIS then
            break
        end
        local resultado = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, fundo - y, 0), parametros)
        contadorRaios[1] += 1
        if not resultado then
            break
        end
        local piso = resultado.Position.Y
        if resultado.Normal.Y > NORMAL_MINIMA then
            -- Espaço livre acima: bloco de 2x0.2x2 a 1.5 do piso (folga de inclinação) até ALTURA_LIVRE.
            local bloqueio = workspace:Blockcast(
                CFrame.new(x, piso + 1.5, z),
                Vector3.new(2, 0.2, 2),
                Vector3.new(0, ALTURA_LIVRE - 1.6, 0),
                parametros
            )
            contadorRaios[1] += 1
            if not bloqueio then
                table.insert(pisos, piso)
            end
        end
        y = piso - 0.05
    end
    return pisos
end

function CorrecaoCenarioCaverna.MedirBuracos(origens: { Vector3 }?): Resultado
    assert(not RunService:IsRunning(), "Medicao somente em Edit")
    local rum, caverna = raizes()
    local parametros = parametrosRaio(rum, false)
    local parametrosVoid = parametrosRaio(rum, true)
    local fundoQueda = limiteQueda()

    local minimo, maximo = caixaCaverna(caverna)
    minimo -= Vector3.new(MARGEM, 0, MARGEM)
    maximo += Vector3.new(MARGEM, MARGEM, MARGEM)
    local topo = maximo.Y
    local fundo = fundoQueda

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

    -- 1. Colunas e níveis.
    local colunas: { [number]: { number } } = {}
    local totalColunas = 0
    local raios = { 0 }
    local proximaPausa = RAIOS_POR_PAUSA
    for ix = 0, nx - 1 do
        for iz = 0, nz - 1 do
            local pisos = pisosDaColuna(centroX(ix), centroZ(iz), topo, fundo, parametros, raios)
            if #pisos > 0 then
                colunas[ix * nz + iz] = pisos
                totalColunas += 1
            end
            if raios[1] >= proximaPausa then
                proximaPausa = raios[1] + RAIOS_POR_PAUSA
                task.wait()
            end
        end
    end

    -- 2. Origens.
    local nomesOrigem: { string } = {}
    local pontosOrigem: { Vector3 }
    if origens then
        pontosOrigem = origens
        table.insert(nomesOrigem, string.format("explicitas x%d", #origens))
    else
        pontosOrigem, nomesOrigem = origensPadrao()
    end

    local visitado: { [number]: boolean } = {}
    local filaColuna: { number } = {}
    local filaNivel: { number } = {}
    local ignoradas = 0
    for _, ponto in pontosOrigem do
        local cx = math.round((ponto.X - minimo.X) / passo)
        local cz = math.round((ponto.Z - minimo.Z) / passo)
        local melhorChave, melhorNivel, melhorDelta = nil :: number?, 0, ALCANCE_ORIGEM
        for dx = -RAIO_BUSCA_ORIGEM, RAIO_BUSCA_ORIGEM do
            for dz = -RAIO_BUSCA_ORIGEM, RAIO_BUSCA_ORIGEM do
                local ix, iz = cx + dx, cz + dz
                if ix >= 0 and ix < nx and iz >= 0 and iz < nz then
                    local pisos = colunas[ix * nz + iz]
                    if pisos then
                        for nivel, y in pisos do
                            local delta = math.abs(y - ponto.Y)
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
            ignoradas += 1
        end
    end

    -- 3. BFS.
    -- Borda bruta: linha = índice da coluna ao longo da qual o segmento corre (ver agrupamento).
    type BordaBruta = { dir: number, linha: number, ao: number, y: number }
    local brutas: { BordaBruta } = {}
    local cabeca = 1
    local alcancaveis = 0
    local limiteAtingido = false
    while cabeca <= #filaColuna do
        local chave, nivel = filaColuna[cabeca], filaNivel[cabeca]
        cabeca += 1
        alcancaveis += 1
        if alcancaveis > MAXIMO_CELULAS then
            limiteAtingido = true
            break
        end
        local ix, iz = chave // nz, chave % nz
        local y = (colunas[chave] :: { number })[nivel]
        local x, z = centroX(ix), centroZ(iz)
        for indice, direcao in DIRECOES do
            local jx, jz = ix + direcao.X, iz + direcao.Z
            local pousoNivel: number? = nil
            local vizinha: { number }? = nil
            local chaveVizinha = jx * nz + jz
            if jx >= 0 and jx < nx and jz >= 0 and jz < nz then
                vizinha = colunas[chaveVizinha]
                if vizinha then
                    for n, ny in vizinha do -- Decrescente: o primeiro <= y+2.5 é o pouso.
                        if ny <= y + SUBIDA_MAXIMA + 1e-3 then
                            pousoNivel = n
                            break
                        end
                    end
                end
            end
            local bloqueado = workspace:Raycast(
                Vector3.new(x, y + SUBIDA_MAXIMA, z),
                direcao * passo,
                parametros
            ) ~= nil
            raios[1] += 1
            if not bloqueado then
                if pousoNivel then
                    local id = chaveVizinha * 32 + pousoNivel
                    if not visitado[id] then
                        visitado[id] = true
                        table.insert(filaColuna, chaveVizinha)
                        table.insert(filaNivel, pousoNivel)
                    end
                else
                    -- Sem piso até a altura de destruição (a varredura vai até `fundo`).
                    -- Linha do segmento: direção ±X -> coluna ix (corre em z); ±Z -> iz (corre em x).
                    local linha = if direcao.X ~= 0 then ix else iz
                    local ao = if direcao.X ~= 0 then iz else ix
                    table.insert(brutas, { dir = indice, linha = linha, ao = ao, y = y })
                end
            end
            if raios[1] >= proximaPausa then
                proximaPausa = raios[1] + RAIOS_POR_PAUSA
                task.wait()
            end
        end
    end

    -- 3b. Confirmação por borda com o filtro de VOID (sem folga, sem exclusões de cenário):
    -- raios para baixo a 0.75/1.5/3 studs além da borda e a 0/±1 stud lateral, de piso+3 até
    -- a altura de destruição. Só é void se TODOS errarem; qualquer acerto descarta a borda.
    local function posicaoBorda(b: BordaBruta): Vector3
        local direcao = DIRECOES[b.dir]
        local ix = if direcao.X ~= 0 then b.linha else b.ao
        local iz = if direcao.X ~= 0 then b.ao else b.linha
        return Vector3.new(centroX(ix), b.y, centroZ(iz)) + direcao * (passo / 2)
    end
    local function confirmaVoid(b: BordaBruta): boolean
        local direcao = DIRECOES[b.dir]
        local base = posicaoBorda(b)
        local lateral = Vector3.new(direcao.Z, 0, direcao.X)
        local yInicio = b.y + CONFIRMA_ALTURA
        for _, alem in CONFIRMA_ALEM do
            for _, lado in CONFIRMA_LATERAL do
                local origem = base + direcao * alem + lateral * lado
                local origemRaio = Vector3.new(origem.X, yInicio, origem.Z)
                local acerto = workspace:Raycast(origemRaio, Vector3.new(0, fundoQueda - yInicio, 0), parametrosVoid)
                raios[1] += 1
                if acerto then
                    return false
                end
            end
        end
        return true
    end
    local candidatas = #brutas
    local confirmadas: { BordaBruta } = {}
    for _, b in brutas do
        if confirmaVoid(b) then
            table.insert(confirmadas, b)
        end
        if raios[1] >= proximaPausa then
            proximaPausa = raios[1] + RAIOS_POR_PAUSA
            task.wait()
        end
    end
    local descartadas = candidatas - #confirmadas

    -- 4. Segmentos: mesma direção e linha, índices contíguos e piso a <= 2.5 do anterior.
    -- Só bordas confirmadas entram; segmentos curtos (< 3 studs) que sobrevivem à confirmação
    -- são void real e ficam (os falsos já foram descartados borda a borda).
    local grupos: { [string]: { BordaBruta } } = {}
    for _, b in confirmadas do
        local k = b.dir .. ":" .. b.linha
        local lista = grupos[k] or {}
        grupos[k] = lista
        table.insert(lista, b)
    end
    local bordas: { Borda } = {}
    local segmentos: { Segmento } = {}
    for _, lista in grupos do
        table.sort(lista, function(a, b)
            return a.ao < b.ao
        end)
        local inicio = 1
        for i = 1, #lista do
            local b = lista[i]
            table.insert(bordas, { posicao = posicaoBorda(b), direcao = DIRECOES[b.dir] })
            local ultimo = i == #lista
            if not ultimo then
                local proximo = lista[i + 1]
                ultimo = proximo.ao ~= b.ao + 1 or math.abs(proximo.y - b.y) > SUBIDA_MAXIMA
            end
            if ultimo then
                local primeiro = lista[inicio]
                local pa, pb = posicaoBorda(primeiro), posicaoBorda(b)
                local menorY = math.huge
                for k = inicio, i do
                    menorY = math.min(menorY, lista[k].y)
                end
                table.insert(segmentos, {
                    direcao = DIRECOES[b.dir],
                    centro = Vector3.new((pa.X + pb.X) / 2, menorY, (pa.Z + pb.Z) / 2),
                    comprimento = (i - inicio + 1) * passo,
                    bordas = i - inicio + 1,
                })
                inicio = i + 1
            end
        end
    end

    return {
        bordas = bordas,
        segmentos = segmentos,
        estatisticas = {
            passo = passo,
            colunas = totalColunas,
            celulas = #filaColuna,
            alcancaveis = alcancaveis,
            bordas = #bordas,
            segmentos = #segmentos,
            bordasCandidatas = candidatas,
            bordasDescartadasConfirmacao = descartadas,
            bordasVoid = #confirmadas,
            origensUsadas = nomesOrigem,
            origensIgnoradas = ignoradas,
            limiteAtingido = limiteAtingido,
        },
    }
end

local ALTURA_BARREIRA = 12
local ESPESSURA_BARREIRA = 1

-- Fecha cada segmento de borda real com uma parede invisível (Folder BarreirasVoid), logo
-- fora da última célula alcançável. Recria a pasta a cada chamada (idempotente).
function CorrecaoCenarioCaverna.TamparBuracos(resultado: Resultado): { [string]: number }
    assert(not RunService:IsRunning(), "Barreiras somente em Edit")
    local rum = raizes()
    local pasta = obterPasta(rum, PASTA_BARREIRAS)
    pasta:ClearAllChildren()
    local criadas = 0
    for _, segmento in resultado.segmentos do
        local centro = segmento.centro
            + segmento.direcao * (ESPESSURA_BARREIRA / 2)
            + Vector3.new(0, ALTURA_BARREIRA / 2 - 1, 0)
        local parede = Instance.new("Part")
        parede.Name = "BarreiraVoid"
        parede.Size = Vector3.new(segmento.comprimento, ALTURA_BARREIRA, ESPESSURA_BARREIRA)
        parede.CFrame = CFrame.lookAt(centro, centro + segmento.direcao)
        parede.Anchored = true
        parede.Transparency = 1
        parede.CanCollide = true
        parede.CanQuery = false
        parede.CanTouch = false
        parede.CastShadow = false
        parede.Parent = pasta
        criadas += 1
    end
    return { barreirasCriadas = criadas, bordas = resultado.estatisticas.bordas }
end

-- Transições de boca ---------------------------------------------------------------------
-- Para cada uma das 4 bordas de cada PisoDaBoca, amostra ao longo da borda (a cada PASSO_BORDA)
-- a superfície caminhável vizinha logo além (<= ALCANCE_VIZINHA). Trechos contíguos com desnível
-- > DESNIVEL_MINIMO e a mesma vizinha viram UMA lâmina inclinada (Part, mesmo material/cor,
-- colisão) cobrindo todo o trecho (largura = trecho + 0,5), do topo do piso alto até a superfície
-- baixa, a INCLINACAO_TRANSICAO (<= 30 graus). Não move piso nem rampa. Recria a pasta
-- TransicoesBocas a cada chamada (idempotente).
local PASTA_TRANSICOES = "TransicoesBocas"
local DESNIVEL_MINIMO = 0.6
local INCLINACAO_TRANSICAO = math.rad(25) -- Máximo permitido: 30 graus.
local FOLGA_BORDA = 3 -- Distância horizontal máxima entre a borda do piso e a rampa.
local PASSO_BORDA = 2 -- Passo da amostragem ao longo da borda.
local ALCANCE_VIZINHA = 3 -- Distância máxima além da borda para achar a vizinha.
local PASSO_BUSCA = 0.25
local ALCANCE_BUSCA = 40
local ESPESSURA_TRANSICAO = 1

local NORMAL_MINIMA_RAMPA = 0.3
local NORMAL_MINIMA_PISO = 0.7 -- Piso caminhável: normal superior ~vertical.

local function alturaRampa(
    _rampa: BasePart,
    params: RaycastParams,
    x: number,
    z: number,
    yAlto: number,
    normalMinima: number
): number?
    local acerto = workspace:Raycast(Vector3.new(x, yAlto, z), Vector3.new(0, -200, 0), params)
    return if acerto and acerto.Normal.Y > normalMinima then acerto.Position.Y else nil
end

-- Caixa alinhada aos eixos que envolve a peça.
local function caixaMundo(peca: BasePart): (Vector3, Vector3)
    local cf, tam = peca.CFrame, peca.Size / 2
    local minimo = Vector3.new(math.huge, math.huge, math.huge)
    local maximo = -minimo
    for _, sx in { -1, 1 } do
        for _, sy in { -1, 1 } do
            for _, sz in { -1, 1 } do
                local p = cf * Vector3.new(sx * tam.X, sy * tam.Y, sz * tam.Z)
                minimo, maximo = minimo:Min(p), maximo:Max(p)
            end
        end
    end
    return minimo, maximo
end

-- Vizinha caminhável: Piso*, Rampa*, Floor*, GalleryFloor, PisoCorredor etc.
local function ehCaminhavel(nome: string): boolean
    return string.sub(nome, 1, 4) == "Piso"
        or string.sub(nome, 1, 5) == "Rampa"
        or string.sub(nome, 1, 5) == "Floor"
        or string.find(nome, "Floor", 1, true) ~= nil
end

type Candidata = {
    parte: BasePart,
    minimo: Vector3,
    maximo: Vector3,
    params: RaycastParams,
    normalMinima: number,
}

type Amostra = {
    s: number, -- Posição ao longo da borda (eixo local, a partir do centro).
    viz: Candidata?,
    d: number, -- Distância horizontal além da borda até a vizinha.
    des: number, -- Altura da vizinha menos topo do piso na borda.
}

-- Bordas do piso no espaço local: nome, eixo (X = borda perpendicular a X) e lado.
local BORDAS = {
    { nome = "+X", eixoX = true, lado = 1 },
    { nome = "-X", eixoX = true, lado = -1 },
    { nome = "+Z", eixoX = false, lado = 1 },
    { nome = "-Z", eixoX = false, lado = -1 },
}

-- Primeira superfície caminhável além da borda (distâncias crescentes até ALCANCE_VIZINHA).
-- Entre candidatas na mesma distância, a de altura mais próxima do topo da borda.
local function vizinhaAlem(candidatas: { Candidata }, borda: Vector3, dir: Vector3): (Candidata?, number, number)
    local distancias: { number } = {}
    local d = 0.25
    while d < ALCANCE_VIZINHA do
        table.insert(distancias, d)
        d += 0.5
    end
    table.insert(distancias, ALCANCE_VIZINHA)
    for _, dist in distancias do
        local p = borda + dir * dist
        local melhor: Candidata? = nil
        local melhorAltura = 0
        for _, c in candidatas do
            if p.X >= c.minimo.X and p.X <= c.maximo.X and p.Z >= c.minimo.Z and p.Z <= c.maximo.Z then
                local altura = alturaRampa(c.parte, c.params, p.X, p.Z, c.maximo.Y + 5, c.normalMinima)
                if altura and (not melhor or math.abs(altura - borda.Y) < math.abs(melhorAltura - borda.Y)) then
                    melhor, melhorAltura = c, altura
                end
            end
        end
        if melhor then
            return melhor, dist, melhorAltura
        end
    end
    return nil, 0, 0
end

function CorrecaoCenarioCaverna.NivelarBocas(): { [string]: any }
    local _, caverna = raizes()
    obterPasta(caverna, PASTA_TRANSICOES):Destroy()
    local pasta = obterPasta(caverna, PASTA_TRANSICOES)
    local inclinacaoTan = math.tan(INCLINACAO_TRANSICAO)

    local pisos: { BasePart } = {}
    local rampas: { BasePart } = {}
    for _, objeto in caverna:GetDescendants() do
        if objeto:IsA("BasePart") and not objeto:IsDescendantOf(pasta) then
            if objeto.Name == "PisoDaBoca" then
                table.insert(pisos, objeto)
            elseif ehCaminhavel(objeto.Name) and objeto.Size.Y < 40 then
                table.insert(rampas, objeto)
            end
        end
    end

    -- Vizinhas candidatas (com filtro de raycast próprio, só a peça).
    local candidatas: { Candidata } = {}
    for _, rampa in rampas do
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = { rampa }
        params.RespectCanCollide = false
        local minimo, maximo = caixaMundo(rampa)
        table.insert(candidatas, {
            parte = rampa,
            minimo = minimo,
            maximo = maximo,
            params = params,
            normalMinima = if string.sub(rampa.Name, 1, 5) == "Rampa" then NORMAL_MINIMA_RAMPA else NORMAL_MINIMA_PISO,
        })
    end

    local criadas: { string } = {}
    local trechosPorBorda: { [string]: number } = {}
    local amostrasSemDesnivel, semConvergencia = 0, 0
    for _, piso in pisos do
        local metade = piso.Size / 2
        local pMin, pMax = caixaMundo(piso)
        local proximas: { Candidata } = {}
        for _, c in candidatas do
            if
                c.parte ~= piso
                and c.minimo.X <= pMax.X + FOLGA_BORDA
                and c.maximo.X >= pMin.X - FOLGA_BORDA
                and c.minimo.Z <= pMax.Z + FOLGA_BORDA
                and c.maximo.Z >= pMin.Z - FOLGA_BORDA
            then
                table.insert(proximas, c)
            end
        end
        if #proximas == 0 then
            continue
        end

        for _, borda in BORDAS do
            local eixoX, lado = borda.eixoX, borda.lado
            local meia = (if eixoX then piso.Size.Z else piso.Size.X) / 2
            local localDir = if eixoX then Vector3.new(lado, 0, 0) else Vector3.new(0, 0, lado)
            local dir = (piso.CFrame:VectorToWorldSpace(localDir) * Vector3.new(1, 0, 1)).Unit
            local function pontoBorda(s: number): Vector3
                local local3 = if eixoX
                    then Vector3.new(lado * metade.X, metade.Y, s)
                    else Vector3.new(s, metade.Y, lado * metade.Z)
                return piso.CFrame * local3
            end

            -- Amostras ao longo da borda (inclui as duas pontas).
            local amostras: { Amostra } = {}
            local s = -meia
            local posicoes: { number } = {}
            while s < meia - 1e-3 do
                table.insert(posicoes, s)
                s += PASSO_BORDA
            end
            table.insert(posicoes, meia)
            for _, pos in posicoes do
                local a = pontoBorda(pos)
                local viz, d, altura = vizinhaAlem(proximas, a, dir)
                table.insert(amostras, { s = pos, viz = viz, d = d, des = altura - a.Y })
            end

            local function valida(am: Amostra): boolean
                if not am.viz then
                    return false
                end
                if math.abs(am.des) <= DESNIVEL_MINIMO then
                    amostrasSemDesnivel += 1
                    return false
                end
                -- Par PisoDaBoca-PisoDaBoca: só a lâmina que sai do piso mais alto.
                return not (am.viz.parte.Name == "PisoDaBoca" and am.des > 0)
            end

            local function criarTrecho(i0: number, i1: number)
                local ref = amostras[(i0 + i1) // 2]
                local viz = ref.viz :: Candidata
                local sinal = if ref.des > 0 then 1 else -1
                local dMin = math.huge
                for k = i0, i1 do
                    dMin = math.min(dMin, amostras[k].d)
                end
                local s0 = math.max(amostras[i0].s - PASSO_BORDA / 2, -meia)
                local s1 = math.min(amostras[i1].s + PASSO_BORDA / 2, meia)
                local largura = (s1 - s0) + 0.5
                local a = pontoBorda((s0 + s1) / 2)
                local desnivel = ref.des

                -- Avança a partir da vizinha até a lâmina cruzar a superfície dela.
                local fim: number? = nil
                local ultimo = dMin
                local alturaFim: number? = nil
                local t = dMin
                while t <= ALCANCE_BUSCA do
                    local ponto = a + dir * t
                    local altura =
                        alturaRampa(viz.parte, viz.params, ponto.X, ponto.Z, viz.maximo.Y + 5, viz.normalMinima)
                    if not altura then
                        if t > dMin + 2 then
                            break
                        end
                    else
                        ultimo = t
                        alturaFim = altura
                        local diff = (a.Y + sinal * t * inclinacaoTan) - altura
                        if diff * sinal >= 0 then
                            fim = t
                            break
                        end
                    end
                    t += PASSO_BUSCA
                end
                if not fim then
                    semConvergencia += 1
                    fim = ultimo
                    alturaFim = nil -- Sem cruzamento: mantém a inclinação fixa (<= 30 graus).
                end
                local comprimentoH = math.max(fim :: number, 0.5)
                -- Ponta alta rente ao piso alto e ponta baixa rente à superfície baixa (sem degrau).
                local yFinal = a.Y + sinal * comprimentoH * inclinacaoTan
                if alturaFim then
                    yFinal = alturaFim
                end
                local b = a + dir * comprimentoH
                b = Vector3.new(b.X, yFinal, b.Z)
                local f = (b - a).Unit
                local direita = f:Cross(Vector3.yAxis).Unit
                local cima = (-f):Cross(direita)
                local extra = 0.4 -- Sobra só na ponta BAIXA (fica abaixo da superfície, sem fresta).
                local p1, p2 = a, b
                if sinal > 0 then
                    p1 = a - f * extra -- a é a ponta baixa.
                else
                    p2 = b + f * extra -- b é a ponta baixa.
                end
                local comprimento = (p2 - p1).Magnitude
                local centro = (p1 + p2) / 2 - cima * ESPESSURA_TRANSICAO / 2
                local lamina = Instance.new("Part")
                lamina.Name = "TransicaoBoca"
                lamina.Size = Vector3.new(largura, ESPESSURA_TRANSICAO, comprimento)
                lamina.CFrame = CFrame.fromMatrix(centro, direita, cima, -f)
                lamina.Anchored = true
                lamina.CanCollide = true
                lamina.CanQuery = true
                lamina.CanTouch = false
                lamina.Material = piso.Material
                lamina.Color = piso.Color
                lamina:SetAttribute("Piso", piso:GetFullName())
                lamina:SetAttribute("Rampa", viz.parte:GetFullName())
                lamina:SetAttribute("Borda", borda.nome)
                lamina:SetAttribute("Desnivel", desnivel)
                lamina.Parent = pasta
                local chave = string.format("%s [%s]", piso:GetFullName(), borda.nome)
                trechosPorBorda[chave] = (trechosPorBorda[chave] or 0) + 1
                table.insert(
                    criadas,
                    string.format(
                        "%s [%s] -> %s (desnivel %.2f, largura %.1f)",
                        piso:GetFullName(),
                        borda.nome,
                        viz.parte.Name,
                        desnivel,
                        largura
                    )
                )
            end

            -- Agrupa amostras contíguas: mesma vizinha e mesmo sentido do desnível.
            local inicio: number? = nil
            for i = 1, #amostras + 1 do
                local atual = amostras[i]
                local ok = atual ~= nil and valida(atual)
                local continua = false
                if ok and inicio then
                    local primeira = amostras[inicio]
                    continua = primeira.viz == atual.viz and (primeira.des > 0) == (atual.des > 0)
                end
                if inicio and not continua then
                    criarTrecho(inicio, i - 1)
                    inicio = nil
                end
                if ok and inicio == nil then
                    inicio = i
                end
            end
        end
    end
    return {
        transicoesCriadas = #criadas,
        detalhes = criadas,
        trechosPorBorda = trechosPorBorda,
        amostrasSemDesnivel = amostrasSemDesnivel,
        semConvergencia = semConvergencia, -- Vizinha acabou antes de a lâmina encontrá-la.
    }
end

return CorrecaoCenarioCaverna

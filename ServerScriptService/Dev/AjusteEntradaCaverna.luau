--!strict

-- Rebaixa/recorta as peças originais da entrada da caverna que ficam acima do solo exterior
-- (EntryVault, RockCheek, ContinuousRockRoof e EntranceFoundation, em CaveSector e
-- CaveSector.MinimalDetails). Somente Edit, idempotente. Uso:
--   local Ajuste = require(game.ServerScriptService.Dev.AjusteEntradaCaverna)
--   local relatorio = Ajuste.Aplicar()
--   Ajuste.Reverter()      -- restaura as peças originais e remove as recortadas
--
-- Como funciona:
--   * O solo visível (Terrain, partes colidíveis e a grama/caminhos de ExteriorPaisagismo) é medido por
--     raycast de cima para baixo, como em ExpansaoCaverna, ignorando a própria caverna.
--   * Cada peça (Part em bloco, em pé) é fatiada em células de ~3 studs no plano XZ local; o topo de cada
--     célula passa a ser min(topo original, solo - MARGEM) (MARGEM = 0,5). Células cujo topo cai a menos
--     de 0,2 do fundo são removidas. Células vizinhas com o mesmo topo viram uma única peça (colisão e
--     aparência preservadas: cada peça nova é clone da original; o fundo nunca muda).
--   * Só o topo é cortado: nada desce abaixo do fundo original, então a altura livre sobre a rampa
--     (EntranceRamp/EntranceThreshold) só pode aumentar. O relatório mede essa altura antes e depois
--     (primeiro obstáculo colidível acima de cada ponto da rampa; meta >= 10).
--   * A moldura da entrada (PortalPillar, PortalFoot, PortalLintel, runa) não é tocada: só ela pode
--     aparecer acima do chão.
-- Originais vão para ServerStorage.AjusteEntradaArquivo (com o pai original). Peças novas têm o atributo
-- AjusteEntradaNovo. Reverter() desfaz tudo.
--
-- ATENÇÃO: Dev/CaveDetailing recria MinimalDetails e desfaz este ajuste; rode Aplicar() depois dele.
-- ATENÇÃO (cache de require): em Edit, depois de alterar este arquivo clone o ModuleScript antes de reexecutar.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AjusteEntradaCaverna = {}

export type Relatorio = { [string]: any }

local MARGEM = 0.5 -- Topo fica ao menos isto abaixo da superfície.
local CELULA = 3
local ESPESSURA_MINIMA = 0.2
local ORIGEM_Y_SOLO = 600
local PASSO_CACHE = 1
local PASSO_RAMPA = 3
local ALTURA_LIVRE_MINIMA = 10
local PASTA_ARQUIVO = "AjusteEntradaArquivo"
local ATTR_NOVO = "AjusteEntradaNovo"
local ALVOS: { [string]: boolean } = {
    EntryVault = true,
    RockCheek = true,
    ContinuousRockRoof = true,
    EntranceFoundation = true,
}
local RAMPAS: { [string]: boolean } = { EntranceRamp = true, EntranceThreshold = true }

local function raizes(): (Model, Model)
    local rum = workspace:FindFirstChild("RUM_MVP")
    assert(rum and rum:IsA("Model"), "Workspace.RUM_MVP ausente")
    local caverna = rum:FindFirstChild("CaveSector")
    assert(caverna and caverna:IsA("Model"), "CaveSector ausente")
    return rum, caverna
end

-- Solo exterior visível -----------------------------------------------------------------------------

type ContextoSolo = {
    excluidos: { Instance },
    exterior: Instance?,
    cache: { [string]: number },
    semSolo: { [string]: boolean },
}

local function novoContextoSolo(rum: Model, caverna: Model): ContextoSolo
    local excl: { Instance } = { caverna }
    for _, nome in { "PreviaSalasMina", "PreviaPortasChefes", "PreviaArenaGuardiao", "RUM_RuntimeDungeon" } do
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

local function alturaSolo(ctx: ContextoSolo, x: number, z: number): number?
    local chave = math.floor(x / PASSO_CACHE) .. ":" .. math.floor(z / PASSO_CACHE)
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

-- Arquivo -------------------------------------------------------------------------------------------

local function arquivar(peca: BasePart, contador: number)
    local pai = peca.Parent
    if not pai then
        return
    end
    local arquivo = ServerStorage:FindFirstChild(PASTA_ARQUIVO)
    if not arquivo then
        local nova = Instance.new("Folder")
        nova.Name = PASTA_ARQUIVO
        nova.Parent = ServerStorage
        arquivo = nova
    end
    local item = Instance.new("Folder")
    item.Name = "Item_" .. contador
    local ref = Instance.new("ObjectValue")
    ref.Name = "Pai"
    ref.Value = pai
    ref.Parent = item
    item.Parent = arquivo
    peca.Parent = item
end

function AjusteEntradaCaverna.Reverter(): { [string]: number }
    assert(not RunService:IsRunning(), "Ajuste da entrada somente em Edit")
    local rum = workspace:FindFirstChild("RUM_MVP")
    local caverna = if rum then rum:FindFirstChild("CaveSector") else nil
    local removidas, restauradas = 0, 0
    if caverna then
        for _, o in caverna:GetDescendants() do
            if o:IsA("BasePart") and o:GetAttribute(ATTR_NOVO) == true then
                o:Destroy()
                removidas += 1
            end
        end
    end
    local arquivo = ServerStorage:FindFirstChild(PASTA_ARQUIVO)
    if arquivo then
        for _, item in arquivo:GetChildren() do
            local ref = item:FindFirstChild("Pai")
            local peca = item:FindFirstChildWhichIsA("BasePart")
            if peca and ref and ref:IsA("ObjectValue") and ref.Value then
                peca.Parent = ref.Value
                restauradas += 1
            end
            item:Destroy()
        end
        arquivo:Destroy()
    end
    return { removidas = removidas, restauradas = restauradas }
end

-- Altura livre sobre a rampa -------------------------------------------------------------------------

-- Menor distância vertical, a partir do topo de cada peça da rampa, até o primeiro obstáculo colidível.
local function alturaLivreRampa(caverna: Model): (number, number)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.RespectCanCollide = true
    local ignorar: { Instance } = {}
    for _, jogador in Players:GetPlayers() do
        if jogador.Character then
            table.insert(ignorar, jogador.Character)
        end
    end
    params.FilterDescendantsInstances = ignorar
    local menor = math.huge
    local pontos = 0
    for _, o in caverna:GetDescendants() do
        if o:IsA("BasePart") and RAMPAS[o.Name] and o:GetAttribute(ATTR_NOVO) == nil then
            local nx = math.max(1, math.ceil(o.Size.X / PASSO_RAMPA))
            local nz = math.max(1, math.ceil(o.Size.Z / PASSO_RAMPA))
            for i = 1, nx do
                for j = 1, nz do
                    local lx = -o.Size.X / 2 + (i - 0.5) * o.Size.X / nx
                    local lz = -o.Size.Z / 2 + (j - 0.5) * o.Size.Z / nz
                    local topo = o.CFrame:PointToWorldSpace(Vector3.new(lx, o.Size.Y / 2, lz))
                    local r = workspace:Raycast(topo + Vector3.new(0, 0.1, 0), Vector3.new(0, 80, 0), params)
                    pontos += 1
                    if r then
                        menor = math.min(menor, r.Distance + 0.1)
                    end
                end
            end
        end
    end
    return menor, pontos
end

-- Recorte --------------------------------------------------------------------------------------------

type Retangulo = { i0: number, i1: number, j0: number, j1: number, topo: number }

-- Devolve (peças criadas, células removidas, células cortadas) ou nil se a peça deve ser ignorada.
local function recortar(
    ctx: ContextoSolo,
    peca: BasePart,
    novas: { BasePart }
): (number?, number, number, string?)
    if peca.ClassName ~= "Part" or (peca :: Part).Shape ~= Enum.PartType.Block then
        return nil, 0, 0, "nao e bloco"
    end
    local cf = peca.CFrame
    if cf.UpVector.Y < 0.999 then
        return nil, 0, 0, "inclinada"
    end
    local tamanho = peca.Size
    local fundo = cf.Position.Y - tamanho.Y / 2
    local topoOriginal = cf.Position.Y + tamanho.Y / 2
    local ni = math.max(1, math.ceil(tamanho.X / CELULA))
    local nj = math.max(1, math.ceil(tamanho.Z / CELULA))
    local cw, ch = tamanho.X / ni, tamanho.Z / nj

    -- Topo de cada célula (nil = removida).
    local topos: { [number]: { [number]: number? } } = {}
    local removidas, cortadas = 0, 0
    for i = 1, ni do
        local coluna: { [number]: number? } = {}
        topos[i] = coluna
        for j = 1, nj do
            local menor = math.huge
            for _, fx in { 0, 0.5, 1 } do
                for _, fz in { 0, 0.5, 1 } do
                    local lx = -tamanho.X / 2 + (i - 1 + fx) * cw
                    local lz = -tamanho.Z / 2 + (j - 1 + fz) * ch
                    local mundo = cf:PointToWorldSpace(Vector3.new(lx, 0, lz))
                    local g = alturaSolo(ctx, mundo.X, mundo.Z)
                    if g then
                        menor = math.min(menor, g)
                    end
                end
            end
            local topo = topoOriginal
            if menor < math.huge then
                topo = math.min(topoOriginal, math.floor((menor - MARGEM) * 10) / 10)
            end
            if topo - fundo < ESPESSURA_MINIMA then
                coluna[j] = nil
                removidas += 1
            else
                coluna[j] = topo
                if topo < topoOriginal then
                    cortadas += 1
                end
            end
        end
    end
    if removidas == 0 and cortadas == 0 then
        return 0, 0, 0, nil -- Já abaixo do solo.
    end

    -- Retângulos: runs em j com o mesmo topo; depois funde colunas i adjacentes idênticas.
    local abertos: { [string]: Retangulo } = {}
    local retangulos: { Retangulo } = {}
    for i = 1, ni do
        local j = 1
        while j <= nj do
            local topo = topos[i][j]
            if topo then
                local fim = j
                while fim + 1 <= nj and topos[i][fim + 1] == topo do
                    fim += 1
                end
                local chave = string.format("%d:%d:%.1f", j, fim, topo)
                local aberto = abertos[chave]
                if aberto and aberto.i1 == i - 1 then
                    aberto.i1 = i
                else
                    aberto = { i0 = i, i1 = i, j0 = j, j1 = fim, topo = topo }
                    abertos[chave] = aberto
                    table.insert(retangulos, aberto)
                end
                j = fim + 1
            else
                j += 1
            end
        end
    end

    local criadas = 0
    local pai = peca.Parent
    for _, r in retangulos do
        local altura = r.topo - fundo
        local largura = (r.i1 - r.i0 + 1) * cw
        local comprimento = (r.j1 - r.j0 + 1) * ch
        local cx = -tamanho.X / 2 + (r.i0 - 1) * cw + largura / 2
        local cz = -tamanho.Z / 2 + (r.j0 - 1) * ch + comprimento / 2
        local nova = peca:Clone()
        nova:ClearAllChildren()
        nova.Size = Vector3.new(largura, altura, comprimento)
        nova.CFrame = cf * CFrame.new(cx, (r.topo + fundo) / 2 - cf.Position.Y, cz)
        nova:SetAttribute(ATTR_NOVO, true)
        nova.Parent = pai
        table.insert(novas, nova)
        criadas += 1
    end
    return criadas, removidas, cortadas, nil
end

-- API ------------------------------------------------------------------------------------------------

function AjusteEntradaCaverna.Aplicar(): Relatorio
    assert(not RunService:IsRunning(), "Ajuste da entrada somente em Edit")
    local reversao = AjusteEntradaCaverna.Reverter()
    local rum, caverna = raizes()
    local ctx = novoContextoSolo(rum, caverna)

    local alvos: { BasePart } = {}
    for _, o in caverna:GetDescendants() do
        if o:IsA("BasePart") and ALVOS[o.Name] then
            table.insert(alvos, o)
        end
    end

    local antes, pontosRampa = alturaLivreRampa(caverna)
    task.wait()

    local novas: { BasePart } = {}
    local pecas: { Relatorio } = {}
    local ignoradas: { string } = {}
    local arquivadas = 0
    for _, peca in alvos do
        local nome = peca:GetFullName()
        local criadas, removidas, cortadas, motivo = recortar(ctx, peca, novas)
        if criadas == nil then
            table.insert(ignoradas, nome .. " (" .. tostring(motivo) .. ")")
        elseif criadas > 0 or removidas > 0 then
            arquivadas += 1
            arquivar(peca, arquivadas)
            table.insert(pecas, { peca = nome, pecasNovas = criadas, celulasRemovidas = removidas, celulasCortadas = cortadas })
        else
            table.insert(pecas, { peca = nome, intacta = true })
        end
        task.wait()
    end

    -- Verificação: nenhum ponto do topo das peças novas acima de solo - MARGEM.
    local violacoes, maiorExcesso = 0, -math.huge
    for _, nova in novas do
        local cf, t = nova.CFrame, nova.Size
        local topo = cf.Position.Y + t.Y / 2
        for _, fx in { -0.5, 0, 0.5 } do
            for _, fz in { -0.5, 0, 0.5 } do
                local mundo = cf:PointToWorldSpace(Vector3.new(fx * t.X, 0, fz * t.Z))
                local g = alturaSolo(ctx, mundo.X, mundo.Z)
                if g then
                    local excesso = topo - (g - MARGEM)
                    maiorExcesso = math.max(maiorExcesso, excesso)
                    if excesso > 0.05 then
                        violacoes += 1
                    end
                end
            end
        end
    end

    local depois = alturaLivreRampa(caverna)
    local avisos: { string } = {}
    if depois < ALTURA_LIVRE_MINIMA then
        table.insert(
            avisos,
            string.format("Altura livre sobre a rampa %.1f < %d (ja era %.1f antes do ajuste)", depois, ALTURA_LIVRE_MINIMA, antes)
        )
    end
    if #alvos == 0 then
        table.insert(avisos, "Nenhuma peca de entrada encontrada (rode depois de CaveDetailing)")
    end
    return {
        reversaoPrevia = reversao,
        alvosEncontrados = #alvos,
        pecas = pecas,
        ignoradas = ignoradas,
        pecasNovas = #novas,
        violacoesAcimaDoSolo = violacoes,
        maiorExcessoAcimaDoLimite = if maiorExcesso == -math.huge then nil else maiorExcesso,
        pontosRampaMedidos = pontosRampa,
        alturaLivreRampaAntes = if antes == math.huge then nil else antes,
        alturaLivreRampaDepois = if depois == math.huge then nil else depois,
        alturaLivreOk = depois >= ALTURA_LIVRE_MINIMA,
        avisos = avisos,
    }
end

return AjusteEntradaCaverna

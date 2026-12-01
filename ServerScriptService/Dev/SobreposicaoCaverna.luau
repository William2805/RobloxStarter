--!strict

-- Utilitário de Edit mode (usado por DecoracaoCaverna e ExpansaoCaverna): detecta interpenetração entre
-- uma peça e os props do mapa / peças já colocadas. Geometria real via GetPartsInPart (a peça é clonada
-- e encolhida pela tolerância, então só conta penetração maior que ~TOLERANCIA studs).

local SobreposicaoCaverna = {}

SobreposicaoCaverna.TOLERANCIA = 0.3

-- Trechos (minúsculos) de nomes de peça ou de ancestrais que identificam props de cenário.
local TRECHOS_PROP = {
    "crista", -- Cristal / Cristais
    "rocha",
    "pedra",
    "pilastra",
    "pilar",
    "coluna",
    "arco",
    "caixa",
    "trilho",
    "rail",
    "track",
    "lanterna",
    "vagoneta",
}
-- Nunca são props (estrutura, gatilhos, o que o gerador cria por cima).
local TRECHOS_IGNORADOS = { "trigger", "zona", "nevoa", "hitbox", "spawn", "socket", "extraction" }
local TAMANHO_MAXIMO_PROP = 60 -- Acima disto é estrutura, não prop.

local function contem(nome: string, trechos: { string }): boolean
    local minusculo = string.lower(nome)
    for _, t in trechos do
        if string.find(minusculo, t, 1, true) then
            return true
        end
    end
    return false
end

local function comecaCom(nome: string, trechos: { string }): boolean
    local minusculo = string.lower(nome)
    for _, t in trechos do
        if string.sub(minusculo, 1, #t) == t then
            return true
        end
    end
    return false
end

-- Props do mapa dentro de `raiz`, fora das árvores em `excluir` (ex.: a pasta que está sendo gerada).
function SobreposicaoCaverna.ColetarProps(raiz: Instance, excluir: { Instance }): { BasePart }
    local props: { BasePart } = {}
    local n = 0
    for _, o in raiz:GetDescendants() do
        n += 1
        if n % 3000 == 0 then
            task.wait()
        end
        if not o:IsA("BasePart") or o.Size.Magnitude > TAMANHO_MAXIMO_PROP or o.Transparency >= 0.95 then
            continue
        end
        -- Blocos estruturais criados por ExpansaoCaverna (ex.: "TunelCristaisParede") não são props;
        -- só as colunas (ColunaRocha) entram.
        if o:GetAttribute("ExpansaoNova") == true and o.Name ~= "ColunaRocha" then
            continue
        end
        local fora = false
        for _, e in excluir do
            if o == e or o:IsDescendantOf(e) then
                fora = true
                break
            end
        end
        if fora then
            continue
        end
        -- O próprio nome casa por trecho; ancestrais só se forem Model cujo nome COMEÇA com o trecho
        -- (ex.: "CristaisSala"), para não classificar salas inteiras ("JardimDosCristais") como props.
        local casa = contem(o.Name, TRECHOS_PROP)
        local atual: Instance? = o
        local passos = 0
        while atual and atual ~= raiz and passos < 6 do
            if contem(atual.Name, TRECHOS_IGNORADOS) then
                casa = false
                break
            end
            if atual ~= o and atual:IsA("Model") and comecaCom(atual.Name, TRECHOS_PROP) then
                casa = true
            end
            atual = atual.Parent
            passos += 1
        end
        if casa then
            table.insert(props, o)
        end
    end
    return props
end

-- Filtro de consulta que enxerga só `incluir` (peças/pastas) e respeita CanCollide=false como "existe".
function SobreposicaoCaverna.Parametros(incluir: { Instance }): OverlapParams
    local p = OverlapParams.new()
    p.FilterType = Enum.RaycastFilterType.Include
    p.FilterDescendantsInstances = incluir
    p.RespectCanCollide = false
    p.MaxParts = 64
    return p
end

-- Peças de `params` que penetram `peca` mais que a tolerância (exceto `ignorar`).
function SobreposicaoCaverna.Penetrantes(
    peca: BasePart,
    params: OverlapParams,
    ignorar: { [Instance]: boolean }?,
    tolerancia: number?
): { BasePart }
    local tol = tolerancia or SobreposicaoCaverna.TOLERANCIA
    local sonda = peca:Clone()
    sonda:ClearAllChildren()
    local s = peca.Size
    sonda.Size = Vector3.new(
        math.max(s.X - 2 * tol, s.X * 0.3, 0.05),
        math.max(s.Y - 2 * tol, s.Y * 0.3, 0.05),
        math.max(s.Z - 2 * tol, s.Z * 0.3, 0.05)
    )
    sonda.CFrame = peca.CFrame
    sonda.Anchored, sonda.CanCollide, sonda.CanQuery, sonda.CanTouch = true, false, true, false
    sonda.Transparency = 1
    sonda.Name = "SondaSobreposicao"
    sonda.Parent = workspace
    local resultado = workspace:GetPartsInPart(sonda, params)
    sonda:Destroy()
    local saida: { BasePart } = {}
    for _, o in resultado do
        if o ~= peca and not (ignorar and ignorar[o]) then
            table.insert(saida, o)
        end
    end
    return saida
end

function SobreposicaoCaverna.Interpenetra(
    peca: BasePart,
    params: OverlapParams,
    ignorar: { [Instance]: boolean }?,
    tolerancia: number?
): boolean
    return #SobreposicaoCaverna.Penetrantes(peca, params, ignorar, tolerancia) > 0
end

return SobreposicaoCaverna

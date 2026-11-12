--!strict

-- Fecha transicoes inclinadas e separa superficies coplanares sem reconstruir o mapa.
local armazenamento = game:GetService("ServerStorage")

local AcabamentoConexoesMina = {}
local separacao = 0.025

local function prepararPreviaSalas(caverna: Model)
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local anterior = workspace:FindFirstChild("PreviaSalasMina")
    if anterior then
        anterior:Destroy()
    end
    local previa = Instance.new("Folder")
    previa.Name = "PreviaSalasMina"
    previa:SetAttribute("SomenteVisualizacaoEditor", true)
    previa.Parent = workspace
    local catalogo = armazenamento.Content.Props.Cave.EncounterRooms
    for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
        if ponto:IsA("BasePart") and ponto:IsDescendantOf(caverna) then
            local nome = ponto:GetAttribute("ModeloSalaFixo") or "SmallGrotto"
            local fonte = catalogo:FindFirstChild(nome :: string)
            assert(fonte and fonte:IsA("Model"), "Sala de previa ausente")
            local copia = fonte:Clone()
            copia.Name = "Previa_" .. tostring(ponto:GetAttribute("SocketId"))
            for _, objeto in copia:GetDescendants() do
                for _, etiqueta in game:GetService("CollectionService"):GetTags(objeto) do
                    game:GetService("CollectionService"):RemoveTag(objeto, etiqueta)
                end
                if objeto:IsA("LuaSourceContainer") then
                    objeto:Destroy()
                end
            end
            for _, etiqueta in game:GetService("CollectionService"):GetTags(copia) do
                game:GetService("CollectionService"):RemoveTag(copia, etiqueta)
            end
            copia:PivotTo(ponto.CFrame)
            copia.Parent = previa
            task.wait()
        end
    end
end

local function criarFecho(
    pai: Instance,
    origem: CFrame,
    nome: string,
    centro: Vector3,
    tamanho: Vector3,
    cor: Color3
)
    local peca = Instance.new("Part")
    peca.Name, peca.Size, peca.CFrame = nome, tamanho, origem * CFrame.new(centro)
    peca.Anchored, peca.CanCollide, peca.CanQuery, peca.CanTouch = true, true, true, false
    peca.Material, peca.Color = Enum.Material.Rock, cor
    peca.TopSurface, peca.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    peca.Parent = pai
end

local function identificarPiso(peca: BasePart): boolean
    return peca.Name:match("^Piso") ~= nil
        or peca.Name:find("Floor") ~= nil
        or peca.Name == "PatamarFornalha"
        or peca.Name == "PatamarSantuario"
        or peca.Name == "EntranceThreshold"
        or peca.Name == "EntranceRamp"
end

local function separarPisos(pai: Instance): number
    local pisos = {}
    for _, objeto in pai:GetDescendants() do
        if objeto:IsA("BasePart") and objeto.CanCollide and identificarPiso(objeto) then
            local original = objeto:GetAttribute("QuadroAntesAcabamento")
            local quadro = if typeof(original) == "CFrame" then original else objeto.CFrame
            objeto:SetAttribute("QuadroAntesAcabamento", quadro)
            local cilindrico = objeto:IsA("Part") and objeto.Shape == Enum.PartType.Cylinder
            local normal = if cilindrico then quadro.RightVector else quadro.UpVector
            local espessura = if cilindrico then objeto.Size.X else objeto.Size.Y
            local topo = quadro.Position + normal * espessura / 2
            local minimoX, maximoX, minimoZ, maximoZ = math.huge, -math.huge, math.huge, -math.huge
            for _, x in { -1, 1 } do
                for _, y in { -1, 1 } do
                    for _, z in { -1, 1 } do
                        local ponto = quadro * (objeto.Size * Vector3.new(x, y, z) / 2)
                        minimoX, maximoX = math.min(minimoX, ponto.X), math.max(maximoX, ponto.X)
                        minimoZ, maximoZ = math.min(minimoZ, ponto.Z), math.max(maximoZ, ponto.Z)
                    end
                end
            end
            local prioridade = if objeto.Name == "GalleryFloor"
                then 0
                elseif objeto.Name == "PisoCircular" or objeto.Name == "RoomFloor" then 1
                elseif objeto.Name == "PisoDaBoca" then 4
                else 2
            table.insert(pisos, {
                peca = objeto,
                quadro = quadro,
                normal = normal,
                topo = topo,
                prioridade = prioridade,
                minimoX = minimoX,
                maximoX = maximoX,
                minimoZ = minimoZ,
                maximoZ = maximoZ,
                nivel = 0,
            })
        end
    end
    table.sort(pisos, function(a, b)
        if a.prioridade ~= b.prioridade then
            return a.prioridade < b.prioridade
        end
        if a.topo.X ~= b.topo.X then
            return a.topo.X < b.topo.X
        end
        if a.topo.Z ~= b.topo.Z then
            return a.topo.Z < b.topo.Z
        end
        return a.peca:GetFullName() < b.peca:GetFullName()
    end)
    local ajustados = 0
    for indice, piso in pisos do
        local ocupados = {}
        for anterior = 1, indice - 1 do
            local outro = pisos[anterior]
            local paralelo = piso.normal:Dot(outro.normal) > 0.999999
            local coplanar = math.abs(piso.normal:Dot(piso.topo - outro.topo)) < 0.005
            local sobreposto = math.min(piso.maximoX, outro.maximoX)
                        - math.max(piso.minimoX, outro.minimoX)
                    > 0.05
                and math.min(piso.maximoZ, outro.maximoZ)
                        - math.max(piso.minimoZ, outro.minimoZ)
                    > 0.05
            if paralelo and coplanar and sobreposto then
                ocupados[outro.nivel] = true
            end
        end
        local nivel = if piso.peca.Name == "PisoDaBoca" then 1 else 0
        while ocupados[nivel] do
            nivel += 1
        end
        piso.nivel = nivel
        piso.peca.CFrame = piso.quadro + piso.normal * nivel * separacao
        piso.peca:SetAttribute("SeparacaoSuperficie", nivel * separacao)
        if nivel > 0 then
            ajustados += 1
        end
    end
    return ajustados
end

function AcabamentoConexoesMina.Aplicar(mundo: Model)
    local caverna = mundo.CaveSector :: Model
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local fechos = caverna:FindFirstChild("AcabamentoConexoes")
    if not fechos then
        local conjunto = Instance.new("Model")
        conjunto.Name = "AcabamentoConexoes"
        local cor = Color3.fromRGB(57, 66, 70)
        for _, lado in { -1, 1 } do
            -- A face interna fica .04 stud atras da escada, evitando outra superficie coplanar.
            criarFecho(
                conjunto,
                origem,
                "FechoPeEscadariaFornalha",
                Vector3.new(lado * 12.02, -1, -304),
                Vector3.new(3.96, 22, 6),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "FechoPeEscadariaSantuario",
                Vector3.new(66 + lado * 12.02, -13, -366),
                Vector3.new(3.96, 22, 6),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "FechoTopoEscadariaSantuario",
                Vector3.new(66 + lado * 12.02, -1, -330),
                Vector3.new(3.96, 22, 6),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "CantoSaidaPatamarFornalha",
                Vector3.new(lado * 11.04, -3, -330),
                Vector3.new(3.92, 18, 2.2),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "FechoFrontalVestibulo",
                Vector3.new(lado * 16.04, 9, -43),
                Vector3.new(7.92, 20, 6),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "FechoTraseiroVestibulo",
                Vector3.new(lado * 16.04, 9, -56),
                Vector3.new(7.92, 20, 2),
                cor
            )
            criarFecho(
                conjunto,
                origem,
                "FechoSuperiorVestibulo",
                Vector3.new(lado * 16.04, 17, -50),
                Vector3.new(7.92, 4, 10),
                cor
            )
        end
        for _, z in { -306, -328 } do
            criarFecho(
                conjunto,
                origem,
                "CantoAcessoRetornoLeste",
                Vector3.new(78.04, -3, z),
                Vector3.new(2, 18, 4),
                cor
            )
        end
        conjunto.Parent = caverna
        fechos = conjunto
    end
    -- Arquiva somente duplicatas exatas das paredes interiores, mantendo uma copia ativa.
    local arquivo = armazenamento:FindFirstChild("ParedesDuplicadasMina") or Instance.new("Folder")
    arquivo.Name, arquivo.Parent = "ParedesDuplicadasMina", armazenamento
    local vistas = {}
    local removidas = 0
    for _, peca in caverna.MinaAbandonada:GetDescendants() do
        if peca:IsA("BasePart") and peca.Name == "ParedeCorredor" then
            local chave = tostring(peca.CFrame) .. tostring(peca.Size)
            if vistas[chave] then
                peca.Parent = arquivo
                removidas += 1
            else
                vistas[chave] = true
            end
        end
    end
    local ajustados = separarPisos(caverna)
    for _, sala in armazenamento.Content.Props.Cave.EncounterRooms:GetChildren() do
        ajustados += separarPisos(sala)
    end
    caverna:SetAttribute("VersaoAcabamentoConexoes", 1)
    prepararPreviaSalas(caverna)
    return {
        pisosAjustados = ajustados,
        paredesDuplicadasArquivadas = removidas,
        fechos = #fechos:GetChildren(),
    }
end

return AcabamentoConexoesMina

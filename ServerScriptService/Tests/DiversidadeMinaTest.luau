--!strict

-- Verifica a geometria real das tres rotas, inclusive as curvas e as bocas das salas.

return function()
    local caverna = workspace.RUM_MVP.CaveSector
    local rede = caverna:FindFirstChild("RedeExploracao")
    assert(rede, "Rede de exploracao ausente")
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { caverna }
    parametros.RespectCanCollide = true
    local v = Vector3.new
    local rotas = {
        Principal = {
            v(66, -24, -399),
            v(66, -24, -366),
            v(66, -12, -330),
            v(66, -12, -317),
            v(0, -12, -317),
            v(0, -12, -304),
            v(0, 0, -268),
            v(0, 0, -50),
        },
        Oeste = {
            v(0, -12, -317),
            v(0, -12, -365),
            v(-128, -12, -365),
            v(-128, -8, -269),
            v(-128, -8, -235),
            v(-128, -8, -201),
            v(-128, 0, -62),
            v(-128, 0, -50),
            v(0, 0, -50),
        },
        Leste = {
            v(66, -24, -399),
            v(128, -24, -399),
            v(128, -24, -385),
            v(128, -12, -332),
            v(128, -12, -317),
            v(128, -8, -273),
            v(128, -8, -235),
            v(128, -8, -197),
            v(128, 0, -62),
            v(128, 0, -50),
            v(0, 0, -50),
        },
    }
    -- Alturas do corpo (studs acima do piso) para o teste de bloqueio, e desvios laterais
    -- testados quando o segmento reto encontra um obstaculo isolado.
    local ALTURAS_CORPO = { 1, 3 }
    local DESVIOS = { 3, -3, 6, -6, 9, -9 }
    -- Deslocamentos ao longo do segmento: o desvio pode sair um pouco antes/depois do obstaculo.
    local DESLOCAMENTOS_LONGOS = { 0, -2, 2, -4, 4, -6, 6 }
    local function pisoEm(ponto: Vector3): boolean
        local posicao = origem * (ponto + v(0, 3.5, 0))
        return workspace:Raycast(posicao, -origem.UpVector * 9, parametros) ~= nil
    end
    -- Primeiro acerto entre dois pontos da rota (coordenadas locais), em cada altura do corpo.
    local function primeiroBloqueio(de: Vector3, ate: Vector3): RaycastResult?
        for _, altura in ALTURAS_CORPO do
            local a = origem * (de + v(0, altura, 0))
            local b = origem * (ate + v(0, altura, 0))
            local acerto = workspace:Raycast(a, b - a, parametros)
            -- Superfície caminhável (rampa/transição até ~50°) não é parede: o personagem sobe.
            if acerto and acerto.Normal:Dot(origem.UpVector) < 0.64 then
                return acerto
            end
        end
        return nil
    end
    -- Waypoint dentro de prop (cristal, marco) é deslocado para o piso livre mais próximo.
    -- Estrutura da rota (piso, arco, abóbada) nunca é deslocada: bloqueio de corredor continua falhando.
    local ESTRUTURA_ROTA = {
        PisoCircular = true,
        PisoTransitavel = true,
        PisoDaBoca = true,
        AbobadaGaleria = true,
        ArcoRuina = true,
        GalleryFloor = true,
    }
    local CORPO = v(2, 5, 2)
    local sobreposicao = OverlapParams.new()
    sobreposicao.FilterType = Enum.RaycastFilterType.Include
    sobreposicao.FilterDescendantsInstances = { caverna }
    sobreposicao.RespectCanCollide = true
    -- Altura local do piso sob o ponto, ou nil se não houver piso.
    local function alturaDoPiso(ponto: Vector3): number?
        local piso = workspace:Raycast(origem * (ponto + v(0, 3.5, 0)), -origem.UpVector * 9, parametros)
        if piso then
            return origem:PointToObjectSpace(piso.Position).Y
        end
        return nil
    end
    -- Prop colidível ocupando o corpo (piso+0.5 a piso+5.5) que não é estrutura da rota.
    local function propEm(ponto: Vector3, piso: number): BasePart?
        local partes = workspace:GetPartBoundsInBox(
            origem * CFrame.new(v(ponto.X, piso + 3, ponto.Z)),
            CORPO,
            sobreposicao
        )
        for _, parte in partes do
            if not ESTRUTURA_ROTA[parte.Name] then
                return parte
            end
        end
        return nil
    end
    -- Ponto com piso até 2 studs do nível original e corpo totalmente livre (2×5×2).
    local function livreEm(ponto: Vector3, pisoReferencia: number): number?
        local piso = alturaDoPiso(ponto)
        if not piso or math.abs(piso - pisoReferencia) > 2 then
            return nil
        end
        local partes = workspace:GetPartBoundsInBox(
            origem * CFrame.new(v(ponto.X, piso + 3, ponto.Z)),
            CORPO,
            sobreposicao
        )
        if #partes > 0 then
            return nil
        end
        return piso
    end
    -- Segmento entre dois pontos da rota é transitável se estiver livre ou se existir um desvio lateral.
    local function temDesvio(ponto: Vector3, proximo: Vector3): boolean
        if not primeiroBloqueio(ponto, proximo) then
            return true
        end
        local meio = ponto:Lerp(proximo, 0.5)
        local direcao = (proximo - ponto).Unit
        local lateral = Vector3.new(-direcao.Z, 0, direcao.X)
        for _, longo in DESLOCAMENTOS_LONGOS do
            for _, desvio in DESVIOS do
                local pivo = meio + direcao * longo + lateral * desvio
                if
                    pisoEm(pivo)
                    and not primeiroBloqueio(ponto, pivo)
                    and not primeiroBloqueio(pivo, proximo)
                then
                    return true
                end
            end
        end
        return false
    end
    -- Alcance de um waypoint: cada trecho de 2 studs do segmento precisa passar no mesmo critério
    -- da varredura da rota (linha livre ou desvio local), para não aceitar um atalho que a rota não percorre.
    local function caminhoLivre(de: Vector3, ate: Vector3): boolean
        local quantidade = math.max(1, math.ceil((ate - de).Magnitude / 2))
        for amostra = 0, quantidade - 1 do
            local inicio = de:Lerp(ate, amostra / quantidade)
            local fim = de:Lerp(ate, (amostra + 1) / quantidade)
            if not temDesvio(inicio, fim) then
                return false
            end
        end
        return true
    end
    -- Busca em anel de 3 a 16 studs, do mais perto para o mais longe. O candidato precisa de piso
    -- e corpo livres e ser alcançável a partir do waypoint anterior e chegar ao seguinte;
    -- bolsão fechado é descartado e a busca continua no anel.
    local function pisoLivreProximo(
        ponto: Vector3,
        piso: number,
        anterior: Vector3?,
        seguinte: Vector3?
    ): (Vector3?, number?)
        for raio = 3, 16 do
            for passo = 0, 15 do
                local angulo = passo * math.pi / 8
                local candidato =
                    v(ponto.X + math.cos(angulo) * raio, ponto.Y, ponto.Z + math.sin(angulo) * raio)
                if
                    livreEm(candidato, piso)
                    and (not anterior or caminhoLivre(anterior, candidato))
                    and (not seguinte or caminhoLivre(candidato, seguinte))
                then
                    return candidato, raio
                end
            end
        end
        return nil, nil
    end
    local function resolverRota(nome: string, pontos: { Vector3 }): { Vector3 }
        local resolvida: { Vector3 } = {}
        for indice, ponto in pontos do
            local piso = alturaDoPiso(ponto)
            local prop = if piso then propEm(ponto, piso) else nil
            if piso and prop then
                -- Vizinhos: waypoint anterior já resolvido e o seguinte da rota original.
                local anterior = if indice > 1 then resolvida[indice - 1] else nil
                local seguinte = pontos[indice + 1]
                local livre, raio = pisoLivreProximo(ponto, piso, anterior, seguinte)
                assert(livre, `Waypoint {nome}[{indice}] {ponto} dentro de {prop:GetFullName()} sem piso alcançável em 3-16 studs`)
                print(`[Mina] Waypoint {nome}[{indice}] {ponto} dentro de {prop.Name}: ajustado para {livre} (raio {raio})`)
                resolvida[indice] = livre
            else
                resolvida[indice] = ponto
            end
        end
        return resolvida
    end
    local amostras = 0
    local falhasRota: { string } = {}
    -- Cada rota é verificada isoladamente: uma falha não esconde o resultado das outras.
    for nome, rota in rotas do
        local ok, erro = pcall(function()
            local pontos = resolverRota(nome, rota)
            for indice = 1, #pontos - 1 do
                local inicio, fim = pontos[indice], pontos[indice + 1]
                local quantidade = math.ceil((fim - inicio).Magnitude / 2)
                local lateral = Vector3.new(-(fim - inicio).Z, 0, (fim - inicio).X).Unit
                for amostra = 0, quantidade do
                    local ponto = inicio:Lerp(fim, amostra / quantidade)
                    local posicao = origem * (ponto + v(0, 3.5, 0))
                    local piso = workspace:Raycast(posicao, -origem.UpVector * 9, parametros)
                    assert(piso, `Piso ausente na rota {nome}: {ponto}`)
                    for _, deslocamento in { -3, 3 } do
                        local borda = origem * (ponto + lateral * deslocamento + v(0, 3.5, 0))
                        assert(
                            workspace:Raycast(borda, -origem.UpVector * 9, parametros),
                            `Buraco na borda da rota {nome}: {ponto}, {deslocamento}`
                        )
                    end
                    if amostra < quantidade then
                        -- Caminho, não linha reta: se o segmento reto bate num prop isolado (cristal,
                        -- pilastra, rocha), precisa existir um desvio lateral com piso e corpo livres.
                        local proximo = inicio:Lerp(fim, (amostra + 1) / quantidade)
                        local bloqueio = primeiroBloqueio(ponto, proximo)
                        if bloqueio then
                            assert(
                                temDesvio(ponto, proximo),
                                `Rota {nome} bloqueada: {ponto}, {bloqueio.Instance:GetFullName()}`
                            )
                        end
                    end
                    amostras += 1
                end
            end
        end)
        if ok then
            print(`[Mina] Rota {nome}: PASS`)
        else
            table.insert(falhasRota, tostring(erro))
            print(`[Mina] Rota {nome}: FAIL {erro}`)
        end
    end
    assert(rede.CamaraDasRuinas:GetAttribute("RaioExploravel") == 34)
    assert(rede.JardimDosCristais:GetAttribute("RaioExploravel") == 38)
    local amostrasBocas = 0
    for _, objeto in rede:GetDescendants() do
        if objeto:IsA("BasePart") and objeto.Name == "PisoDaBoca" then
            for x = -7, 7, 2 do
                for z = -6, 6, 2 do
                    local posicao = objeto.CFrame * v(x, 4, z)
                    assert(
                        workspace:Raycast(posicao, -origem.UpVector * 10, parametros),
                        `Buraco na boca de {objeto.Parent.Name}: {x}, {z}`
                    )
                    amostrasBocas += 1
                end
            end
        end
    end
    local caixas, carrinhos, malhas = 0, 0, 0
    local salasAtivas = workspace:FindFirstChild("RUM_RuntimeDungeon")
    if game:GetService("RunService"):IsRunning() and salasAtivas then
        parametros.FilterDescendantsInstances = { caverna, salasAtivas }
        for _, ponto in game:GetService("CollectionService"):GetTagged("EncounterSocket") do
            if ponto:IsA("BasePart") and ponto:IsDescendantOf(caverna) then
                for x = -6, 6, 2 do
                    -- Somente a aproximacao externa e transitavel; atras da nevoa nao ha sala local.
                    for z = 3, 6 do
                        assert(
                            workspace:Raycast(
                                ponto.CFrame * v(x, 4, z),
                                -origem.UpVector * 10,
                                parametros
                            ),
                            `Buraco diante da nevoa de {ponto.Name}: {x}, {z}`
                        )
                    end
                end
            end
        end
    end
    for _, objeto in caverna:GetDescendants() do
        if objeto.Name == "CaixaQuenty" and objeto:IsA("Model") then
            caixas += 1
        end
        if objeto.Name == "VagonetaCrocs" and objeto:IsA("Model") then
            carrinhos += 1
        end
        if objeto:IsA("MeshPart") and objeto:GetAttribute("OrigemBlender") then
            malhas += 1
            -- Colisão é mantida de propósito em cristais, abóbadas, arcos e paredes (decisão do CRIS):
            -- aceita CanCollide com CollisionFidelity diferente de Box ou com a marca da CorrecaoCenarioCaverna.
            assert(
                objeto.Anchored
                    and (
                        not objeto.CanCollide
                        or objeto.CollisionFidelity ~= Enum.CollisionFidelity.Box
                        or objeto:GetAttribute("CorrecaoCanCollideOriginal") ~= nil
                    ),
                "Malha visual interfere na fisica"
            )
        end
        assert(not objeto:IsA("LuaSourceContainer"), "Codigo no mapa")
    end
    assert(caixas >= 11 and carrinhos >= 2, "Aderecos aprovados removidos")
    assert(malhas >= 100, "Kit Blender nao integrado")
    assert(#falhasRota == 0, `Rotas bloqueadas ({#falhasRota}): {table.concat(falhasRota, " | ")}`)
    print(`[Mina] {amostras * 3} amostras nas rotas e {amostrasBocas} nas bocas das salas`)
end

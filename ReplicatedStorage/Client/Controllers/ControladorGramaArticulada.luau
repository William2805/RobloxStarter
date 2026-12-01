--!strict

-- Deformacao visual local, sem colisao solida e sem remotos.
local jogadores = game:GetService("Players")
local etiquetas = game:GetService("CollectionService")
local execucao = game:GetService("RunService")

local ControladorGramaArticulada = {}
local iniciado = false
local conexoes: { RBXScriptConnection } = {}

function ControladorGramaArticulada.Parar()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    iniciado = false
end

function ControladorGramaArticulada.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local tapetes: { [Model]: any } = {}
    local ativos: { [Model]: any } = {}

    local function registrar(objeto: Instance)
        if not objeto:IsA("Model") or tapetes[objeto] then
            return
        end
        task.defer(function()
            local malha = objeto:WaitForChild("FolhagemArticulada", 10)
            if not malha or not malha:IsA("MeshPart") or not objeto:IsDescendantOf(workspace) then
                return
            end
            local ossos = {}
            for _, osso in malha:GetDescendants() do
                if
                    osso:IsA("Bone")
                    and (
                        osso:GetAttribute("OcultoNoCaminho")
                        or osso:GetAttribute("OcultoPorDensidade")
                    )
                then
                    local original = osso:GetAttribute("QuadroOriginalFolhagem")
                    if typeof(original) == "CFrame" then
                        osso.CFrame = original * CFrame.new(0, -40, 0)
                    end
                    osso.Transform = CFrame.identity
                elseif osso:IsA("Bone") then
                    local original = osso:GetAttribute("QuadroOriginalFolhagem")
                    if typeof(original) == "CFrame" then
                        osso.CFrame = original
                            * CFrame.new(
                                0,
                                -(tonumber(osso:GetAttribute("RebaixoFolhagem")) or 0),
                                0
                            )
                    end
                    local quadro = osso.WorldCFrame
                    local direcao = quadro:VectorToObjectSpace(Vector3.new(1, 0, 0.35).Unit)
                    local repouso = CFrame.identity
                    osso.Transform = repouso
                    table.insert(ossos, {
                        osso = osso,
                        posicao = quadro.Position,
                        quadro = quadro,
                        vento = direcao,
                        repouso = repouso,
                    })
                end
            end
            tapetes[objeto] =
                { centro = objeto:GetAttribute("CentroFolhagem") or malha.Position, ossos = ossos }
        end)
    end
    -- A grama fica como molde em ReplicatedStorage.CenarioRuntime (Dev/GramaRuntime) para
    -- não pesar no Studio em Edit; cada cliente cria a sua cópia visual no Workspace.
    local runtime = game:GetService("ReplicatedStorage"):FindFirstChild("CenarioRuntime")
    local molde = runtime and runtime:FindFirstChild("GramaArticulada")
    if molde and not workspace:FindFirstChild("GramaArticuladaLocal") then
        local copia = molde:Clone()
        copia.Name = "GramaArticuladaLocal"
        copia.Parent = workspace
    end
    for _, objeto in etiquetas:GetTagged("GramaArticuladaExterior") do
        registrar(objeto)
    end
    table.insert(
        conexoes,
        etiquetas:GetInstanceAddedSignal("GramaArticuladaExterior"):Connect(registrar)
    )
    table.insert(
        conexoes,
        etiquetas:GetInstanceRemovedSignal("GramaArticuladaExterior"):Connect(function(objeto)
            tapetes[objeto :: Model] = nil
            ativos[objeto :: Model] = nil
        end)
    )
    local acumulado = 0
    local intervaloSelecao = 0
    local colisoes: { Vector3 } = {}
    table.insert(conexoes, execucao.Heartbeat:Connect(function(intervalo)
        acumulado += intervalo
        intervaloSelecao += intervalo
        if acumulado < 1 / 25 then
            return
        end
        local passo = math.min(acumulado, 0.1)
        acumulado = 0
        local camera = workspace.CurrentCamera
        if not camera then
            return
        end
        local posicao = camera.CFrame.Position
        if intervaloSelecao >= 0.2 then
            intervaloSelecao = 0
            local proximos = {}
            for modelo, dados in tapetes do
                if modelo:IsDescendantOf(workspace) and (dados.centro - posicao).Magnitude < 52 then
                    table.insert(proximos, {
                        modelo = modelo,
                        dados = dados,
                        distancia = (dados.centro - posicao).Magnitude,
                    })
                end
            end
            table.sort(proximos, function(primeiro, segundo)
                return primeiro.distancia < segundo.distancia
            end)
            local novos: { [Model]: any } = {}
            local totalOssos = 0
            for _, registro in proximos do
                if totalOssos + #registro.dados.ossos > 3000 then
                    break
                end
                novos[registro.modelo] = registro.dados
                totalOssos += #registro.dados.ossos
            end
            for modelo, dados in ativos do
                if not novos[modelo] then
                    for _, registro in dados.ossos do
                        registro.osso.Transform = registro.repouso
                    end
                end
            end
            ativos = novos
        end
        table.clear(colisoes)
        for _, jogador in jogadores:GetPlayers() do
            local personagem = jogador.Character
            local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
            if raiz and raiz:IsA("BasePart") and (raiz.Position - posicao).Magnitude < 65 then
                table.insert(colisoes, raiz.Position)
            end
        end
        local instante = workspace:GetServerTimeNow()
        local suavizacao = 1 - math.exp(-passo * 10)
        for _, dados in ativos do
            for _, registro in dados.ossos do
                local ponto = registro.posicao
                local fase = instante * 1.6 + ponto.X * 0.13 + ponto.Z * 0.09
                local angulo = math.rad(
                    7
                        + math.sin(fase) * 5
                        + math.noise(ponto.X * 0.05, ponto.Z * 0.05, instante * 0.2) * 4
                )
                local alvo = CFrame.Angles(angulo * registro.vento.Z, 0, -angulo * registro.vento.X)
                local maiorInfluencia = 0
                for _, colisao in colisoes do
                    local diferenca = ponto - colisao
                    local horizontal = Vector3.new(diferenca.X, 0, diferenca.Z)
                    local distancia = horizontal.Magnitude
                    if math.abs(diferenca.Y) < 6 and distancia < 5.5 and distancia > 0.001 then
                        local influencia = math.clamp((5.5 - distancia) / 3.5, 0, 1)
                        if influencia > maiorInfluencia then
                            maiorInfluencia = influencia
                            local direcao =
                                registro.quadro:VectorToObjectSpace(horizontal / distancia)
                            local inclinacao = math.rad(68) * influencia
                            alvo = alvo:Lerp(
                                CFrame.Angles(inclinacao * direcao.Z, 0, -inclinacao * direcao.X),
                                influencia
                            )
                        end
                    end
                end
                registro.osso.Transform =
                    registro.osso.Transform:Lerp(registro.repouso * alvo, suavizacao)
            end
        end
    end))
end

return ControladorGramaArticulada

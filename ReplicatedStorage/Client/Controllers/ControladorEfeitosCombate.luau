--!strict

local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Ciclo = game:GetService("RunService")
local Detritos = game:GetService("Debris")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoEfeitosCombate)
local Regras = require(Armazenamento.Shared.Combat.RegrasEfeitosCombate)

local Controlador = {}
local Tremor = require(script.Parent.TremorCombate)
local EfeitosEspada = require(script.Parent.EfeitosHabilidadesEspadas)
local conexoes: { RBXScriptConnection } = {}
local corridas: { [Model]: Instance } = {}
local golpes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
type RegistroDash = { Identificador: number, Personagem: Model, Efeito: Instance?, Som: Sound? }
local dashes: { [Player]: RegistroDash } = {}
local iniciado = false
local pastaLocal: Folder? = nil
local avisou = false

local function proteger(retorno: () -> ())
    local sucesso, erro = pcall(retorno)
    if not sucesso and not avisou then
        avisou = true
        warn("[EfeitosCombate] " .. tostring(erro))
    end
end

local function obterRaiz(personagem: any): BasePart?
    if
        typeof(personagem) ~= "Instance"
        or not personagem:IsA("Model")
        or not personagem:IsDescendantOf(Mundo)
    then
        return nil
    end
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    return if raiz and raiz:IsA("BasePart") then raiz else nil
end

local function perto(raiz: BasePart): boolean
    local camera = Mundo.CurrentCamera
    return camera ~= nil
        and (camera.CFrame.Position - raiz.Position).Magnitude <= Configuracao.DistanciaMaxima
end

local function desativar(efeito: Instance)
    for _, objeto in efeito:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            objeto.Enabled = false
        elseif objeto:IsA("Light") then
            objeto.Enabled = false
        elseif objeto:IsA("Sound") then
            objeto:Stop()
        end
    end
end

local function liberar(efeito: Instance?)
    if not efeito then
        return
    end
    desativar(efeito)
    Detritos:AddItem(efeito, Configuracao.DuracaoMaximaParticulas)
end

local function liberarDash(registro: RegistroDash)
    liberar(registro.Efeito)
    registro.Efeito = nil
    if registro.Som then
        registro.Som:Stop()
        registro.Som:Destroy()
        registro.Som = nil
    end
end

local function criarEfeito(nome: string, raiz: BasePart, continuo: boolean): Instance?
    local modelos = Armazenamento:FindFirstChild(Configuracao.Pasta)
    local modelo = if modelos then modelos:FindFirstChild(nome) else nil
    if not modelo or not pastaLocal then
        return nil
    end
    local recipiente = Instance.new("Folder")
    recipiente.Name = "Efeito" .. nome
    local copia = modelo:Clone()
    copia.Parent = recipiente
    local partes: { BasePart } = {}
    if copia:IsA("BasePart") then
        table.insert(partes, copia)
    end
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("BasePart") then
            table.insert(partes, objeto)
        end
    end
    local referencia = partes[1]
    local origem = if referencia then referencia.CFrame else CFrame.identity
    for _, parte in partes do
        local deslocamento = origem:ToObjectSpace(parte.CFrame)
        if nome == Configuracao.Corrida then
            deslocamento = CFrame.new(Configuracao.DeslocamentoCorrida)
        elseif nome == Configuracao.Dash then
            deslocamento *= CFrame.Angles(0, math.pi / 2, 0)
        end
        parte.Anchored = false
        parte.CanCollide = false
        parte.CanTouch = false
        parte.CanQuery = false
        parte.Massless = true
        parte.Transparency = 1
        parte.CFrame = raiz.CFrame * deslocamento
        local vinculo = Instance.new("WeldConstraint")
        vinculo.Part0 = raiz
        vinculo.Part1 = parte
        vinculo.Parent = parte
    end
    local duracao = 0
    for _, objeto in recipiente:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            objeto.Enabled = false
            duracao = math.max(duracao, objeto.Lifetime.Max / math.max(objeto.TimeScale, 0.01))
        elseif objeto:IsA("Attachment") and nome == Configuracao.Corrida then
            -- As pecas do mostruario ficam separadas no mapa; posicionar os emissores nos pes.
            local lado = if objeto.Name == "Attachment1" then -1 else 1
            objeto.CFrame = CFrame.new(lado * Configuracao.AfastamentoCorrida, 0, 0)
                * objeto.CFrame.Rotation
        end
    end
    recipiente.Parent = pastaLocal
    for _, objeto in recipiente:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            if continuo then
                objeto.Enabled = objeto:GetAttribute("EmissaoContinuaOriginal") == true
            else
                objeto:Emit(Regras.ObterQuantidade(objeto:GetAttribute("EmitCount")))
            end
        end
    end
    if not continuo then
        Detritos:AddItem(recipiente, math.min(Configuracao.DuracaoMaximaParticulas, duracao + 0.2))
    end
    return recipiente
end

local function tocarSom(nome: string, raiz: BasePart): Sound?
    local modelos = Armazenamento:FindFirstChild(Configuracao.Pasta)
    local sons = if modelos then modelos:FindFirstChild("Sons") else nil
    local modelo = if sons then sons:FindFirstChild(nome) else nil
    if not modelo or not modelo:IsA("Sound") then
        return nil
    end
    local som = modelo:Clone()
    som.Looped = false
    som.Volume *= Configuracao.Volume
    som.RollOffMinDistance = 8
    som.RollOffMaxDistance = Configuracao.DistanciaMaxima
    som.Parent = raiz
    -- O som fica sob a pasta temporaria por meio de um registro para limpeza global.
    local registro = Instance.new("ObjectValue")
    registro.Name = "SomTemporario"
    registro.Value = som
    registro.Parent = pastaLocal
    som.Ended:Once(function()
        som:Destroy()
        registro:Destroy()
    end)
    Detritos:AddItem(som, Configuracao.DuracaoMaximaSom)
    Detritos:AddItem(registro, Configuracao.DuracaoMaximaSom)
    som:Play()
    return som
end

local function apresentar(
    acao: string,
    dado: any,
    variante: any,
    inicio: any,
    direcao: any,
    solicitacao: any,
    personagem: any,
    geracao: any
)
    if acao == "EfeitoAcerto" then
        -- alvo, atacante, finalizador, variante, horario do servidor.
        if
            personagem == "Arcano" or not Regras.EventoAtual(solicitacao, Mundo:GetServerTimeNow())
        then
            return
        end
        local raiz = obterRaiz(dado)
        if raiz and perto(raiz) then
            criarEfeito(Configuracao.Corte, raiz, false)
            tocarSom(Regras.ObterSomAcerto(inicio == true), raiz)
        end
    elseif acao == "EfeitoCombate" then
        -- tipo, personagem, etapa, horario, geracao.
        if not Regras.EventoAtual(direcao, Mundo:GetServerTimeNow()) then
            return
        end
        local raiz = obterRaiz(variante)
        if not raiz then
            return
        end
        if dado == "Golpe" then
            if
                typeof(solicitacao) ~= "number"
                or solicitacao <= (golpes[variante] or -math.huge)
            then
                return
            end
            golpes[variante] = solicitacao
            EfeitosEspada.Golpe(variante)
            if variante == Jogadores.LocalPlayer.Character then
                Tremor.Disparar(inicio == 4)
            end
            if perto(raiz) then
                tocarSom(Configuracao.Sons.Golpe, raiz)
            end
        elseif dado == "Bloqueio" and perto(raiz) then
            criarEfeito(Configuracao.Bloqueio, raiz, false)
            tocarSom(Configuracao.Sons.Bloqueio, raiz)
        end
    elseif acao == "DashContato" then
        if
            dado == Jogadores.LocalPlayer
            and personagem == dado.Character
            and Regras.EventoAtual(inicio, Mundo:GetServerTimeNow())
        then
            Tremor.Disparar(true)
        end
    elseif acao == "DashIniciado" or acao == "DashEncerrado" then
        -- jogador, modalidade, inicio, identificador, dado, personagem.
        if typeof(dado) ~= "Instance" or not dado:IsA("Player") or typeof(direcao) ~= "number" then
            return
        end
        local anterior = dashes[dado]
        if anterior and direcao < anterior.Identificador then
            return
        end
        if acao == "DashEncerrado" then
            if anterior then
                liberarDash(anterior)
            end
            dashes[dado] =
                { Identificador = direcao, Personagem = personagem, Efeito = nil, Som = nil }
        else
            if anterior and direcao == anterior.Identificador then
                return
            end
            if
                not Regras.EventoAtual(inicio, Mundo:GetServerTimeNow())
                or dado.Character ~= personagem
            then
                return
            end
            if anterior then
                liberarDash(anterior)
            end
            local registro: RegistroDash =
                { Identificador = direcao, Personagem = personagem, Efeito = nil, Som = nil }
            dashes[dado] = registro
            local raiz = obterRaiz(personagem)
            if raiz and perto(raiz) and variante == "Tras" then
                registro.Som = tocarSom(Configuracao.Sons.Dash, raiz)
            end
        end
    end
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    pastaLocal = Instance.new("Folder")
    pastaLocal.Name = "EfeitosCombateLocais"
    pastaLocal.Parent = Mundo
    local remoto =
        Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
    table.insert(
        conexoes,
        remoto.OnClientEvent:Connect(function(...)
            local argumentos = table.pack(...)
            proteger(function()
                apresentar(table.unpack(argumentos, 1, argumentos.n))
            end)
        end)
    )
    local acumulado = 0
    table.insert(
        conexoes,
        Ciclo.Heartbeat:Connect(function(intervalo)
            acumulado += intervalo
            if acumulado < Configuracao.IntervaloCorrida then
                return
            end
            acumulado = 0
            proteger(function()
                local vistos: { [Model]: boolean } = {}
                for _, jogador in
                    (if Configuracao.ExibirEfeitosCorrida then Jogadores:GetPlayers() else {})
                do
                    local personagem = jogador.Character
                    local raiz = obterRaiz(personagem)
                    local humanoide = if personagem
                        then personagem:FindFirstChildOfClass("Humanoid")
                        else nil
                    if
                        personagem
                        and raiz
                        and humanoide
                        and perto(raiz)
                        and Regras.PodeEmitirCorrida(
                            jogador:GetAttribute("Correndo") == true,
                            jogador:GetAttribute("CombatAction"),
                            humanoide.FloorMaterial ~= Enum.Material.Air,
                            Vector3.new(
                                raiz.AssemblyLinearVelocity.X,
                                0,
                                raiz.AssemblyLinearVelocity.Z
                            ).Magnitude,
                            humanoide.Health <= 0
                                or humanoide.Sit
                                or humanoide.PlatformStand
                                or jogador:GetAttribute("Ragdoll") == true
                                or jogador:GetAttribute("Atordoado") == true
                        )
                    then
                        vistos[personagem] = true
                        if not corridas[personagem] then
                            corridas[personagem] = criarEfeito(Configuracao.Corrida, raiz, true)
                        end
                    end
                end
                for personagem, efeito in corridas do
                    if not vistos[personagem] then
                        liberar(efeito)
                        corridas[personagem] = nil
                    end
                end
                for jogador, registro in dashes do
                    if
                        jogador.Character ~= registro.Personagem or not registro.Personagem.Parent
                    then
                        liberarDash(registro)
                        dashes[jogador] = nil
                    end
                end
            end)
        end)
    )
    table.insert(
        conexoes,
        Jogadores.PlayerRemoving:Connect(function(jogador)
            local registro = dashes[jogador]
            if registro then
                liberarDash(registro)
            end
            dashes[jogador] = nil
        end)
    )
end

function Controlador.Parar()
    Tremor.Parar()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    table.clear(corridas)
    table.clear(dashes)
    table.clear(golpes)
    if pastaLocal then
        for _, objeto in pastaLocal:GetChildren() do
            if objeto:IsA("ObjectValue") and objeto.Value then
                objeto.Value:Destroy()
            end
        end
        pastaLocal:Destroy()
        pastaLocal = nil
    end
    iniciado = false
    avisou = false
end

return Controlador

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Deposito = game:GetService("ServerStorage")
local Jogadores = game:GetService("Players")
local Colecao = game:GetService("CollectionService")
local Ciclo = game:GetService("RunService")
local Http = game:GetService("HttpService")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoSalasChefe)
local DungeonConfig = require(Armazenamento.Shared.Config.DungeonConfig)
local Inimigos = require(Armazenamento.Shared.Definitions.EnemyDefinitions)
local Salas = require(Armazenamento.Shared.Definitions.EncounterRoomDefinitions)
local Gestor = require(script.Parent.GestorSalaChefe)
local Porta = require(script.Parent.PortaNevoaChefe)
local ConteudoVisual = require(script.Parent.ConteudoVisualEncontro)
local Cooldown = require(Armazenamento.Shared.Utils.Cooldown)
local LimitesRemotes = require(Armazenamento.Shared.Config.LimitesRemotes)

local Servico = {}
local ultimasSolicitacoesSalas: { [Player]: number } = {}
local ultimosEstadosSala: { [Player]: { [string]: number } } = {}

-- Cooldown por jogador, ação e sala de EstadoSalaChefe; false descarta o pedido.
-- A chave inclui a sala: várias salas terminam de carregar juntas e cada uma precisa da sua confirmação.
local function liberarCooldownSala(jogador: Player, chave: string, intervalo: number): boolean
    local registros = ultimosEstadosSala[jogador]
    if not registros then
        registros = {}
        ultimosEstadosSala[jogador] = registros
    end
    local agora = os.clock()
    if not Cooldown.estaDisponivel(registros[chave], agora, intervalo) then
        return false
    end
    registros[chave] = agora
    return true
end
local registros: { [string]: any } = {}
local ocupacoes: { [Player]: any } = {}
local transferencias: { [Player]: any } = {}
local conexoes: { RBXScriptConnection } = {}
local pasta: Folder
local inimigos: any
local cargas: any
local combate: any
local remoto: RemoteEvent
local parado = true
local aleatorio = Random.new()
local prepararDisponivel: (any) -> ()

-- Pré-carga sob demanda: anunciar as 13+ arenas de uma vez faz o cliente enfileirar um PreloadAsync por
-- arena (mais um a cada nova tentativa) e todos estouram LimiteCarregamento. Só se anuncia arena cuja
-- porta está perto do jogador, com no máximo MAXIMO_PENDENTES ainda não confirmadas por jogador.
local RAIO_ANTECIPACAO = 160
local MAXIMO_PENDENTES = 2
local PERIODO_ANTECIPACAO = 1
local anunciadas: { [Player]: { [string]: number } } = {}

local function anunciarArena(registro: any, jogador: Player)
    local arena = registro.ArenaPreparada
    if not arena then
        return
    end
    remoto:FireClient(
        jogador,
        "Antecipar",
        registro.Identificador,
        arena.Chegada.Position,
        { Versao = arena.Versao, Conteudo = arena.ConteudoVisual }
    )
end

local function sortear(definicoes: { any }, campo: string, gerador: Random): any
    local total = 0
    for _, definicao in definicoes do
        total += math.max(0, definicao[campo])
    end
    assert(total > 0, "Sorteio sem pesos positivos")
    local valor = gerador:NextNumber(0, total)
    for _, definicao in definicoes do
        valor -= math.max(0, definicao[campo])
        if valor <= 0 then
            return definicao
        end
    end
    return definicoes[#definicoes]
end

function Servico.EscolherIdDefinicaoInimigo(gerador: Random?): string
    return sortear(Inimigos.ObterTodos(), "SpawnWeight", gerador or aleatorio).Id
end

function Servico.EscolherDefinicaoSala(gerador: Random?): any
    return sortear(Salas.ObterTodos(), "Weight", gerador or aleatorio)
end

local function obterModelos(): Folder
    return Deposito.Content.Props.Cave.EncounterRooms
end

local function personagemValido(jogador: Player, permitirImpedido: boolean?): (Model?, BasePart?)
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
    if
        jogador.Parent ~= Jogadores
        or not humanoide
        or humanoide.Health <= 0
        or not raiz
        or not raiz:IsA("BasePart")
    then
        return nil, nil
    end
    if
        not permitirImpedido
        and (
            jogador:GetAttribute("Ragdoll")
            or jogador:GetAttribute("Atordoado")
            or humanoide.PlatformStand
        )
    then
        return nil, nil
    end
    return personagem, raiz
end

local function projetarNoPiso(quadro: CFrame, ignorar: { Instance }): CFrame
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = ignorar
    parametros.RespectCanCollide = true
    local contato = workspace:Raycast(
        quadro.Position + Vector3.new(0, 8, 0),
        Vector3.new(0, -24, 0),
        parametros
    )
    assert(contato and contato.Normal.Y > 0.5, "Ponto de transporte sem piso seguro")
    return CFrame.new(contato.Position + Vector3.new(0, 3, 0)) * quadro.Rotation
end

local function atualizarEstado(registro: any, fase: string, jogador: Player?, prazo: number)
    local estadoExibido = if fase == "Disponivel" and not registro.ArenaPreparada
        then "Carregando"
        else fase
    registro.Portal:SetAttribute("EstadoSala", estadoExibido)
    registro.Portal:SetAttribute("PrazoSala", prazo)
    registro.Portal:SetAttribute("OcupanteSala", if jogador then jogador.UserId else 0)
    registro.Prompt.ObjectText = if estadoExibido == "Carregando"
        then "Preparando sala..."
        elseif fase == "Disponivel" then "Sala do chefe"
        elseif fase == "Recarga" then "Chefe em recuperação"
        else "Sala ocupada"
    if jogador and jogador.Parent == Jogadores then
        remoto:FireClient(jogador, "Estado", registro.Identificador, fase, prazo)
    end
    registro.Prompt.Enabled = fase ~= "Disponivel" or registro.ArenaPreparada ~= nil
    if fase == "Disponivel" and not parado then
        task.defer(prepararDisponivel, registro)
    end
end

local function vincularPrompt(
    prompt: ProximityPrompt,
    gestor: any,
    saida: boolean,
    recipiente: { RBXScriptConnection }
)
    table.insert(
        recipiente,
        prompt.PromptButtonHoldBegan:Connect(function(jogador)
            gestor:IniciarInteracao(jogador, saida)
        end)
    )
    table.insert(
        recipiente,
        prompt.PromptButtonHoldEnded:Connect(function(jogador)
            -- O motor pode emitir End antes de Triggered ao completar o hold.
            gestor:FinalizarInteracao(jogador)
        end)
    )
    table.insert(
        recipiente,
        prompt.Triggered:Connect(function(jogador)
            gestor:ConcluirInteracao(jogador, saida)
        end)
    )
end

local function prepararArena(registro: any): any
    local id = registro.Socket:GetAttribute("IdInimigoFixo")
    if registro.Identificador == Configuracao.IdEntradaElementalFixa then
        id = "CaveGuardian"
    end
    if typeof(id) ~= "string" then
        id = Servico.EscolherIdDefinicaoInimigo()
    end
    assert(Inimigos.ObterPorId(id), "Inimigo desconhecido")
    local definicao = Servico.EscolherDefinicaoSala()
    local fixa = registro.Socket:GetAttribute("ModeloSalaFixo")
    if registro.Identificador == Configuracao.IdEntradaElementalFixa then
        fixa = "ArenaGuardiao"
    end
    if typeof(fixa) == "string" then
        definicao = assert(Salas.ObterPorId(fixa), "Sala fixa desconhecida")
    end
    if typeof(fixa) ~= "string" and id == "CaveGuardian" then
        definicao = assert(Salas.ObterPorId("ArenaGuardiao"), "Arena do guardiao ausente")
    end
    local modelo = obterModelos():FindFirstChild(definicao.TemplateName)
    assert(modelo and modelo:IsA("Model"), "Template de sala ausente")
    local sala = modelo:Clone()
    registro.VersaoArena += 1
    local arena: any = { Sala = sala, Conexoes = {}, Versao = registro.VersaoArena }
    registro.ArenaPreparada = arena -- Limpa inclusive uma preparacao parcial que falhar.
    sala.Name = registro.Identificador .. "_Arena"
    sala:SetAttribute("EncounterId", registro.Identificador)
    sala:SetAttribute("RoomTemplateId", definicao.Id)
    sala:SetAttribute("Generation", arena.Versao)
    sala.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    sala:PivotTo(registro.QuadroArena)
    sala.Parent = pasta
    Colecao:AddTag(sala, "EncounterRoom")
    local limites = sala:FindFirstChild("RoomBounds", true)
    local origem = sala:FindFirstChild("EnemyAnchor", true)
    local saque = sala:FindFirstChild("LootAnchor", true)
    assert(
        limites
            and limites:IsA("BasePart")
            and origem
            and origem:IsA("BasePart")
            and saque
            and saque:IsA("BasePart"),
        "Arena incompleta"
    )
    arena.Chegada = projetarNoPiso(registro.QuadroArena * CFrame.new(0, 4, -6), {})
    local nevoa = Deposito.Content.Props.Cave.NevoaChefe :: MeshPart
    local _, prompt, barreira = Porta.Criar(sala, registro.QuadroArena, nevoa)
    prompt.ActionText = "Sair"
    prompt.ObjectText = "Voltar à caverna"
    arena.PontoSaida = barreira.CFrame * CFrame.new(0, -3, -2)
    local apoio = prompt.Parent :: Attachment
    apoio.Position = Vector3.new(0, -3, -2)
    vincularPrompt(prompt, registro.Gestor, true, arena.Conexoes)
    sala:SetAttribute("EnemyDefinitionId", id)
    local criado = inimigos:CriarEncontro(
        {
            EncounterId = registro.Identificador,
            SocketId = registro.Identificador,
            Room = sala,
            RoomBounds = limites,
            EnemyAnchor = origem,
            LootAnchor = saque,
            ReturnPoint = registro.Socket,
            AguardarOcupante = true,
        },
        id,
        function(recarga: number, bau: string?)
            local jogador = registro.Gestor.Ocupante
            if registro.Gestor.Arena ~= arena or not jogador then
                return
            end
            registro.Gestor:Vencer(registro.Gestor.Geracao, recarga, bau)
            if jogador.Parent == Jogadores and workspace.StreamingEnabled then
                task.spawn(function()
                    pcall(function()
                        jogador:RequestStreamAroundAsync(
                            registro.Retorno.Position,
                            Configuracao.LimiteCarregamento
                        )
                    end)
                end)
            end
        end
    )
    assert(criado, "Falha ao criar chefe")
    arena.ConteudoVisual = ConteudoVisual.Obter({ sala, criado })
    return arena
end

prepararDisponivel = function(registro: any)
    if
        parado
        or registros[registro.Identificador] ~= registro
        or registro.PreparandoArena
        or registro.ArenaPreparada
        or registro.Gestor.Fase ~= "Disponivel"
    then
        return
    end
    registro.PreparandoArena = true
    local sucesso, falha = pcall(prepararArena, registro)
    registro.PreparandoArena = false
    if not sucesso or parado or registros[registro.Identificador] ~= registro then
        local arena = registro.ArenaPreparada
        registro.ArenaPreparada = nil
        inimigos:EncerrarEncontro(registro.Identificador)
        if arena then
            for _, conexao in arena.Conexoes do
                conexao:Disconnect()
            end
            arena.Sala:Destroy()
        end
        registro.ProximaPreparacao = os.clock() + 5
        if not sucesso then
            warn(
                "[SalasChefe] Preparacao antecipada "
                    .. registro.Identificador
                    .. ": "
                    .. tostring(falha)
            )
        end
        return
    end
    table.clear(registro.ClientesProntos)
    atualizarEstado(registro, "Disponivel", nil, 0)
    -- O anúncio é feito por anunciarProximos (varredura periódica), só para quem está perto.
end

-- Anuncia as arenas próximas ao jogador (mais perto primeiro). forcar reenvia as já anunciadas.
local function anunciarProximos(jogador: Player, forcar: boolean)
    local _, raiz = personagemValido(jogador, true)
    if not raiz then
        return
    end
    local enviadas = anunciadas[jogador]
    if not enviadas then
        enviadas = {}
        anunciadas[jogador] = enviadas
    end
    local candidatas: { { registro: any, distancia: number, enviada: boolean } } = {}
    local pendentes = 0
    for identificador, registro in registros do
        local arena = registro.ArenaPreparada
        if arena then
            local enviada = enviadas[identificador] == arena.Versao
            local distancia = (raiz.Position - registro.Socket.Position).Magnitude
            if
                enviada
                and distancia <= RAIO_ANTECIPACAO
                and registro.ClientesProntos[jogador] ~= arena.Versao
            then
                pendentes += 1
            end
            if distancia <= RAIO_ANTECIPACAO and (forcar or not enviada) then
                table.insert(
                    candidatas,
                    { registro = registro, distancia = distancia, enviada = enviada }
                )
            end
        end
    end
    table.sort(candidatas, function(a, b)
        return a.distancia < b.distancia
    end)
    for _, item in candidatas do
        if item.enviada or pendentes < MAXIMO_PENDENTES then
            local arena = item.registro.ArenaPreparada
            anunciarArena(item.registro, jogador)
            enviadas[item.registro.Identificador] = arena.Versao
            if not item.enviada then
                pendentes += 1
            end
        end
    end
end

local function transferir(registro: any, jogador: Player, personagem: Model, arena: any): boolean
    local identificador = Http:GenerateGUID(false)
    local transferencia =
        { Identificador = identificador, Pronto = false, Falhou = false, Personagem = personagem }
    transferencias[jogador] = transferencia
    remoto:FireClient(
        jogador,
        "Preparar",
        identificador,
        arena.Chegada.Position,
        { Sala = registro.Identificador, Versao = arena.Versao }
    )
    local limite = os.clock() + Configuracao.LimiteCarregamento
    while not transferencia.Pronto and not transferencia.Falhou and os.clock() < limite do
        if
            jogador.Character ~= personagem
            or registro.Gestor.Ocupante ~= jogador
            or registro.Gestor.Fase ~= "Preparando"
        then
            break
        end
        task.wait(0.05)
    end
    if transferencias[jogador] == transferencia then
        transferencias[jogador] = nil
    end
    local atual, raiz = personagemValido(jogador)
    if
        transferencia.Falhou
        or not transferencia.Pronto
        or atual ~= personagem
        or not raiz
        or registro.Gestor.Fase ~= "Preparando"
    then
        if jogador.Parent == Jogadores then
            remoto:FireClient(jogador, "Cancelar", identificador)
        end
        return false
    end
    raiz.AssemblyLinearVelocity = Vector3.zero
    raiz.AssemblyAngularVelocity = Vector3.zero
    personagem:PivotTo(arena.Chegada)
    remoto:FireClient(jogador, "Concluir", identificador)
    return true
end

function Servico:ConstruirEncontro(socket: BasePart, quadroArena: CFrame?)
    assert(not parado, "Masmorra parada")
    local identificador = tostring(socket:GetAttribute("SocketId") or socket.Name)
    assert(not registros[identificador], "Entrada de chefe duplicada")
    local portal, prompt = Porta.Criar(pasta, socket.CFrame, Deposito.Content.Props.Cave.NevoaChefe)
    local posicao = socket.CFrame * CFrame.new(0, 4, 6)
    local retorno = projetarNoPiso(
        CFrame.lookAt(posicao.Position, posicao.Position - socket.CFrame.LookVector),
        { portal }
    )
    local registro: any = {
        Identificador = identificador,
        Socket = socket,
        Portal = portal,
        Prompt = prompt,
        Retorno = retorno,
        QuadroArena = assert(quadroArena, "Posicao de arena ausente"),
        Conexoes = {},
        VersaoArena = 0,
        ClientesProntos = {},
        ProximaPreparacao = 0,
    }
    portal:SetAttribute("IdentificadorSala", identificador)
    registros[identificador] = registro
    local gestor = Gestor.novo({
        Agora = function()
            return workspace:GetServerTimeNow()
        end,
        ValidarInteracao = function(jogador: Player, saida: boolean)
            local _, raiz = personagemValido(jogador)
            local apoio = prompt.Parent :: Attachment
            local destino = if saida
                then registro.Gestor.Arena and registro.Gestor.Arena.PontoSaida
                else apoio.WorldCFrame
            return not parado
                and raiz ~= nil
                and destino ~= nil
                and (raiz.Position - destino.Position).Magnitude
                    <= Configuracao.AlcanceInteracao
        end,
        PodeEntrar = function(jogador: Player)
            return not parado
                and registro.ArenaPreparada ~= nil
                and registro.ClientesProntos[jogador] == registro.ArenaPreparada.Versao
                and personagemValido(jogador) ~= nil
                and not ocupacoes[jogador]
                and not cargas:ObterCargaTransportada(jogador)
                and not jogador:GetAttribute("CarryingVulnerableCargo")
        end,
        Vincular = function(jogador: Player, atual: any)
            ocupacoes[jogador] = atual
            jogador:SetAttribute("SalaChefeAtual", identificador)
            local personagem = jogador.Character
            local humanoide = if personagem
                then personagem:FindFirstChildOfClass("Humanoid")
                else nil
            if humanoide then
                registro.ConexaoMorte = humanoide.Died:Connect(function()
                    atual:Encerrar("Morte")
                end)
            end
            registro.ConexaoPersonagem = jogador.CharacterRemoving:Connect(function()
                atual:Encerrar("Morte")
            end)
        end,
        Preparar = function(_jogador: Player, _geracao: number)
            local arena = assert(registro.ArenaPreparada, "Arena ainda nao disponivel")
            registro.ArenaPreparada = nil
            return arena
        end,
        Transferir = function(jogador: Player, personagem: Model, arena: any)
            if not transferir(registro, jogador, personagem, arena) then
                return false
            end
            return inimigos:AtivarEncontro(identificador, jogador)
        end,
        MoverBau = function(bau: string, preservar: Player?)
            if preservar and not personagemValido(preservar, true) then
                preservar = nil
            end
            return cargas:ReposicionarCarga(
                bau,
                registro.Retorno.Position - Vector3.new(0, 3, 0),
                preservar
            )
        end,
        Retornar = function(jogador: Player, personagem: Model?, motivo: string)
            if motivo == "Desconexao" or motivo == "Morte" then
                return true
            end
            if jogador.Parent ~= Jogadores or jogador.Character ~= personagem or not personagem then
                return true
            end
            local _, raiz = personagemValido(jogador, true)
            if not raiz then
                return true
            end
            -- A recompensa foi transferida antes de retirar o corpo da arena.
            remoto:FireClient(jogador, "Retornar", identificador)
            if workspace.StreamingEnabled then
                task.spawn(function()
                    pcall(function()
                        jogador:RequestStreamAroundAsync(
                            retorno.Position,
                            Configuracao.LimiteCarregamento
                        )
                    end)
                end)
            end
            task.wait(Configuracao.DuracaoTransicao)
            if jogador.Character ~= personagem then
                return true
            end
            raiz.AssemblyLinearVelocity = Vector3.zero
            raiz.AssemblyAngularVelocity = Vector3.zero
            personagem:PivotTo(retorno)
            return true
        end,
        Expulsar = function(jogador: Player, personagem: Model?)
            if jogador.Character ~= personagem or not personagemValido(jogador, true) then
                return
            end
            local direcao = -socket.CFrame.LookVector * Vector3.new(1, 0, 1)
            combate:AplicarRagdoll(
                jogador,
                direcao.Unit * Configuracao.VelocidadeExpulsao
                    + Vector3.new(0, Configuracao.ElevacaoExpulsao, 0),
                nil,
                Configuracao.DuracaoRagdollExpulsao
            )
        end,
        Limpar = function(arena: any)
            inimigos:EncerrarEncontro(identificador)
            if arena then
                for _, conexao in arena.Conexoes do
                    conexao:Disconnect()
                end
                arena.Sala:Destroy()
            end
        end,
        Desvincular = function(jogador: Player, atual: any)
            if ocupacoes[jogador] == atual then
                ocupacoes[jogador] = nil
            end
            transferencias[jogador] = nil
            if registro.ConexaoMorte then
                registro.ConexaoMorte:Disconnect()
                registro.ConexaoMorte = nil
            end
            if registro.ConexaoPersonagem then
                registro.ConexaoPersonagem:Disconnect()
                registro.ConexaoPersonagem = nil
            end
            jogador:SetAttribute("SalaChefeAtual", nil)
            if jogador.Parent == Jogadores then
                remoto:FireClient(jogador, "Limpar", identificador)
            end
        end,
        AtualizarEstado = function(fase: string, jogador: Player?, prazo: number)
            atualizarEstado(registro, fase, jogador, prazo)
        end,
        InformarFalha = function(falha: string)
            warn("[SalasChefe] " .. identificador .. ": " .. falha)
        end,
    })
    registro.Gestor = gestor
    vincularPrompt(prompt, gestor, false, registro.Conexoes)
    gestor:AtualizarEstado()
end

function Servico:Inicializar(
    servicoInimigos: any,
    servicoCargas: any,
    servicoCombate: any,
    evento: RemoteEvent
)
    assert(self:Parar(), "Aguarde a finalizacao da masmorra anterior")
    inimigos, cargas, combate, remoto = servicoInimigos, servicoCargas, servicoCombate, evento
    local previa = workspace:FindFirstChild("PreviaSalasMina")
    if previa then
        previa:Destroy()
    end
    local previaPortas = workspace:FindFirstChild("PreviaPortasChefes")
    if previaPortas then
        previaPortas:Destroy()
    end
    local previaGuardiao = workspace:FindFirstChild("PreviaArenaGuardiao")
    if previaGuardiao then
        previaGuardiao:Destroy()
    end
    local antiga = workspace:FindFirstChild("RUM_RuntimeDungeon")
    if antiga then
        antiga:Destroy()
    end
    pasta = Instance.new("Folder")
    pasta.Name = "RUM_RuntimeDungeon"
    pasta.Parent = workspace
    local sockets = {}
    for _, instancia in Colecao:GetTagged("EncounterSocket") do
        if instancia:IsA("BasePart") and instancia:IsDescendantOf(workspace) then
            table.insert(sockets, instancia)
        end
    end
    table.sort(sockets, function(a, b)
        return tostring(a:GetAttribute("SocketId")) < tostring(b:GetAttribute("SocketId"))
    end)
    -- ActiveEncounters é o mínimo: o mapa pode ter mais entradas (Dev/NovasSalasChefe).
    assert(#sockets >= DungeonConfig.ActiveEncounters, "Entradas de chefe insuficientes")
    local maior = Vector3.zero
    for _, modelo in obterModelos():GetChildren() do
        if modelo:IsA("Model") then
            local _, tamanho = modelo:GetBoundingBox()
            maior = Vector3.new(
                math.max(maior.X, tamanho.X),
                math.max(maior.Y, tamanho.Y),
                math.max(maior.Z, tamanho.Z)
            )
        end
    end
    local caverna = workspace.RUM_MVP.CaveSector :: Model
    local quadro, tamanho = caverna:GetBoundingBox()
    local raio = tamanho.Magnitude / 2
    local origem = quadro.Position
        + Vector3.new(raio + Configuracao.DistanciaCaverna + maior.Magnitude, 0, 0)
    parado = false
    for indice, socket in sockets do
        self:ConstruirEncontro(
            socket,
            CFrame.new(
                origem
                    + Vector3.new(
                        0,
                        0,
                        (indice - 1) * (maior.Magnitude + Configuracao.MargemArenas)
                    )
            )
        )
    end
    table.insert(
        conexoes,
        remoto.OnServerEvent:Connect(function(jogador, acao, identificador, versao)
            if typeof(acao) ~= "string" then
                return
            end
            if acao == "SolicitarSalas" then
                local agora = os.clock()
                if
                    not Cooldown.estaDisponivel(
                        ultimasSolicitacoesSalas[jogador],
                        agora,
                        LimitesRemotes.SolicitarSalas
                    )
                then
                    return
                end
                ultimasSolicitacoesSalas[jogador] = agora
                anunciarProximos(jogador, true)
                return
            elseif acao == "SalaPronta" and typeof(identificador) == "string" then
                local registro = registros[identificador]
                -- Só salas existentes geram chave de cooldown, para o cliente não inflar a tabela.
                if
                    not registro
                    or not liberarCooldownSala(
                        jogador,
                        "SalaPronta:" .. identificador,
                        LimitesRemotes.SalaPronta
                    )
                then
                    return
                end
                if
                    registro
                    and registro.ArenaPreparada
                    and versao == registro.ArenaPreparada.Versao
                then
                    registro.ClientesProntos[jogador] = versao
                end
                return
            end
            local transferencia = transferencias[jogador]
            if
                typeof(identificador) == "string"
                and transferencia
                and transferencia.Identificador == identificador
                and transferencia.Personagem == jogador.Character
            then
                if
                    acao == "Pronto"
                    and liberarCooldownSala(jogador, "Pronto:" .. identificador, LimitesRemotes.Pronto)
                then
                    transferencia.Pronto = true
                elseif
                    acao == "FalhaCarregamento"
                    and liberarCooldownSala(
                        jogador,
                        "FalhaCarregamento:" .. identificador,
                        LimitesRemotes.FalhaCarregamento
                    )
                then
                    transferencia.Falhou = true
                end
            end
        end)
    )
    table.insert(
        conexoes,
        Jogadores.PlayerRemoving:Connect(function(jogador)
            self:LiberarJogador(jogador)
        end)
    )
    table.clear(anunciadas)
    local acumulado = 0
    local acumuladoAntecipacao = 0
    table.insert(
        conexoes,
        Ciclo.Heartbeat:Connect(function(intervalo)
            acumulado += intervalo
            acumuladoAntecipacao += intervalo
            if acumulado < 0.1 then
                return
            end
            acumulado = 0
            if acumuladoAntecipacao >= PERIODO_ANTECIPACAO then
                acumuladoAntecipacao = 0
                for _, jogador in Jogadores:GetPlayers() do
                    anunciarProximos(jogador, false)
                end
            end
            for _, registro in registros do
                registro.Gestor:Atualizar()
                if
                    registro.Gestor.Fase == "Disponivel"
                    and os.clock() >= registro.ProximaPreparacao
                then
                    prepararDisponivel(registro)
                end
            end
        end)
    )
end

function Servico:LiberarJogador(jogador: Player)
    ultimasSolicitacoesSalas[jogador] = nil
    ultimosEstadosSala[jogador] = nil
    anunciadas[jogador] = nil
    local gestor = ocupacoes[jogador]
    if gestor then
        gestor:Encerrar("Desconexao")
    end
    for _, registro in registros do
        registro.Gestor:CancelarInteracao(jogador)
        registro.ClientesProntos[jogador] = nil
    end
end

function Servico:ObterQuantidadeEncontrosAtivos(): number
    local quantidade = 0
    for _ in registros do
        quantidade += 1
    end
    return quantidade
end

function Servico:Parar(): boolean
    parado = true
    local concluido = true
    for _, registro in registros do
        local arena = registro.ArenaPreparada
        if arena then
            inimigos:EncerrarEncontro(registro.Identificador)
            for _, conexao in arena.Conexoes do
                conexao:Disconnect()
            end
            arena.Sala:Destroy()
            registro.ArenaPreparada = nil
        end
        if not registro.Gestor:Parar() then
            concluido = false
        end
    end
    if not concluido then
        return false
    end -- Nao apagar uma arena com retorno/saque pendente.
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    for _, registro in registros do
        for _, conexao in registro.Conexoes do
            conexao:Disconnect()
        end
        registro.Portal:Destroy()
    end
    table.clear(registros)
    table.clear(ocupacoes)
    table.clear(transferencias)
    return true
end

return Servico

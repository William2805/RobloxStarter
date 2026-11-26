--!strict

-- Movimento local do elemental: o jogador dono da sala (posse de rede da raiz) segue o plano
-- amostrado enviado pelo servidor; o servidor apenas valida. Quem nao e dono nao aplica nada.

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local ConfiguracaoDash = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local ImpulsoHorizontal = require(Armazenamento.Shared.Utils.ImpulsoHorizontal)

local MAX_PONTOS = 200
local GANHO_CORRECAO = 8
local VELOCIDADE_MAXIMA = 120
local TEMPO_EXTRA = 0.15

local MovimentoElementalLocal = {}

type Plano = {
    Identificador: number,
    Tipo: string,
    Instante: number,
    Duracao: number,
    Pontos: { Vector3 },
    Olhar: Vector3?,
}

type Execucao = {
    Plano: Plano,
    Raiz: BasePart,
    Impulso: LinearVelocity,
    Apoio: Attachment,
    Alinhamento: AlignOrientation?,
    ApoioRotacao: Attachment?,
}

local planos: { [Model]: Plano } = {}
local execucoes: { [Model]: Execucao } = {}
local ultimoIdentificador: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local conexao: RBXScriptConnection? = nil

local function liberar(modelo: Model)
    local atual = execucoes[modelo]
    execucoes[modelo] = nil
    if not atual then
        return
    end
    atual.Impulso:Destroy()
    atual.Apoio:Destroy()
    if atual.Alinhamento then
        atual.Alinhamento:Destroy()
    end
    if atual.ApoioRotacao then
        atual.ApoioRotacao:Destroy()
    end
end

local function encerrar(modelo: Model)
    local atual = execucoes[modelo]
    planos[modelo] = nil
    liberar(modelo)
    if atual and atual.Raiz.Parent and atual.Raiz.ReceiveAge == 0 then
        local velocidade = atual.Raiz.AssemblyLinearVelocity
        atual.Raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
    end
end

local function amostrar(plano: Plano, tempo: number): (Vector3, Vector3)
    local pontos = plano.Pontos
    local taxa = Configuracao.MovimentoCliente.TaxaAmostras
    local posicaoIndice = math.clamp(tempo * taxa, 0, #pontos - 1)
    local base = math.floor(posicaoIndice)
    local proximo = math.min(base + 1, #pontos - 1)
    local fracao = posicaoIndice - base
    local a = pontos[base + 1]
    local b = pontos[proximo + 1]
    local velocidade = if proximo > base then (b - a) * taxa else Vector3.zero
    return a:Lerp(b, fracao), velocidade
end

local function criarExecucao(raiz: BasePart, plano: Plano): Execucao
    local impulso, apoio =
        ImpulsoHorizontal.Criar(raiz, Vector3.zero, "ImpulsoElemental", ConfiguracaoDash.ForcaMaxima)
    local alinhamento: AlignOrientation? = nil
    local apoioRotacao: Attachment? = nil
    if plano.Olhar then
        apoioRotacao = Instance.new("Attachment")
        apoioRotacao.Name = "ApoioRotacaoElemental"
        apoioRotacao.Parent = raiz
        local novo = Instance.new("AlignOrientation")
        novo.Name = "RotacaoElemental"
        novo.Mode = Enum.OrientationAlignmentMode.OneAttachment
        novo.Attachment0 = apoioRotacao
        novo.RigidityEnabled = false
        novo.Responsiveness = 30
        novo.MaxTorque = ConfiguracaoDash.ForcaMaxima
        novo.Parent = raiz
        alinhamento = novo
    end
    return {
        Plano = plano,
        Raiz = raiz,
        Impulso = impulso,
        Apoio = apoio,
        Alinhamento = alinhamento,
        ApoioRotacao = apoioRotacao,
    }
end

local function aoAtualizar()
    local agora = Mundo:GetServerTimeNow()
    for modelo, plano in planos do
        local raiz = modelo.PrimaryPart or modelo:FindFirstChild("HumanoidRootPart")
        if not modelo:IsDescendantOf(Mundo) or not raiz or not raiz:IsA("BasePart") then
            encerrar(modelo)
            continue
        end
        local decorrido = agora - plano.Instante
        if decorrido >= plano.Duracao + TEMPO_EXTRA then
            encerrar(modelo)
            continue
        end
        -- Sem posse de rede (ReceiveAge > 0) a replicacao vence; nao aplicamos nada.
        if raiz.ReceiveAge ~= 0 then
            liberar(modelo)
            continue
        end
        if decorrido < 0 then
            continue
        end
        local execucao = execucoes[modelo]
        if not execucao or execucao.Plano ~= plano or execucao.Raiz ~= raiz then
            liberar(modelo)
            execucao = criarExecucao(raiz, plano)
            execucoes[modelo] = execucao
        end
        local alvo, velocidadeAmostra = amostrar(plano, math.min(decorrido, plano.Duracao))
        local ate = if decorrido >= plano.Duracao then Vector3.zero else velocidadeAmostra
        local erro = (alvo - raiz.Position) * Vector3.new(1, 0, 1)
        local velocidade = Vector3.new(ate.X, 0, ate.Z) + erro * GANHO_CORRECAO
        if velocidade.Magnitude > VELOCIDADE_MAXIMA then
            velocidade = velocidade.Unit * VELOCIDADE_MAXIMA
        end
        execucao.Impulso.PlaneVelocity = Vector2.new(velocidade.X, velocidade.Z)
        local alinhamento = execucao.Alinhamento
        if alinhamento and plano.Olhar then
            local direcao = Vector3.new(plano.Olhar.X, 0, plano.Olhar.Z)
            if direcao.Magnitude > 0.001 then
                alinhamento.CFrame = CFrame.lookAt(Vector3.zero, direcao)
            end
        end
    end
    if next(planos) == nil and conexao then
        conexao:Disconnect()
        conexao = nil
    end
end

local function planoValido(plano: any): boolean
    if type(plano) ~= "table" then
        return false
    end
    local pontos = plano.Pontos
    if
        type(plano.Identificador) ~= "number"
        or type(plano.Tipo) ~= "string"
        or type(plano.Instante) ~= "number"
        or type(plano.Duracao) ~= "number"
        or plano.Duracao <= 0
        or type(pontos) ~= "table"
        or #pontos < 1
        or #pontos > MAX_PONTOS
        or (plano.Olhar ~= nil and typeof(plano.Olhar) ~= "Vector3")
    then
        return false
    end
    for _, ponto in pontos do
        if typeof(ponto) ~= "Vector3" then
            return false
        end
    end
    return true
end

function MovimentoElementalLocal.Receber(modelo: any, plano: any)
    if
        typeof(modelo) ~= "Instance"
        or not modelo:IsA("Model")
        or not modelo:IsDescendantOf(Mundo)
        or not Configuracao.MovimentoCliente.Habilitado
        or not plano
        or type(plano) ~= "table"
        or type(plano.Identificador) ~= "number"
    then
        return
    end
    local ultimo = ultimoIdentificador[modelo]
    if ultimo and plano.Identificador <= ultimo then
        return
    end
    if plano.Tipo == "Parar" then
        ultimoIdentificador[modelo] = plano.Identificador
        encerrar(modelo)
        return
    end
    if not plano.Tipo or not planoValido(plano) then
        return
    end
    ultimoIdentificador[modelo] = plano.Identificador
    encerrar(modelo)
    planos[modelo] = plano :: Plano
    if not conexao then
        conexao = Ciclo.PreSimulation:Connect(aoAtualizar)
    end
end

function MovimentoElementalLocal.Iniciar(remoto: RemoteEvent)
    remoto.OnClientEvent:Connect(function(evento, modelo, plano)
        if evento == "MovimentoElemental" then
            MovimentoElementalLocal.Receber(modelo, plano)
        end
    end)
end

return MovimentoElementalLocal

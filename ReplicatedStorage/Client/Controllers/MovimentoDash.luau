--!strict

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Animador = require(script.Parent.Parent.Animators.DodgeAnimator)
local ImpulsoHorizontal = require(Armazenamento.Shared.Utils.ImpulsoHorizontal)
local Desaceleracao = require(Armazenamento.Shared.Combat.DesaceleracaoCombate)

local MovimentoDash = {}
local MiraAtaque = require(Armazenamento.Client.Controllers.ControladorMiraAtaque)
local EstadoTrava = require(Armazenamento.Client.Controllers.EstadoTravaCamera)
type Execucao = {
    Identificador: number,
    Personagem: Model,
    Raiz: BasePart,
    Humanoide: Humanoid,
    Desejada: Vector3,
    RotacaoAutomatica: boolean,
    Conexao: RBXScriptConnection?,
    Impulso: LinearVelocity?,
    Apoio: Attachment,
    Inicio: number,
    InicioFrenagem: number?,
    VelocidadeFrenagem: number,
    DirecaoFrenagem: Vector3,
    Fase: string,
    FasePropulsao: string,
    Alinhamento: AlignOrientation,
    Modalidade: string,
}
local execucao: Execucao? = nil

function MovimentoDash.Confirmar(identificador: number)
    if execucao then
        execucao.Identificador = identificador
    end
end

function MovimentoDash.Parar(preservarImpulso: boolean?)
    local atual = execucao
    if not atual then
        return
    end
    execucao = nil
    atual.Personagem:SetAttribute("OrientacaoDashAtiva", false)
    atual.Personagem:SetAttribute("RotacaoAutomaticaAnteriorDash", nil)
    if atual.Conexao then
        atual.Conexao:Disconnect()
    end
    if atual.Impulso then
        atual.Impulso:Destroy()
    end
    atual.Alinhamento:Destroy()
    atual.Apoio:Destroy()
    if
        atual.Humanoide.Parent
        and not atual.Personagem:GetAttribute("OrientacaoGolpeAtiva")
        and atual.Humanoide.Health > 0
        and not atual.Humanoide.PlatformStand
        and not Jogadores.LocalPlayer:GetAttribute("Ragdoll")
        and not EstadoTrava.Prioriza(atual.Personagem)
    then
        atual.Humanoide.AutoRotate = atual.RotacaoAutomatica
    end
    if not preservarImpulso and atual.Modalidade ~= "Frente" and atual.Raiz.Parent then
        Desaceleracao.Iniciar(atual.Personagem, 0.18)
    end
end

function MovimentoDash.FinalizarFrontal(personagem: Model)
    local atual = execucao
    if
        not atual
        or atual.Personagem ~= personagem
        or atual.Modalidade ~= "Frente"
        or atual.Fase ~= "Avanco"
    then
        return
    end
    atual.Fase = "Golpe"
    local agora = Mundo:GetServerTimeNow()
    -- A curva natural ja esta freando: contato tardio nao inicia uma segunda cauda.
    if
        atual.FasePropulsao ~= "Concluida"
        and agora - atual.Inicio < Configuracao.InicioDesaceleracaoFrontal
    then
        atual.InicioFrenagem = agora
        local horizontal = atual.Raiz.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
        atual.VelocidadeFrenagem = math.min(horizontal.Magnitude, Configuracao.VelocidadeFrontal)
        atual.DirecaoFrenagem = if horizontal.Magnitude > 0.001
            then horizontal.Unit
            else atual.Desejada
        atual.FasePropulsao = "Frenagem"
    end
end

function MovimentoDash.RecuperarFrontal(personagem: Model)
    local atual = execucao
    if atual and atual.Personagem == personagem and atual.Modalidade == "Frente" then
        atual.Fase = "Recuperacao"
    end
end

function MovimentoDash.ObterDirecaoDesejada(): (number?, Vector3?)
    local atual = execucao
    return if atual then atual.Identificador else nil, if atual then atual.Desejada else nil
end

function MovimentoDash.Iniciar(
    personagem: Model,
    modalidade: string,
    inicio: number,
    identificador: number,
    direcao: Vector3
)
    MovimentoDash.Parar(true)
    Desaceleracao.Parar(personagem)
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    if not humanoide or not raiz or not raiz:IsA("BasePart") then
        return
    end
    if Mundo:GetServerTimeNow() - inicio >= Regras.ObterDuracaoTotal(modalidade) then
        return
    end
    MiraAtaque.CederRotacao(personagem)
    local impulso, apoio =
        ImpulsoHorizontal.Criar(raiz, Vector3.zero, "ImpulsoDash", Configuracao.ForcaMaxima)
    impulso.Enabled = false
    local alinhamento = Instance.new("AlignOrientation")
    alinhamento.Name = "OrientacaoDash"
    alinhamento.Mode = Enum.OrientationAlignmentMode.OneAttachment
    alinhamento.Attachment0 = apoio
    alinhamento.CFrame = CFrame.lookAt(Vector3.zero, Regras.ObterFrente(direcao, modalidade))
    alinhamento.MaxTorque = Configuracao.ForcaMaxima
    alinhamento.MaxAngularVelocity = Configuracao.VelocidadeAngular
    alinhamento.Responsiveness = 80
    alinhamento.Enabled = not EstadoTrava.Prioriza(personagem)
    alinhamento.Parent = raiz
    -- A trava de camera pode ter desativado AutoRotate antes de receber o dash.
    local rotacaoCamera = personagem:GetAttribute("RotacaoAutomaticaAnteriorCamera")
    local rotacaoAutomatica = if typeof(rotacaoCamera) == "boolean"
        then rotacaoCamera
        else humanoide.AutoRotate
    local atual: Execucao = {
        Identificador = identificador,
        Personagem = personagem,
        Raiz = raiz,
        Humanoide = humanoide,
        Desejada = direcao,
        RotacaoAutomatica = rotacaoAutomatica,
        Conexao = nil,
        Impulso = impulso,
        Apoio = apoio,
        Alinhamento = alinhamento,
        Modalidade = modalidade,
        Inicio = inicio,
        InicioFrenagem = nil,
        VelocidadeFrenagem = 0,
        DirecaoFrenagem = direcao,
        Fase = "Avanco",
        FasePropulsao = "Avanco",
    }
    execucao = atual
    personagem:SetAttribute("OrientacaoDashAtiva", true)
    personagem:SetAttribute("RotacaoAutomaticaAnteriorDash", rotacaoAutomatica)
    humanoide.AutoRotate = false
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { personagem }
    parametros.RespectCanCollide = true
    local ferramenta = personagem:FindFirstChildOfClass("Tool")
    local frente = Regras.ObterFrente(direcao, modalidade)
    local bloqueado = false
    atual.Conexao = Ciclo.PreSimulation:Connect(function(intervalo: number)
        local jogador = Jogadores.LocalPlayer
        if
            jogador.Character ~= personagem
            or not personagem.Parent
            or not raiz.Parent
            or humanoide.Health <= 0
            or humanoide.Sit
            or humanoide.PlatformStand
            or raiz.Anchored
            or jogador:GetAttribute("Ragdoll")
            or jogador:GetAttribute("Atordoado")
            or jogador:GetAttribute("Bloqueando")
            or jogador:GetAttribute("CarryingVulnerableCargo")
            or (ferramenta and ferramenta.Parent ~= personagem)
        then
            MovimentoDash.Parar(true)
            Animador.Parar(personagem)
            return
        end
        local tempo = math.max(0, Mundo:GetServerTimeNow() - inicio)
        if
            modalidade == "Frente"
            and tempo
                >= Regras.ObterDuracaoTotal(modalidade) + Configuracao.RecuperacaoErroFrontal + 2 * Configuracao.ToleranciaReplicacao
        then
            MovimentoDash.Parar(true)
            Animador.Parar(personagem)
            return
        end
        if modalidade ~= "Frente" and tempo >= Regras.ObterDuracao(modalidade) then
            -- Laterais ja incluem a parada; o recuo preserva a cauda anterior.
            MovimentoDash.Parar(modalidade ~= "Tras")
            return
        end
        local camera = Mundo.CurrentCamera
        local desejada = Regras.ObterFrenteCamera(
            if camera then camera.CFrame.LookVector else raiz.CFrame.LookVector,
            frente
        )
        frente = Regras.SuavizarDirecao(frente, desejada, intervalo)
        atual.Desejada = Regras.ObterDirecao(frente, modalidade)
        alinhamento.Enabled = not EstadoTrava.Prioriza(personagem)
            and not personagem:GetAttribute("OrientacaoGolpeAtiva")
        alinhamento.CFrame = CFrame.lookAt(Vector3.zero, frente)
        local velocidade = Regras.ObterVelocidade(modalidade, tempo)
        local direcaoMovimento = atual.Desejada
        if modalidade == "Frente" then
            if atual.InicioFrenagem then
                velocidade = atual.VelocidadeFrenagem
                    * Regras.ObterFatorFrenagem(
                        Mundo:GetServerTimeNow() - atual.InicioFrenagem,
                        Configuracao.ParadaContatoFrontal
                    )
                atual.DirecaoFrenagem =
                    Regras.SuavizarDirecao(atual.DirecaoFrenagem, atual.Desejada, intervalo)
                direcaoMovimento = atual.DirecaoFrenagem
            elseif
                tempo >= Configuracao.InicioDesaceleracaoFrontal
                and atual.FasePropulsao ~= "Concluida"
            then
                atual.FasePropulsao = "Frenagem"
            end
            if bloqueado or velocidade <= 0 then
                atual.FasePropulsao = "Concluida"
                if atual.Impulso then
                    raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
                    atual.Impulso:Destroy()
                    atual.Impulso = nil
                end
            end
        end
        if velocidade > 0 and not bloqueado then
            local quadro, tamanho = Regras.ObterVolumeColisao(raiz.CFrame)
            local contato = Mundo:Blockcast(
                quadro,
                tamanho,
                direcaoMovimento * (velocidade * intervalo + Configuracao.MargemColisao),
                parametros
            )
            if contato and Regras.ContatoBloqueiaDash(contato.Normal, humanoide.MaxSlopeAngle) then
                bloqueado = true
                raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
            end
        end
        local propulsao = atual.Impulso
        if propulsao then
            propulsao.Enabled = velocidade > 0 and not bloqueado
            propulsao.PlaneVelocity = Vector2.new(direcaoMovimento.X, direcaoMovimento.Z)
                * velocidade
        end
    end)
end

return MovimentoDash

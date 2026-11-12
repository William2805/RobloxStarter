--!strict

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")

local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local EstadoTrava = require(Armazenamento.Client.Controllers.EstadoTravaCamera)
local Remoto = (
    if Armazenamento:FindFirstChild("Remotes")
        then Armazenamento.Remotes:FindFirstChild("RequestAbility")
        else nil
) :: RemoteEvent?
local Controlador = {}
type Registro = {
    Personagem: Model,
    Humanoide: Humanoid,
    Raiz: BasePart,
    Ferramenta: Tool?,
    Geracao: number?,
    Prazo: number,
    Frente: Vector3,
    RotacaoAnterior: boolean,
    Alinhamento: AlignOrientation?,
    Apoio: Attachment?,
    Conexao: RBXScriptConnection?,
}
local atual: Registro? = nil

local function liberarOrientacao(registro: Registro)
    if not registro.Alinhamento then
        return
    end
    registro.Alinhamento:Destroy()
    registro.Alinhamento = nil
    if registro.Apoio then
        registro.Apoio:Destroy()
        registro.Apoio = nil
    end
    registro.Personagem:SetAttribute("OrientacaoMiraAtiva", false)
    registro.Personagem:SetAttribute("RotacaoAutomaticaAnteriorMira", nil)
    local jogador = Jogadores.LocalPlayer
    if
        registro.Humanoide.Parent
        and registro.Humanoide.Health > 0
        and not registro.Humanoide.PlatformStand
        and not jogador:GetAttribute("Ragdoll")
        and not jogador:GetAttribute("HabilidadeEspadaAtiva")
        and not jogador:GetAttribute("CapturadoHabilidade")
        and not registro.Personagem:GetAttribute("OrientacaoDashAtiva")
        and not registro.Personagem:GetAttribute("OrientacaoGolpeAtiva")
        and not EstadoTrava.Prioriza(registro.Personagem)
    then
        registro.Humanoide.AutoRotate = registro.RotacaoAnterior
    end
end

function Controlador.CederRotacao(personagem: Model)
    if atual and atual.Personagem == personagem then
        liberarOrientacao(atual)
    end
end

function Controlador.Parar()
    local registro = atual
    if not registro then
        return
    end
    atual = nil
    if registro.Conexao then
        registro.Conexao:Disconnect()
    end
    liberarOrientacao(registro)
end

function Controlador.Iniciar(personagem: Model, geracao: number?, inicio: number, duracao: number)
    local prazo = inicio + duracao
    if atual and atual.Personagem == personagem and geracao ~= nil then
        if atual.Geracao == geracao then
            return
        end
        if atual.Geracao == nil then
            atual.Geracao = geracao
            atual.Prazo = prazo
            return
        end
        if geracao < atual.Geracao then
            return
        end
    end
    Controlador.Parar()
    local jogador = Jogadores.LocalPlayer
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    if
        jogador.Character ~= personagem
        or not humanoide
        or not raiz
        or not raiz:IsA("BasePart")
        or humanoide.Health <= 0
        or Mundo:GetServerTimeNow() >= prazo
    then
        return
    end
    local rotacaoCamera = personagem:GetAttribute("RotacaoAutomaticaAnteriorCamera")
    local registro: Registro = {
        Personagem = personagem,
        Humanoide = humanoide,
        Raiz = raiz,
        Ferramenta = personagem:FindFirstChildOfClass("Tool"),
        Geracao = geracao,
        Prazo = prazo,
        Frente = Regras.ObterFrenteCamera(raiz.CFrame.LookVector, -Vector3.zAxis),
        RotacaoAnterior = if typeof(rotacaoCamera) == "boolean"
            then rotacaoCamera
            else humanoide.AutoRotate,
        Alinhamento = nil,
        Apoio = nil,
        Conexao = nil,
    }
    atual = registro
    local acumulado = Configuracao.IntervaloDirecao
    registro.Conexao = Ciclo.PreSimulation:Connect(function(intervalo: number)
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
            or (registro.Ferramenta and registro.Ferramenta.Parent ~= personagem)
            or Mundo:GetServerTimeNow() >= registro.Prazo
        then
            Controlador.Parar()
            return
        end
        local camera = Mundo.CurrentCamera
        local desejada = Regras.ObterFrenteCamera(
            if camera then camera.CFrame.LookVector else nil,
            registro.Frente
        )
        registro.Frente = Regras.SuavizarDirecao(registro.Frente, desejada, intervalo)
        if
            personagem:GetAttribute("OrientacaoDashAtiva")
            or personagem:GetAttribute("OrientacaoGolpeAtiva")
        then
            liberarOrientacao(registro)
        else
            if not registro.Alinhamento then
                -- A camera pode ter retomado a rotacao depois do fim de um dash sobreposto.
                local anteriorCamera = personagem:GetAttribute("RotacaoAutomaticaAnteriorCamera")
                registro.RotacaoAnterior = if typeof(anteriorCamera) == "boolean"
                    then anteriorCamera
                    else humanoide.AutoRotate
                local apoio = Instance.new("Attachment")
                apoio.Name = "ApoioMiraAtaque"
                apoio.Parent = raiz
                local alinhamento = Instance.new("AlignOrientation")
                alinhamento.Name = "OrientacaoMiraAtaque"
                alinhamento.Mode = Enum.OrientationAlignmentMode.OneAttachment
                alinhamento.Attachment0 = apoio
                alinhamento.MaxTorque = Configuracao.ForcaMaxima
                alinhamento.MaxAngularVelocity = Configuracao.VelocidadeAngular
                alinhamento.Responsiveness = 80
                alinhamento.Enabled = not EstadoTrava.Prioriza(personagem)
                alinhamento.Parent = raiz
                registro.Alinhamento = alinhamento
                registro.Apoio = apoio
                personagem:SetAttribute("RotacaoAutomaticaAnteriorMira", registro.RotacaoAnterior)
                personagem:SetAttribute("OrientacaoMiraAtiva", true)
            end
            humanoide.AutoRotate = false
            local alinhamento = registro.Alinhamento :: AlignOrientation
            alinhamento.Enabled = not EstadoTrava.Prioriza(personagem)
            alinhamento.CFrame = CFrame.lookAt(Vector3.zero, registro.Frente)
        end
        acumulado += intervalo
        if registro.Geracao and acumulado >= Configuracao.IntervaloDirecao then
            -- O modulo pode ser carregado antes de o servidor preparar os remotos.
            if not Remoto then
                local remotos = Armazenamento:FindFirstChild("Remotes")
                local evento = if remotos then remotos:FindFirstChild("RequestAbility") else nil
                if evento and evento:IsA("RemoteEvent") then
                    Remoto = evento
                end
            end
            if Remoto then
                acumulado = 0
                Remoto:FireServer("AjustarMiraAtaque", desejada, registro.Geracao)
            end
        end
    end)
end

return Controlador

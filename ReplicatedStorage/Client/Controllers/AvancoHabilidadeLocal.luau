--!strict

-- Avanco local das habilidades da espada (Z/X): o cliente e dono da fisica e o servidor so valida.

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local ImpulsoHorizontal = require(Armazenamento.Shared.Utils.ImpulsoHorizontal)

local TEMPO_SEGURANCA = 0.6

local AvancoHabilidadeLocal = {}

type Execucao = {
    Personagem: Model,
    Raiz: BasePart,
    Humanoide: Humanoid,
    Impulso: LinearVelocity,
    Apoio: Attachment,
    Conexao: RBXScriptConnection?,
    RotacaoAutomatica: boolean,
    Avancando: boolean,
}
local execucao: Execucao? = nil

function AvancoHabilidadeLocal.Parar()
    local atual = execucao
    if not atual then
        return
    end
    execucao = nil
    if atual.Conexao then
        atual.Conexao:Disconnect()
    end
    atual.Impulso:Destroy()
    atual.Apoio:Destroy()
    if atual.Raiz.Parent then
        local velocidade = atual.Raiz.AssemblyLinearVelocity
        atual.Raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
    end
    if atual.Humanoide.Parent and atual.Humanoide.Health > 0 then
        atual.Humanoide.AutoRotate = atual.RotacaoAutomatica
    end
end

local function preparar(personagem: Model): (Humanoid?, BasePart?)
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem:FindFirstChild("HumanoidRootPart")
    if not humanoide or not raiz or not raiz:IsA("BasePart") or humanoide.Health <= 0 then
        return nil
    end
    return humanoide, raiz
end

local function criar(personagem: Model, humanoide: Humanoid, raiz: BasePart): Execucao
    AvancoHabilidadeLocal.Parar()
    local impulso, apoio =
        ImpulsoHorizontal.Criar(raiz, Vector3.zero, "ImpulsoHabilidade", Configuracao.ForcaMaxima)
    local atual: Execucao = {
        Personagem = personagem,
        Raiz = raiz,
        Humanoide = humanoide,
        Impulso = impulso,
        Apoio = apoio,
        Conexao = nil,
        RotacaoAutomatica = humanoide.AutoRotate,
        Avancando = false,
    }
    execucao = atual
    humanoide.AutoRotate = false
    return atual
end

local function invalido(atual: Execucao, jogador: Player): boolean
    local ferramenta = atual.Personagem:FindFirstChildOfClass("Tool")
    return jogador.Character ~= atual.Personagem
        or not atual.Personagem.Parent
        or not atual.Raiz.Parent
        or atual.Humanoide.Health <= 0
        or atual.Humanoide.Sit
        or atual.Humanoide.PlatformStand
        or atual.Raiz.Anchored
        or jogador:GetAttribute("Ragdoll")
        or jogador:GetAttribute("Atordoado")
        or ferramenta == nil
end

function AvancoHabilidadeLocal.Iniciar(personagem: Model, dados: { [string]: any })
    local jogador = Jogadores.LocalPlayer
    if jogador.Character ~= personagem then
        return
    end
    local parametrosAvanco = dados.Dados
    if type(parametrosAvanco) ~= "table" then
        return
    end
    local direcaoBruta = parametrosAvanco.Direcao
    local distancia = parametrosAvanco.Distancia
    local duracao = parametrosAvanco.Duracao
    if
        typeof(direcaoBruta) ~= "Vector3"
        or type(distancia) ~= "number"
        or type(duracao) ~= "number"
        or duracao <= 0
        or distancia <= 0
    then
        return
    end
    local plano = Vector3.new(direcaoBruta.X, 0, direcaoBruta.Z)
    if plano.Magnitude < 0.001 then
        return
    end
    local direcao = plano.Unit
    local pronto, raiz = preparar(personagem)
    if not pronto or not raiz then
        return
    end
    local perfil = parametrosAvanco.PerfilDash
    local usaPerfil = type(perfil) == "string"
    -- Sem salto de tempo por latencia: o avanco e delimitado por velocidade e deslocamento.
    -- O tempo so serve como timeout de seguranca local.
    local tempoMaximo = duracao + TEMPO_SEGURANCA

    local atual = criar(personagem, pronto, raiz)
    atual.Avancando = true
    local posicao = raiz.Position
    raiz.CFrame = CFrame.lookAt(posicao, posicao + direcao)
    local origem = posicao
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { personagem }
    parametros.RespectCanCollide = true
    local tempo = 0
    local velocidadeBase = distancia / duracao

    atual.Conexao = Ciclo.PreSimulation:Connect(function(intervalo: number)
        if execucao ~= atual or invalido(atual, jogador) then
            if execucao == atual then
                AvancoHabilidadeLocal.Parar()
            end
            return
        end
        tempo += intervalo
        local percorrido = (raiz.Position - origem) * Vector3.new(1, 0, 1)
        if tempo >= tempoMaximo or percorrido.Magnitude >= distancia then
            AvancoHabilidadeLocal.Parar()
            return
        end
        local velocidade = if usaPerfil and tempo < duracao
            then Regras.ObterVelocidade(perfil :: string, tempo)
            else velocidadeBase
        velocidade = math.min(velocidade, (distancia - percorrido.Magnitude) / math.max(intervalo, 1 / 120))
        if velocidade > 0 then
            local quadro, tamanho = Regras.ObterVolumeColisao(raiz.CFrame)
            local contato = Mundo:Blockcast(
                quadro,
                tamanho,
                direcao * (velocidade * intervalo + Configuracao.MargemColisao),
                parametros
            )
            if contato and Regras.ContatoBloqueiaDash(contato.Normal, atual.Humanoide.MaxSlopeAngle) then
                AvancoHabilidadeLocal.Parar()
                return
            end
        end
        atual.Impulso.PlaneVelocity = Vector2.new(direcao.X, direcao.Z) * math.max(velocidade, 0)
    end)
end

-- Fase "Recuperacao" (pode chegar cedo por ping): se ha avanco em curso, ele termina a
-- distancia (ou parede/timeout) e so entao para; sem avanco, nao ha nada a fazer.
function AvancoHabilidadeLocal.AoRecuperar()
    local atual = execucao
    if atual and not atual.Avancando then
        AvancoHabilidadeLocal.Parar()
    end
end

-- Fase "Sequencia" do Z: o personagem fica parado ate a proxima fase.
function AvancoHabilidadeLocal.Segurar(personagem: Model)
    local jogador = Jogadores.LocalPlayer
    if jogador.Character ~= personagem then
        return
    end
    local humanoide, raiz = preparar(personagem)
    if not humanoide or not raiz then
        return
    end
    local atual = criar(personagem, humanoide, raiz)
    atual.Conexao = Ciclo.PreSimulation:Connect(function()
        if execucao ~= atual or invalido(atual, jogador) then
            if execucao == atual then
                AvancoHabilidadeLocal.Parar()
            end
            return
        end
        atual.Impulso.PlaneVelocity = Vector2.zero
    end)
end

return AvancoHabilidadeLocal

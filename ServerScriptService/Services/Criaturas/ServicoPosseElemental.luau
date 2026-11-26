--!strict

-- Posse de rede do elemental durante planos de movimento (Types.PlanoMovimentoElemental).
-- O ocupante da sala simula o plano; o servidor só confere posição, arena e velocidade.
-- Sem ocupante, sem permissão ou com violações demais, o servidor executa o mesmo plano por
-- AssemblyLinearVelocity (nunca CFrame +=). Fora de planos, a posse é sempre do servidor.
local Players = game:GetService("Players")
local Ciclo = game:GetService("RunService")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local PlanoMovimento = require(Armazenamento.Shared.Combat.PlanoMovimentoElemental)
local Tipos = require(Armazenamento.Shared.Types)

type Plano = Tipos.PlanoMovimentoElemental

type Registro = {
    Controle: any,
    Plano: Plano,
    Dono: Player?,
    ProximaValidacao: number,
}

-- Folga após Duracao antes de devolver a posse (somada à latência do dono).
local FOLGA_FIM = 0.15
local ATRASO_MAXIMO = 0.4

local Posse = {}

local registros: { [Model]: Registro } = {}
-- Violações e travamento valem pelo encontro inteiro (a chave some com o modelo).
local violacoes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local travados: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local conexao: RBXScriptConnection? = nil

local function obterRaiz(controle: any): BasePart
    return controle.Movimento.Raiz
end

local function ocupanteValido(controle: any): Player?
    local ocupante = controle.EstadoEncontro and controle.EstadoEncontro.Ocupante
    if typeof(ocupante) ~= "Instance" or not ocupante:IsA("Player") or ocupante.Parent ~= Players then
        return nil
    end
    local personagem = ocupante.Character
    local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
    if not humanoide or humanoide.Health <= 0 then
        return nil
    end
    return ocupante
end

local function definirDono(raiz: BasePart, dono: Player?): boolean
    if not raiz:IsDescendantOf(Mundo) or not raiz:CanSetNetworkOwnership() then
        return false
    end
    return (pcall(function()
        raiz:SetNetworkOwner(dono)
    end))
end

local function atrasoDoDono(dono: Player?): number
    if not dono then
        return 0
    end
    return math.clamp(dono:GetNetworkPing() * 2 + 0.05, 0.05, ATRASO_MAXIMO)
end

-- Alinha só em X/Z, preservando altura e orientação.
local function alinhar(raiz: BasePart, destino: Vector3)
    raiz.CFrame = raiz.CFrame.Rotation + Vector3.new(destino.X, raiz.Position.Y, destino.Z)
    local velocidade = raiz.AssemblyLinearVelocity
    raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
end

local function desconectarSeVazio()
    if conexao and next(registros) == nil then
        conexao:Disconnect()
        conexao = nil
    end
end

function Posse.Ativo(modelo: Model): boolean
    return registros[modelo] ~= nil
end

function Posse.ObterPlano(modelo: Model): Plano?
    local registro = registros[modelo]
    return if registro then registro.Plano else nil
end

function Posse.Modo(modelo: Model): string?
    local registro = registros[modelo]
    if not registro then
        return nil
    end
    return if registro.Dono then "Cliente" else "Servidor"
end

function Posse.Travado(modelo: Model): boolean
    return travados[modelo] == true
end

-- Devolve a posse ao servidor. `alinharFinal` corrige a raiz só se o desvio passar da tolerância.
function Posse.Encerrar(modelo: Model, alinharFinal: boolean)
    local registro = registros[modelo]
    if not registro then
        return
    end
    registros[modelo] = nil
    local movimento = registro.Controle.Movimento
    movimento.PlanoAtivo = false
    movimento.PosseCliente = false
    local raiz = obterRaiz(registro.Controle)
    if registro.Dono then
        registro.Dono = nil
        definirDono(raiz, nil)
    end
    if raiz.Parent then
        if alinharFinal then
            local plano = registro.Plano
            local final = PlanoMovimento.PosicaoEsperada(plano, plano.Instante + plano.Duracao + 1)
            local desvio = Vector3.new(
                raiz.Position.X - final.X,
                0,
                raiz.Position.Z - final.Z
            ).Magnitude
            if desvio > Configuracao.MovimentoCliente.ToleranciaPosicao then
                alinhar(raiz, final)
            end
        end
        local velocidade = raiz.AssemblyLinearVelocity
        raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
    end
    desconectarSeVazio()
end

local function registrarViolacao(modelo: Model)
    local total = (violacoes[modelo] or 0) + 1
    violacoes[modelo] = total
    if total >= Configuracao.MovimentoCliente.MaxViolacoes then
        travados[modelo] = true
    end
end

local function passo(modelo: Model, registro: Registro, intervalo: number, agora: number)
    local controle = registro.Controle
    local plano = registro.Plano
    local movimento = controle.Movimento
    local raiz = obterRaiz(controle)
    if not controle:EstaVivo() or not raiz:IsDescendantOf(Mundo) then
        Posse.Encerrar(modelo, false)
        return
    end
    local parametros = Configuracao.MovimentoCliente

    if registro.Dono then
        if not ocupanteValido(controle) then
            -- O ocupante saiu: o servidor reassume sem contar violação.
            registro.Dono = nil
            movimento.PosseCliente = false
            definirDono(raiz, nil)
        end
    end

    if PlanoMovimento.Terminou(plano, agora, FOLGA_FIM + atrasoDoDono(registro.Dono)) then
        Posse.Encerrar(modelo, true)
        return
    end

    if registro.Dono then
        if agora < registro.ProximaValidacao then
            return
        end
        registro.ProximaValidacao = agora + parametros.IntervaloValidacao
        local posicao = raiz.Position
        local violou = PlanoMovimento.Violou(
            plano,
            agora,
            posicao,
            raiz.AssemblyLinearVelocity,
            atrasoDoDono(registro.Dono)
        )
        if violou or not movimento:Dentro(posicao) then
            -- Retoma a posse, volta à posição esperada e termina o plano pelo servidor.
            registro.Dono = nil
            movimento.PosseCliente = false
            definirDono(raiz, nil)
            alinhar(raiz, PlanoMovimento.PosicaoEsperada(plano, agora))
            registrarViolacao(modelo)
        end
        return
    end

    -- Execução no servidor: segue o plano por velocidade horizontal, sem tocar no CFrame.
    movimento.Humanoide:Move(Vector3.zero)
    local esperado = PlanoMovimento.PosicaoEsperada(plano, agora + intervalo)
    local atual = raiz.Position
    local desejada = Vector3.new(esperado.X - atual.X, 0, esperado.Z - atual.Z)
        / math.max(intervalo, 1 / 120)
    local limite = PlanoMovimento.VelocidadeEsperada(plano, agora) * parametros.ToleranciaVelocidade
        + 2
    if desejada.Magnitude > limite then
        desejada = desejada.Unit * limite
    end
    local velocidade = raiz.AssemblyLinearVelocity
    raiz.AssemblyLinearVelocity = Vector3.new(desejada.X, velocidade.Y, desejada.Z)
end

local function atualizar(intervalo: number)
    local agora = Mundo:GetServerTimeNow()
    for modelo, registro in registros do
        passo(modelo, registro, intervalo, agora)
    end
end

-- Registra o plano em execução. Decide quem o simula: o ocupante (posse de rede) ou o servidor.
function Posse.Iniciar(controle: any, plano: Plano)
    local modelo: Model = controle.Modelo
    Posse.Encerrar(modelo, false)
    if plano.Duracao <= 0 or #plano.Pontos < 2 then
        return
    end
    local raiz = obterRaiz(controle)
    local dono: Player? = nil
    if
        Configuracao.MovimentoCliente.Habilitado
        and not travados[modelo]
        and modelo:GetAttribute("Ragdoll") ~= true
    then
        local candidato = ocupanteValido(controle)
        if candidato and definirDono(raiz, candidato) then
            dono = candidato
        end
    end
    local movimento = controle.Movimento
    movimento.PlanoAtivo = true
    movimento.PosseCliente = dono ~= nil
    registros[modelo] = {
        Controle = controle,
        Plano = plano,
        Dono = dono,
        ProximaValidacao = Mundo:GetServerTimeNow() + Configuracao.MovimentoCliente.IntervaloValidacao,
    }
    if not conexao then
        conexao = Ciclo.Heartbeat:Connect(atualizar)
    end
end

return Posse

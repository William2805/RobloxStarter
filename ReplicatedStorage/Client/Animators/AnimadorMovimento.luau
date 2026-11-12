--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Configuracao = require(ReplicatedStorage.Shared.Config.AnimacoesJogador)
local ConfiguracaoJogador = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RegrasCorrida = require(ReplicatedStorage.Shared.Combat.RegrasCorrida)
local EstadoEntrada = require(script.Parent.Parent.Controllers.EstadoEntradaCombate)
local Ataques = require(script.Parent.AnimadorAtaques)
local jogador = game:GetService("Players").LocalPlayer

local Cache = require(ReplicatedStorage.Shared.Utils.CacheAnimacoes)
local Preparador = require(script.Parent.Parent.Controllers.PreparadorAnimacoes)

local AnimadorMovimento = {}
local conexoes: { RBXScriptConnection } = {}
local trilhas: { [string]: AnimationTrack } = {}
local trilhaAtual: AnimationTrack? = nil
local trilhaGuarda: AnimationTrack? = nil
local geracao = 0
local nomesPadrao: { [string]: boolean } = {
    idle = true,
    walk = true,
    run = true,
    toolnone = true,
    idleanim = true,
    walkanim = true,
    runanim = true,
    toolnoneanim = true,
}

-- Retira somente o peso das trilhas de locomoção padrão; preserva salto,
-- queda, escalada e os outros estados mantidos pelo Animate do Roblox.
local function suprimirLocomocaoPadrao(trilha: AnimationTrack)
    for _, propria in trilhas do
        if propria == trilha then
            return
        end
    end
    local animacao = trilha.Animation
    local nome = string.lower(if animacao then animacao.Name else trilha.Name)
    local nomePai = if animacao and animacao.Parent then string.lower(animacao.Parent.Name) else ""
    if nomesPadrao[nome] or nomesPadrao[nomePai] then
        trilha:AdjustWeight(0, 0)
    end
end

function AnimadorMovimento.Parar()
    geracao += 1
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    for _, trilha in trilhas do
        trilha:Stop(0)
    end
    table.clear(trilhas)
    trilhaAtual = nil
    trilhaGuarda = nil
end

-- A locomoção comum preserva o torso dos ataques; o transporte de baú
-- assume o corpo inteiro para sustentar o peso e manter as mãos apoiadas.
function AnimadorMovimento.Iniciar(personagem: Model)
    AnimadorMovimento.Parar()
    local geracaoAtual = geracao
    local humanoide = personagem:WaitForChild("Humanoid", 10)
    if
        not humanoide
        or not humanoide:IsA("Humanoid")
        or humanoide.RigType ~= Configuracao.TipoRig
    then
        return
    end
    local animador = humanoide:WaitForChild("Animator", 10)
    if not animador or not animador:IsA("Animator") or geracaoAtual ~= geracao then
        return
    end
    while not Preparador.EstaPronto(personagem) do
        if geracaoAtual ~= geracao or not personagem.Parent or humanoide.Health <= 0 then
            return
        end
        task.wait(0.05)
    end
    for nome, definicao in Configuracao.Movimento do
        local sucesso, trilha = pcall(function()
            return Cache.Obter(animador, definicao.Id, "RUM_" .. nome)
        end)
        if not sucesso then
            warn("[RUM] Não foi possível carregar " .. nome)
            AnimadorMovimento.Parar()
            return
        end
        trilha.Priority = if nome == "repouso_bau"
                or nome == "caminhada_bau"
                or nome == "corrida_bau"
            then Enum.AnimationPriority.Action
            else if nome == "walk"
                    or nome == "walk_espada"
                    or nome == "corrida_livre"
                    or nome == "corrida_espada"
                then Enum.AnimationPriority.Movement
                else Enum.AnimationPriority.Idle
        trilha.Looped = true
        trilhas[nome] = trilha
    end
    table.insert(conexoes, animador.AnimationPlayed:Connect(suprimirLocomocaoPadrao))
    for _, trilha in animador:GetPlayingAnimationTracks() do
        suprimirLocomocaoPadrao(trilha)
    end
    local velocidade = 0
    table.insert(
        conexoes,
        humanoide.Running:Connect(function(novaVelocidade: number)
            velocidade = novaVelocidade
        end)
    )
    local acumulado = 0
    table.insert(
        conexoes,
        RunService.Heartbeat:Connect(function(intervalo: number)
            acumulado += intervalo
            if acumulado < 0.05 then
                return
            end
            acumulado = 0
            if not personagem.Parent or humanoide.Health <= 0 then
                AnimadorMovimento.Parar()
                return
            end
            local estado = humanoide:GetState()
            local noChao = estado == Enum.HumanoidStateType.Running
                or estado == Enum.HumanoidStateType.RunningNoPhysics
                or estado == Enum.HumanoidStateType.Landed
            local proxima: AnimationTrack? = nil
            local equipada = false
            local carregandoBau = false
            for _, objeto in personagem:GetChildren() do
                if
                    objeto:IsA("Tool")
                    and objeto:GetAttribute("ItemType") == "Cargo"
                    and objeto:GetAttribute("CargoKind") == "Chest"
                then
                    carregandoBau = true
                end
                if objeto:IsA("Tool") and objeto:GetAttribute("ItemType") == "Weapon" then
                    equipada = true
                end
            end
            local andando = false
            local correndo = jogador:GetAttribute("Correndo") == true
                and not EstadoEntrada.AtaqueEstaMantido()
                and not Ataques.EstaOcupado()
                and jogador:GetAttribute("CombatAction") == "Idle"
            local referencia = Configuracao.VelocidadeReferencia
                * (if correndo then ConfiguracaoJogador.MultiplicadorCorrida else 1)
            if noChao and not humanoide.PlatformStand and not humanoide.Sit then
                if velocidade > 0.1 and humanoide.MoveDirection.Magnitude > 0.01 then
                    andando = true
                    proxima =
                        trilhas[RegrasCorrida.ObterAnimacao(equipada, carregandoBau, correndo)]
                    proxima:AdjustSpeed(math.clamp(velocidade / referencia, 0.1, 2.5))
                else
                    proxima = if carregandoBau
                        then trilhas.repouso_bau
                        else if equipada then trilhas.idle_espada else trilhas.idle
                end
            end
            -- Mantém o apoio durante salto e queda, sem impor a passada no ar.
            if
                carregandoBau
                and not proxima
                and not humanoide.PlatformStand
                and not humanoide.Sit
            then
                proxima = trilhas.repouso_bau
            end
            -- Na corrida os braços e o torso acompanham a passada do próprio clipe.
            local impedido = jogador:GetAttribute("Ragdoll")
                or jogador:GetAttribute("InventarioAberto")
                or jogador:GetAttribute("HabilidadeEspadaAtiva")
                or jogador:GetAttribute("CapturadoHabilidade")
                or jogador:GetAttribute("Atordoado")
                or jogador:GetAttribute("RecuperandoCombo")
            if impedido then
                proxima = nil
            end
            local guarda = if not impedido
                    and not jogador:GetAttribute("Bloqueando")
                    and equipada
                    and andando
                    and not correndo
                    and not carregandoBau
                then trilhas.guarda_espada
                else nil
            if guarda ~= trilhaGuarda then
                if trilhaGuarda then
                    trilhaGuarda:Stop(0.12)
                end
                trilhaGuarda = guarda
                if guarda then
                    guarda:Play(0.12, 1, 1)
                end
            end
            if proxima ~= trilhaAtual then
                if trilhaAtual then
                    trilhaAtual:Stop(0.12)
                end
                trilhaAtual = proxima
                if proxima then
                    local velocidadeReproducao = if andando
                        then math.clamp(velocidade / referencia, 0.1, 2.5)
                        else 1
                    proxima:Play(0.12, 1, velocidadeReproducao)
                end
            end
        end)
    )
end

return AnimadorMovimento

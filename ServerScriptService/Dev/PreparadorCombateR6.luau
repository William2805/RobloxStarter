--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Configuracao = require(ReplicatedStorage.Shared.Config.AnimacoesJogador)
local AparenciaPersonagem = require(script.Parent.Parent.Services.AparenciaPersonagem)

local PreparadorCombateR6 = {}

function PreparadorCombateR6.Preparar()
    assert(RunService:IsStudio() and not RunService:IsRunning(), "Preparar somente em Edit mode")
    local existente = StarterPlayer:FindFirstChild("StarterCharacter")
    if existente then
        local humanoide = existente:FindFirstChildOfClass("Humanoid")
        assert(
            humanoide and humanoide.RigType == Enum.HumanoidRigType.R6,
            "Preserve o StarterCharacter existente antes de trocar seu rig"
        )
        assert(existente:IsA("Model"))
        AparenciaPersonagem.CorrigirCoresBase(existente)
    else
        local descricao = AparenciaPersonagem.CriarDescricaoPadrao()
        local modelo =
            Players:CreateHumanoidModelFromDescriptionAsync(descricao, Enum.HumanoidRigType.R6)
        descricao:Destroy()
        modelo.Name = "StarterCharacter"
        modelo.PrimaryPart = modelo:FindFirstChild("HumanoidRootPart") :: BasePart
        modelo:SetAttribute("RigCombate", "R6")
        local humanoide = modelo:FindFirstChildOfClass("Humanoid")
        assert(humanoide)
        if not humanoide:FindFirstChildOfClass("Animator") then
            Instance.new("Animator", humanoide)
        end
        modelo.Parent = StarterPlayer
    end
    local pasta = ReplicatedStorage.Shared:WaitForChild("Animations"):WaitForChild("Player")
    local destino = pasta:FindFirstChild("CombateR6")
    if not destino then
        destino = Instance.new("Folder")
        destino.Name = "CombateR6"
        destino.Parent = pasta
    end

    local function registrar(nome: string, id: string)
        local animacao = destino:FindFirstChild(nome)
        if not animacao then
            animacao = Instance.new("Animation")
            animacao.Name = nome
            animacao.Parent = destino
        end
        assert(animacao:IsA("Animation"))
        animacao.AnimationId = id
    end
    for _, ataque in Configuracao.Ataques do
        registrar(ataque.Nome, ataque.Id)
    end
    for nome, movimento in Configuracao.Movimento do
        registrar(nome, movimento.Id)
    end
end

return PreparadorCombateR6

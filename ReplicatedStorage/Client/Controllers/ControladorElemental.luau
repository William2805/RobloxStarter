--!strict

local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Conteudo = game:GetService("ContentProvider")
local Detritos = game:GetService("Debris")

local ApresentacaoAtaques = require(script.Parent.ApresentacaoAtaquesElemental)
local RastroArrasto = require(script.Parent.RastroArrastoElemental)
local ApresentacaoEspeciais = require(script.Parent.ApresentacaoEspeciaisElemental)

local MovimentoElementalLocal = require(script.Parent.MovimentoElementalLocal)

local Controlador = {}
local iniciado = false

local function realcarParry(modelo: Model)
    local realce = Instance.new("Highlight")
    realce.Name = "SinalParryElemental"
    realce.Adornee = modelo
    realce.FillColor = Color3.new(1, 1, 1)
    realce.OutlineTransparency = 1
    realce.FillTransparency = 0.3
    realce.DepthMode = Enum.HighlightDepthMode.Occluded
    realce.Parent = modelo
    Detritos:AddItem(realce, 0.12)
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true

    local jogador = Jogadores.LocalPlayer
    local apresentacao = ApresentacaoAtaques.Novo()
    local rastro = RastroArrasto.Novo()
    local especiais = ApresentacaoEspeciais.Novo()
    local pasta = Armazenamento.Shared.Animations.Monsters:WaitForChild("CaveGuardian")
    task.spawn(function()
        pcall(function()
            Conteudo:PreloadAsync(pasta:GetChildren())
            local efeitos = Armazenamento:FindFirstChild("EfeitosCombateKit")
            local ataque = if efeitos then efeitos:FindFirstChild("AtaqueElemental") else nil
            if ataque then
                Conteudo:PreloadAsync(ataque:GetDescendants())
            end
        end)
    end)
    local interface = Instance.new("ScreenGui")
    interface.Name = "BonusParryElemental"
    interface.ResetOnSpawn = false
    interface.Parent = jogador:WaitForChild("PlayerGui")

    local texto = Instance.new("TextLabel")
    texto.Name = "IndicacaoBonus"
    texto.AnchorPoint = Vector2.new(0.5, 1)
    texto.Position = UDim2.fromScale(0.5, 0.83)
    texto.Size = UDim2.fromOffset(300, 32)
    texto.BackgroundTransparency = 1
    texto.TextColor3 = Color3.fromRGB(255, 220, 145)
    texto.TextStrokeTransparency = 0.35
    texto.TextSize = 19
    texto.Font = Enum.Font.GothamBold
    texto.Parent = interface

    local function atualizarBonus()
        local bonus = jogador:GetAttribute("BonusParry") or 0
        texto.Visible = bonus > 0
        texto.Text = string.format("Contra-ataque +%d%%", math.round(bonus * 100))
    end

    atualizarBonus()
    jogador:GetAttributeChangedSignal("BonusParry"):Connect(atualizarBonus)

    local remoto = Armazenamento.Remotes:WaitForChild("RequestAbility") :: RemoteEvent
    MovimentoElementalLocal.Iniciar(remoto)
    remoto.OnClientEvent:Connect(
        function(evento, tipo, modelo, mao, instante, duracao, golpe, identificador, posicao)
            if
                evento ~= "EfeitoElemental"
                or typeof(modelo) ~= "Instance"
                or not modelo:IsA("Model")
                or not modelo:IsDescendantOf(Mundo)
            then
                return
            end
            if
                tipo == "PosImagem"
                or tipo == "AvisoSalto"
                or tipo == "ImpactoSalto"
                or tipo == "CancelarEspecial"
            then
                especiais:Apresentar(tipo, modelo, instante, duracao, identificador, posicao)
            elseif tipo == "Arrasto" then
                if typeof(instante) == "number" and typeof(duracao) == "number" then
                    rastro:Iniciar(modelo, instante, duracao)
                end
            elseif tipo == "Parry" then
                if typeof(instante) == "number" and Mundo:GetServerTimeNow() - instante <= 0.4 then
                    realcarParry(modelo)
                end
            else
                apresentacao:Apresentar(tipo, modelo, mao, instante, duracao, golpe, identificador)
            end
        end
    )
end

return Controlador

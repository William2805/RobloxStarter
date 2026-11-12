--!strict

local Jogadores = game:GetService("Players")
local Entrada = game:GetService("UserInputService")
local Acoes = game:GetService("ContextActionService")
local Armazenamento = game:GetService("ReplicatedStorage")

local AnimadorAtaques = require(script.Parent.Parent.Animators.AnimadorAtaques)
local EstadoEntrada = require(script.Parent.EstadoEntradaCombate)
local remoto = Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
local Controlador = {}
local iniciado = false
local defesa = false
local espaco = false
local efeitos: { [Model]: Highlight } = setmetatable({}, { __mode = "k" }) :: any
local geracoes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function liberar()
    defesa = false
    espaco = false
    remoto:FireServer("DefinirBloqueio", false)
    remoto:FireServer("DefinirEspaco", false)
end

local function piscar(alvo: Model)
    if not alvo.Parent then
        return
    end
    local efeito = efeitos[alvo]
    if not efeito then
        efeito = Instance.new("Highlight")
        efeito.Name = "IndicacaoAcerto"
        efeito.Adornee = alvo
        efeito.FillColor = Color3.new(1, 1, 1)
        efeito.OutlineTransparency = 1
        efeito.DepthMode = Enum.HighlightDepthMode.Occluded
        efeito.Parent = alvo
        efeitos[alvo] = efeito
    end
    geracoes[alvo] = (geracoes[alvo] or 0) + 1
    local geracao = geracoes[alvo]
    efeito.FillTransparency = 0
    task.spawn(function()
        local duracaoBranco = 0.1
        local duracaoDesaparecimento = 0.15
        local inicio = os.clock()
        repeat
            if geracoes[alvo] ~= geracao or not efeito or not efeito.Parent then
                return
            end
            -- Mantém o personagem branco antes de suavizar o fim do clarão.
            efeito.FillTransparency =
                math.clamp((os.clock() - inicio - duracaoBranco) / duracaoDesaparecimento, 0, 1)
            task.wait()
        until os.clock() - inicio >= duracaoBranco + duracaoDesaparecimento
        if geracoes[alvo] == geracao then
            efeito:Destroy()
            efeitos[alvo] = nil
        end
    end)
end

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    Acoes:BindActionAtPriority("RUM_Bloquear", function(_nome, estado)
        if Entrada:GetFocusedTextBox() then
            return Enum.ContextActionResult.Pass
        end
        if estado == Enum.UserInputState.Begin and not defesa then
            defesa = true
            remoto:FireServer("DefinirBloqueio", true)
        elseif estado == Enum.UserInputState.End or estado == Enum.UserInputState.Cancel then
            defesa = false
            remoto:FireServer("DefinirBloqueio", false)
        end
        return Enum.ContextActionResult.Sink
    end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.F)
    Acoes:BindActionAtPriority("RUM_PrepararFinalizador", function(_nome, estado)
        if Entrada:GetFocusedTextBox() then
            return Enum.ContextActionResult.Pass
        end
        if estado == Enum.UserInputState.Begin then
            espaco = true
        elseif estado == Enum.UserInputState.End or estado == Enum.UserInputState.Cancel then
            espaco = false
        end
        remoto:FireServer("DefinirEspaco", espaco)
        local jogador = Jogadores.LocalPlayer
        if
            EstadoEntrada.AtaqueEstaMantido()
            or defesa
            or jogador:GetAttribute("Atordoado")
            or jogador:GetAttribute("Ragdoll")
            or jogador:GetAttribute("Bloqueando")
            or jogador:GetAttribute("RecuperandoCombo")
        then
            return Enum.ContextActionResult.Sink
        end
        return Enum.ContextActionResult.Pass
    end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.Space)
    Entrada.WindowFocusReleased:Connect(liberar)
    Entrada.TextBoxFocused:Connect(liberar)
    Jogadores.LocalPlayer.CharacterRemoving:Connect(liberar)
    remoto.OnClientEvent:Connect(
        function(acao, dado, variante, inicio, direcao, solicitacao, personagem, geracao)
            if acao == "EfeitoAcerto" and typeof(dado) == "Instance" and dado:IsA("Model") then
                piscar(dado)
            elseif acao == "AtaqueRejeitado" then
                AnimadorAtaques.Rejeitar(dado)
            elseif acao == "AtaqueConfirmado" then
                AnimadorAtaques.Confirmar(
                    dado,
                    variante,
                    inicio,
                    direcao,
                    solicitacao,
                    personagem,
                    geracao
                )
            elseif acao == "RecuperacaoCombo" then
                AnimadorAtaques.Recuperar(dado, variante, inicio, direcao)
            elseif acao == "AtaqueInterrompido" then
                AnimadorAtaques.Interromper(dado, variante)
            end
        end
    )
end

return Controlador

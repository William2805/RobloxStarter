--!strict

local Jogadores = game:GetService("Players")
local Ciclo = game:GetService("RunService")
local Desaceleracao =
    require(game:GetService("ReplicatedStorage").Shared.Combat.DesaceleracaoCombate)

local Controlador = {}
local conexao: RBXScriptConnection? = nil
local anterior: Model? = nil
local recuperando = false

function Controlador.Iniciar()
    if conexao then
        return
    end
    conexao = Ciclo.PreSimulation:Connect(function()
        local jogador = Jogadores.LocalPlayer
        local personagem = jogador.Character
        if anterior ~= personagem then
            if anterior then
                Desaceleracao.Parar(anterior)
            end
            anterior = personagem
            recuperando = false
        end
        if not personagem then
            return
        end
        local ativo = jogador:GetAttribute("RecuperandoCombo") == true
            or jogador:GetAttribute("DashEmAtaque") == true
            or jogador:GetAttribute("RecuperandoAtaque") == true
            or jogador:GetAttribute("Atordoado") == true
        local raiz = personagem:FindFirstChild("HumanoidRootPart")
        if raiz and raiz:FindFirstChild("ImpulsoDash") then
            return
        end
        if ativo and not recuperando then
            Desaceleracao.Iniciar(personagem)
        end
        if (recuperando and not ativo) or jogador:GetAttribute("Ragdoll") then
            Desaceleracao.Parar(personagem)
        end
        recuperando = ativo
    end)
end

function Controlador.Parar()
    if conexao then
        conexao:Disconnect()
        conexao = nil
    end
    if anterior then
        Desaceleracao.Parar(anterior)
    end
    anterior = nil
    recuperando = false
end

return Controlador

--!strict

-- Envia intenções; dano, carga efetiva e recargas são confirmados pelo servidor.

local Jogadores = game:GetService("Players")
local Entrada = game:GetService("UserInputService")
local Ciclo = game:GetService("RunService")
local Armazenamento = game:GetService("ReplicatedStorage")

local Catalogo = require(Armazenamento.Shared.Config.ConfiguracaoHabilidadesEspadas)
local Preparador = require(script.Parent.PreparadorAnimacoes)
local Ataques = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local Indicadores = require(script.Parent.Parent.UI.IndicadoresHabilidadesEspadas)
local Efeitos = require(script.Parent.EfeitosHabilidadesEspadas)
local MiraAtaque = require(script.Parent.ControladorMiraAtaque)
local Avanco = require(script.Parent.AvancoHabilidadeLocal)

local Controlador = {}
local iniciado = false

function Controlador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local jogador = Jogadores.LocalPlayer
    local remoto =
        Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
    local solicitacao = 0
    local carregando = false
    local entradaCarga: InputObject? = nil
    local porTecla = {
        [Enum.KeyCode.Z] = "OndaCortes",
        [Enum.KeyCode.X] = "CorteRapido",
        [Enum.KeyCode.C] = "CorteVendaval",
    }
    local tela = Instance.new("ScreenGui")
    tela.Name = "HabilidadesEspada"
    tela.ResetOnSpawn = false
    tela.DisplayOrder = 91
    tela.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    tela.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
    tela.Parent = jogador:WaitForChild("PlayerGui")
    local visao = Indicadores.Criar(tela)
    local faixa = visao.Faixa
    local escala = visao.Escala
    local indicadores = visao.Indicadores

    local function espadaInicial(): boolean
        local personagem = jogador.Character
        local ferramenta = personagem and personagem:FindFirstChildOfClass("Tool")
        local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
        return ferramenta ~= nil
            and ferramenta:GetAttribute("WeaponId") == "StarterSword"
            and humanoide ~= nil
            and humanoide.Health > 0
    end

    local ultimaDirecao: Vector3? = nil

    local function enviar(nome: string, acao: string)
        solicitacao += 1
        local camera = workspace.CurrentCamera
        local direcao = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
        ultimaDirecao = direcao
        remoto:FireServer("HabilidadeEspada", nome, acao, direcao, solicitacao)
    end

    -- A rotacao local suave durante a Carga reutiliza o ControladorMiraAtaque (AlignOrientation).
    local miraLocal = false
    local function pararMira()
        if miraLocal then
            miraLocal = false
            MiraAtaque.Parar()
        end
    end

    local function cancelarCarga()
        if carregando then
            carregando = false
            entradaCarga = nil
            pararMira()
            enviar("CorteRapido", "Cancelar")
        end
    end

    local function ativar(nome: string, entrada: InputObject?)
        local personagem = jogador.Character
        if
            not espadaInicial()
            or not Preparador.EstaPronto(personagem)
            or Entrada:GetFocusedTextBox()
            or jogador:GetAttribute("InventarioAberto")
            or jogador:GetAttribute("HabilidadeEspadaAtiva")
            or jogador:GetAttribute("CapturadoHabilidade")
            or jogador:GetAttribute("Atordoado")
            or jogador:GetAttribute("Ragdoll")
            or (tonumber(jogador:GetAttribute("Recarga" .. nome)) or 0)
                > workspace:GetServerTimeNow()
        then
            return
        end
        if nome == "CorteRapido" then
            if carregando then
                return
            end
            carregando = true
            entradaCarga = entrada
            if personagem then
                miraLocal = true
                MiraAtaque.Iniciar(
                    personagem,
                    nil,
                    workspace:GetServerTimeNow(),
                    Catalogo.StarterSword.CorteRapido.TempoCarga + 0.5
                )
            end
        end
        enviar(nome, "Ativar")
    end

    local function soltarCarga()
        if carregando then
            carregando = false
            entradaCarga = nil
            pararMira()
            enviar("CorteRapido", "Soltar")
        end
    end

    for nome, indicador in indicadores do
        local botao = indicador.Botao
        if nome == "CorteRapido" then
            botao.InputBegan:Connect(function(entrada)
                if
                    entrada.UserInputType == Enum.UserInputType.MouseButton1
                    or entrada.UserInputType == Enum.UserInputType.Touch
                then
                    ativar(nome, entrada)
                end
            end)
        else
            botao.Activated:Connect(function()
                ativar(nome)
            end)
        end
    end

    Entrada.InputBegan:Connect(function(entrada, processada)
        local nome = porTecla[entrada.KeyCode]
        if nome and not processada then
            ativar(nome, entrada)
        end
    end)
    Entrada.InputEnded:Connect(function(entrada)
        if entrada == entradaCarga or (carregando and entrada.KeyCode == Enum.KeyCode.X) then
            soltarCarga()
        end
    end)
    Entrada.WindowFocusReleased:Connect(cancelarCarga)
    Entrada.TextBoxFocused:Connect(cancelarCarga)
    jogador.CharacterRemoving:Connect(function()
        cancelarCarga()
        Avanco.Parar()
    end)
    remoto.OnClientEvent:Connect(function(evento, dados)
        if evento ~= "HabilidadeEspada" or type(dados) ~= "table" then
            return
        end
        Efeitos.Receber(dados)
        local personagemLocal = jogador.Character
        if personagemLocal and dados.Personagem == personagemLocal then
            if dados.Fase == "Avanco" then
                Avanco.Iniciar(personagemLocal, dados)
            elseif dados.Fase == "Sequencia" then
                Avanco.Segurar(personagemLocal)
            elseif dados.Fase == "Recuperacao" and dados.Cancelado ~= true then
                Avanco.AoRecuperar()
            else
                Avanco.Parar()
            end
            if dados.Fase == "Encerrar" then
                carregando = false
                entradaCarga = nil
                pararMira()
            elseif
                dados.Fase ~= "Vendaval"
                and dados.Fase ~= "FimVendaval"
                and dados.Fase ~= "Corte"
            then
                Ataques.Parar()
            end
        end
    end)
    local acumulado = 0
    local ultimaMira = 0
    local limiarMira = math.cos(math.rad(2))
    Ciclo.RenderStepped:Connect(function(intervalo)
        -- Garante que a mira local nao sobreviva fora da Carga (morte, desequipar, etc.).
        if not carregando and miraLocal then
            pararMira()
        end
        acumulado += intervalo
        if acumulado < 0.05 then
            return
        end
        acumulado = 0
        local equipada = espadaInicial()
        faixa.Visible = equipada
        if not equipada then
            cancelarCarga()
        end
        escala.Scale = 1
        local salto = jogador.PlayerGui:FindFirstChild("JumpButton", true)
        local margemInferior = 20
        if Entrada.TouchEnabled then
            margemInferior = 150
            if salto and salto:IsA("GuiObject") and salto.Visible then
                margemInferior =
                    math.max(margemInferior, tela.AbsoluteSize.Y - salto.AbsolutePosition.Y + 12)
            end
        end
        faixa.Position = UDim2.new(1, -16, 1, -margemInferior)
        local agora = workspace:GetServerTimeNow()
        if
            carregando
            and jogador:GetAttribute("FaseHabilidadeEspada") == "Carga"
            and agora - ultimaMira >= 0.05
        then
            local camera = workspace.CurrentCamera
            local anterior = ultimaDirecao
            if
                camera
                and (not anterior or camera.CFrame.LookVector:Dot(anterior) < limiarMira)
            then
                ultimaMira = agora
                enviar("CorteRapido", "Mirar")
            end
        end
        for nome, indicador in indicadores do
            local configuracao = Catalogo.StarterSword[nome]
            local prazo = tonumber(jogador:GetAttribute("Recarga" .. nome)) or 0
            local progresso = 1 - math.clamp((prazo - agora) / configuracao.Recarga, 0, 1)
            local inicioCarga = jogador:GetAttribute("InicioCargaCorteRapido")
            local emCarga = nome == "CorteRapido" and typeof(inicioCarga) == "number"
            if emCarga then
                progresso = math.clamp((agora - inicioCarga) / configuracao.TempoCarga, 0, 1)
            end
            Indicadores.Atualizar(indicador, progresso, if emCarga then progresso else nil)
        end
    end)
end

return Controlador

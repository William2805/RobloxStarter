--!strict

local Acoes = game:GetService("ContextActionService")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Entrada = game:GetService("UserInputService")
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Animador = require(script.Parent.Parent.Animators.DodgeAnimator)
local Ataques = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local remoto = Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
local ControladorEsquiva = {}
local iniciado = false
local ultimoDash = -math.huge
local modalidadeAtual: string? = nil
local conexoes: { RBXScriptConnection } = {}

local function obterFrente(): Vector3
	local camera = Mundo.CurrentCamera
	local personagem = Jogadores.LocalPlayer.Character
	local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
	return (if camera then Regras.ObterDirecaoHorizontal(camera.CFrame.LookVector) else nil)
		or (if raiz and raiz:IsA("BasePart") then Regras.ObterDirecaoHorizontal(raiz.CFrame.LookVector) else nil)
		or Vector3.new(0, 0, -1)
end

local function processarEsquiva(_nome: string, estado: Enum.UserInputState): Enum.ContextActionResult
	if Entrada:GetFocusedTextBox() then
		return Enum.ContextActionResult.Pass
	end
	if estado ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local jogador = Jogadores.LocalPlayer
	local personagem = jogador.Character
	local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
	if not personagem or not humanoide or humanoide.Health <= 0 or humanoide.Sit
		or jogador:GetAttribute("Downed") or jogador:GetAttribute("CarryingVulnerableCargo")
		or jogador:GetAttribute("CombatAction") ~= "Idle" or Ataques.EstaOcupado()
		or Animador.EstaOcupado() or os.clock() - ultimoDash < Configuracao.IntervaloRecarga then
		return Enum.ContextActionResult.Sink
	end
	ultimoDash = os.clock()
	local frente = obterFrente()
	local modalidade = Regras.ObterModalidade(humanoide.MoveDirection, frente)
	remoto:FireServer("Dodge", Regras.ObterDirecao(frente, modalidade), modalidade)
	return Enum.ContextActionResult.Sink
end

function ControladorEsquiva.Iniciar()
	if iniciado then return end
	iniciado = true
	table.insert(conexoes, remoto.OnClientEvent:Connect(function(acao: string, jogador: Player, modalidade: string, inicio: number)
		if acao == "DashIniciado" then
			if jogador == Jogadores.LocalPlayer then modalidadeAtual = modalidade end
			Animador.Registrar(jogador.Character, modalidade, inicio)
		elseif acao == "DashEncerrado" then
			if jogador == Jogadores.LocalPlayer then modalidadeAtual = nil end
			Animador.Parar(jogador.Character)
		end
	end))
	local acumulado = 0
	table.insert(conexoes, Ciclo.Heartbeat:Connect(function(intervalo: number)
		acumulado += intervalo
		if modalidadeAtual and acumulado >= Configuracao.IntervaloDirecao then
			acumulado = 0
			remoto:FireServer("AjustarDash", Regras.ObterDirecao(obterFrente(), modalidadeAtual))
		end
	end))
	table.insert(conexoes, Jogadores.LocalPlayer.CharacterRemoving:Connect(function(personagem: Model)
		modalidadeAtual = nil
		Animador.Parar(personagem)
	end))
	Acoes:BindAction("RUM_Dodge", processarEsquiva, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
	Acoes:SetTitle("RUM_Dodge", "DASH")
	Acoes:SetPosition("RUM_Dodge", UDim2.new(1, -270, 1, -105))
end

function ControladorEsquiva.Parar()
	iniciado = false
	modalidadeAtual = nil
	for _, conexao in conexoes do conexao:Disconnect() end
	table.clear(conexoes)
	Acoes:UnbindAction("RUM_Dodge")
	Animador.PararTodos()
	ultimoDash = -math.huge
end

return ControladorEsquiva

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
local Movimento = require(script.Parent.MovimentoDash)
local remoto = Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
local ControladorEsquiva = {}
local iniciado = false
local recargas = { Curto = 0, Frontal = 0 }
local proximaSolicitacao = 0
local pendente: { Identificador: number, Grupo: "Curto" | "Frontal", PrazoAnterior: number }? = nil
local identificadores: { [Player]: number } = {}
local encerrados: { [Player]: boolean } = {}
local ultimaFrente = Vector3.new(0, 0, -1)
local conexoes: { RBXScriptConnection } = {}

local function obterFrente(): Vector3
	local camera = Mundo.CurrentCamera
	local personagem = Jogadores.LocalPlayer.Character
	local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
	if not camera and raiz and raiz:IsA("BasePart") then
		ultimaFrente = Regras.ObterFrenteCamera(raiz.CFrame.LookVector, ultimaFrente)
	else
		ultimaFrente = Regras.ObterFrenteCamera(if camera then camera.CFrame.LookVector else nil, ultimaFrente)
	end
	return ultimaFrente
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
		or jogador:GetAttribute("Ragdoll") or jogador:GetAttribute("CarryingVulnerableCargo")
		or jogador:GetAttribute("CombatAction") ~= "Idle" or Ataques.EstaOcupado()
		or Animador.EstaOcupado() or pendente ~= nil then
		return Enum.ContextActionResult.Sink
	end
	local frente = obterFrente()
	local modalidade = Regras.ObterModalidade(humanoide.MoveDirection, frente)
	local agora = os.clock()
	if not Regras.RecargaDisponivel(recargas, modalidade, agora) then
		return Enum.ContextActionResult.Sink
	end
	local grupo = Regras.ObterGrupoRecarga(modalidade)
	proximaSolicitacao += 1
	pendente = { Identificador = proximaSolicitacao, Grupo = grupo, PrazoAnterior = recargas[grupo] }
	Regras.RegistrarUso(recargas, modalidade, agora)
	remoto:FireServer("Dodge", Regras.ObterDirecao(frente, modalidade), modalidade, proximaSolicitacao)
	return Enum.ContextActionResult.Sink
end

function ControladorEsquiva.Iniciar()
	if iniciado then return end
	iniciado = true
	table.insert(conexoes, remoto.OnClientEvent:Connect(function(acao: string, jogador: Player, modalidade: string, inicio: number, identificador: number, dado: any, personagem: Model)
		if acao == "DashResposta" then
			local solicitacao = pendente
			if jogador == Jogadores.LocalPlayer and solicitacao and solicitacao.Identificador == identificador then
				if dado ~= true then recargas[solicitacao.Grupo] = solicitacao.PrazoAnterior end
				pendente = nil
			end
			return
		end
		if acao ~= "DashIniciado" and acao ~= "DashEncerrado" and acao ~= "DashContato" then return end
		if typeof(identificador) ~= "number" or jogador.Character ~= personagem then return end
		local anterior = identificadores[jogador] or 0
		if identificador < anterior then return end
		if acao=="DashContato" then
   if identificador~=anterior or encerrados[jogador] then return end
   if jogador==Jogadores.LocalPlayer then Movimento.Parar(true) end
   Animador.Registrar(personagem,"Frente",inicio-Configuracao.DuracaoFrontal)
  elseif acao == "DashIniciado" then
			if identificador == anterior then return end
			identificadores[jogador] = identificador
			encerrados[jogador] = false
			if jogador == Jogadores.LocalPlayer then Movimento.Iniciar(personagem, modalidade, inicio, identificador, dado) end
			Animador.Registrar(personagem, modalidade, inicio)
		elseif acao == "DashEncerrado" then
			if identificador == anterior and encerrados[jogador] then return end
			identificadores[jogador] = identificador
			encerrados[jogador] = true
			if jogador == Jogadores.LocalPlayer then Movimento.Parar(dado ~= "Concluido") end
			Animador.Parar(personagem)
		end
	end))
	local acumulado = 0
	table.insert(conexoes, Ciclo.Heartbeat:Connect(function(intervalo: number)
		acumulado += intervalo
		local identificador, direcao = Movimento.ObterDirecaoDesejada()
		if identificador and direcao and acumulado >= Configuracao.IntervaloDirecao then
			acumulado = 0
			remoto:FireServer("AjustarDash", direcao, identificador)
		end
	end))
	table.insert(conexoes, Jogadores.LocalPlayer.CharacterRemoving:Connect(function(personagem: Model)
		pendente = nil
		recargas = { Curto = 0, Frontal = 0 }
		Movimento.Parar(true)
		Animador.Parar(personagem)
	end))
	table.insert(conexoes, Jogadores.PlayerRemoving:Connect(function(jogador: Player)
		identificadores[jogador] = nil
		encerrados[jogador] = nil
	end))
	Acoes:BindAction("RUM_Dodge", processarEsquiva, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
	Acoes:SetTitle("RUM_Dodge", "DASH")
	Acoes:SetPosition("RUM_Dodge", UDim2.new(1, -270, 1, -105))
end

function ControladorEsquiva.Parar()
	iniciado = false
	Movimento.Parar(true)
	for _, conexao in conexoes do conexao:Disconnect() end
	table.clear(conexoes)
	Acoes:UnbindAction("RUM_Dodge")
	Animador.PararTodos()
	pendente = nil
	recargas = { Curto = 0, Frontal = 0 }
end

return ControladorEsquiva

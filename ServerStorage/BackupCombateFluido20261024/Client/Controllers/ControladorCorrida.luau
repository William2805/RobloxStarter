--!strict

local Jogadores = game:GetService("Players")
local Acoes = game:GetService("ContextActionService")
local Entrada = game:GetService("UserInputService")
local Armazenamento = game:GetService("ReplicatedStorage")
local remoto = Armazenamento:WaitForChild("Remotes"):WaitForChild("RequestAbility") :: RemoteEvent
local ControladorCorrida = {}
local conexoes: { RBXScriptConnection } = {}
local iniciado = false
local solicitada = false
local geracao = 0
local teclasCamera: StringValue? = nil
local teclasAnteriores = "LeftShift,RightShift"

local function processarCorrida(_nome: string, estado: Enum.UserInputState): Enum.ContextActionResult
	if Entrada:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
	if estado == Enum.UserInputState.Begin then
		local jogador = Jogadores.LocalPlayer
		local humanoide = if jogador.Character then jogador.Character:FindFirstChildOfClass("Humanoid") else nil
		if humanoide and humanoide.Health > 0 and not jogador:GetAttribute("Ragdoll")
			and not jogador:GetAttribute("Atordoado") and not jogador:GetAttribute("Bloqueando") then
			solicitada = not solicitada
			remoto:FireServer("DefinirCorrida", solicitada)
		end
	end
	return Enum.ContextActionResult.Sink
end

-- O binding nativo permanece responsável pela câmera; somente as teclas mudam.
local function configurarCamera(geracaoAtual: number)
	local roteiros = Jogadores.LocalPlayer:WaitForChild("PlayerScripts", 10)
	local modulo = if roteiros then roteiros:WaitForChild("PlayerModule", 10) else nil
	local camera = if modulo then modulo:WaitForChild("CameraModule", 10) else nil
	local controlador = if camera then camera:WaitForChild("MouseLockController", 10) else nil
	if not iniciado or geracaoAtual ~= geracao then return end
	if not controlador then warn("[RUM] Controlador nativo de câmera indisponível") return end
	local teclas = controlador:FindFirstChild("BoundKeys")
	if not teclas then
		teclas = Instance.new("StringValue")
		teclas.Name = "BoundKeys"
		(teclas :: StringValue).Value = teclasAnteriores
		teclas.Parent = controlador
	end
	if not teclas:IsA("StringValue") then return end
	teclasCamera = teclas
	teclasAnteriores = teclas.Value
	teclas.Value = "LeftControl,RightControl"
end

function ControladorCorrida.Iniciar()
	if iniciado then return end
	iniciado = true
	geracao += 1
	local jogador = Jogadores.LocalPlayer
	solicitada = jogador:GetAttribute("CorridaSolicitada") == true
	table.insert(conexoes, jogador.CharacterRemoving:Connect(function() solicitada = false end))
	table.insert(conexoes, jogador.CharacterAdded:Connect(function() solicitada = false end))
	table.insert(conexoes, jogador:GetAttributeChangedSignal("Ragdoll"):Connect(function()
		if jogador:GetAttribute("Ragdoll") then solicitada = false end
	end))
	Acoes:BindActionAtPriority("RUM_Corrida", processarCorrida, false,
		Enum.ContextActionPriority.High.Value, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)
	Acoes:BindActionAtPriority("RUM_ProtegerTeclaCamera", function()
		return if Entrada:GetFocusedTextBox() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl)
	task.spawn(configurarCamera, geracao)
end

function ControladorCorrida.Parar()
	if not iniciado then return end
	iniciado = false
	geracao += 1
	solicitada = false
	remoto:FireServer("DefinirCorrida", false)
	for _, conexao in conexoes do conexao:Disconnect() end
	table.clear(conexoes)
	Acoes:UnbindAction("RUM_Corrida")
	Acoes:UnbindAction("RUM_ProtegerTeclaCamera")
	if teclasCamera then teclasCamera.Value = teclasAnteriores end
	teclasCamera = nil
end

return ControladorCorrida

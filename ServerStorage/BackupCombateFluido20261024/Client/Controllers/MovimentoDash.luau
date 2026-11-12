--!strict

local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")
local Jogadores = game:GetService("Players")
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
local MovimentoDash = {}

type Execucao = {
	Identificador: number, Personagem: Model, Raiz: BasePart, Humanoide: Humanoid,
	Modalidade: string, Inicio: number, Direcao: Vector3, Desejada: Vector3,
	FrenteCamera: Vector3, UltimaPosicao: Vector3, Percorrido: number,
	RotacaoAutomatica: boolean, Bloqueado: boolean, Conexao: RBXScriptConnection?,
}
local execucao: Execucao? = nil

function MovimentoDash.Parar(preservarImpulso: boolean?)
	local atual = execucao
	if not atual then return end
	execucao = nil
	if atual.Conexao then atual.Conexao:Disconnect() end
	if atual.Humanoide.Parent then atual.Humanoide.AutoRotate = atual.RotacaoAutomatica end
	if not preservarImpulso and atual.Raiz.Parent then
		-- Devolve o controle a caminhada sem um quadro parado entre as duas acoes.
		local movimento = atual.Humanoide.MoveDirection
		local horizontal = Vector3.new(movimento.X, 0, movimento.Z)
		local caminhada = if horizontal.Magnitude > 0 then horizontal.Unit * math.min(1, horizontal.Magnitude)
			* atual.Humanoide.WalkSpeed else Vector3.zero
		atual.Raiz.AssemblyLinearVelocity = caminhada + Vector3.new(0, atual.Raiz.AssemblyLinearVelocity.Y, 0)
	end
end

function MovimentoDash.ObterDirecaoDesejada(): (number?, Vector3?)
	local atual = execucao
	return if atual then atual.Identificador else nil, if atual then atual.Desejada else nil
end

function MovimentoDash.Iniciar(personagem: Model, modalidade: string, inicio: number, identificador: number, direcao: Vector3)
	MovimentoDash.Parar(true)
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not humanoide or not raiz or not raiz:IsA("BasePart") then return end
	if Mundo:GetServerTimeNow() - inicio >= Regras.ObterDuracaoTotal(modalidade) then return end
	local parametros = RaycastParams.new()
	parametros.FilterType = Enum.RaycastFilterType.Exclude
	parametros.FilterDescendantsInstances = { personagem }
	parametros.RespectCanCollide = true
	local atual: Execucao = {
		Identificador = identificador, Personagem = personagem, Raiz = raiz, Humanoide = humanoide,
		Modalidade = modalidade, Inicio = inicio, Direcao = direcao, Desejada = direcao,
		FrenteCamera = Regras.ObterFrente(direcao, modalidade), UltimaPosicao = raiz.Position,
		Percorrido = 0, RotacaoAutomatica = humanoide.AutoRotate, Bloqueado = false, Conexao = nil,
	}
	execucao = atual
	humanoide.AutoRotate = false
	atual.Conexao = Ciclo.PreSimulation:Connect(function(intervalo: number)
		local jogador = Jogadores.LocalPlayer
		local interrompido = jogador.Character ~= personagem or not personagem.Parent or not raiz.Parent
			or humanoide.Health <= 0 or humanoide.Sit or humanoide.PlatformStand or raiz.Anchored
			or humanoide:GetState() == Enum.HumanoidStateType.Freefall
			or humanoide:GetState() == Enum.HumanoidStateType.FallingDown
			or jogador:GetAttribute("Ragdoll") == true or jogador:GetAttribute("Atordoado") == true
			or jogador:GetAttribute("Bloqueando") == true or jogador:GetAttribute("CarryingVulnerableCargo") == true
		if interrompido then MovimentoDash.Parar(true); return end
		local tempo = math.max(0, Mundo:GetServerTimeNow() - inicio)
		if tempo >= Regras.ObterDuracaoTotal(modalidade) then MovimentoDash.Parar(false); return end
		local camera = Mundo.CurrentCamera
		atual.FrenteCamera = Regras.ObterFrenteCamera(if camera then camera.CFrame.LookVector else nil, atual.FrenteCamera)
		atual.Desejada = Regras.ObterDirecao(atual.FrenteCamera, modalidade)
		atual.Direcao = Regras.SuavizarDirecao(atual.Direcao, atual.Desejada, intervalo)
		local frente = Regras.ObterFrente(atual.Direcao, modalidade)
		local posicao = raiz.Position
		local deslocamento = posicao - atual.UltimaPosicao
		atual.Percorrido += Vector3.new(deslocamento.X, 0, deslocamento.Z).Magnitude
		atual.UltimaPosicao = posicao
		raiz.CFrame = CFrame.lookAt(posicao, posicao + frente)
		local passo = Regras.ObterPasso(modalidade, tempo, intervalo, atual.Percorrido)
		if passo > 0 and not atual.Bloqueado then
			local quadroColisao, volume = Regras.ObterVolumeColisao(raiz.CFrame)
			local obstaculo = Mundo:Blockcast(quadroColisao, volume,
				atual.Direcao * (passo + Configuracao.MargemColisao), parametros)
			if obstaculo and Regras.ContatoBloqueiaDash(obstaculo.Normal, humanoide.MaxSlopeAngle) then
				atual.Bloqueado = true
			end
		end
		local velocidade = if intervalo > 0 and not atual.Bloqueado then atual.Direcao * (passo / intervalo) else Vector3.zero
		raiz.AssemblyLinearVelocity = velocidade + Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
	end)
end

return MovimentoDash

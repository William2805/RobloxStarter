--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Ciclo = game:GetService("RunService")
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Combate = require(Armazenamento.Shared.Config.CombatConfig)
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local RegrasCombate = require(Armazenamento.Shared.Combat.CombatRules)
local AnimadorDash = require(script.Parent.AnimadorDash)
local ServicoDash = {}
local servicoCombate: any
local inventario: any
local inimigos: any
local remoto: RemoteEvent

type EstadoDash = {
	Direcao: Vector3, AtualizadoEm: number, Cancelado: boolean,
	Modalidade: string, TerminaEm: number, EstadoCombate: any, Atacando: boolean,
}
local ativos: { [Player]: EstadoDash } = {}

function ServicoDash.PermiteAtaque(jogador: Player, estado: any): boolean
	local dash = ativos[jogador]
	return dash ~= nil and not dash.Cancelado and not dash.Atacando
		and dash.EstadoCombate == estado and estado.Action == "Dodging"
		and os.clock() < dash.TerminaEm and Regras.PermiteAtaque(dash.Modalidade)
end

function ServicoDash.RegistrarAtaque(jogador: Player, estado: any)
	local dash = ativos[jogador]
	if dash and dash.EstadoCombate == estado and Regras.PermiteAtaque(dash.Modalidade) then
		dash.Atacando = true
	end
end

function ServicoDash.ObterFimDash(jogador: Player, estado: any): number?
	local dash = ativos[jogador]
	return if dash and not dash.Cancelado and dash.EstadoCombate == estado then dash.TerminaEm else nil
end

function ServicoDash.Inicializar(combate: any, servicoInventario: any, servicoInimigos: any, evento: RemoteEvent)
	servicoCombate = combate
	inventario = servicoInventario
	inimigos = servicoInimigos
	remoto = evento
end

function ServicoDash.AjustarDirecao(jogador: Player, valor: any)
	local dash = ativos[jogador]
	if not dash then return end
	local agora = os.clock()
	local intervalo = agora - dash.AtualizadoEm
	if intervalo < Configuracao.IntervaloDirecao * 0.75 then return end
	local direcao = Regras.ObterDirecaoHorizontal(valor)
	if not direcao then return end
	dash.Direcao = Regras.LimitarCurva(dash.Direcao, direcao,
		Configuracao.VelocidadeAngular * math.min(intervalo, 0.1))
	dash.AtualizadoEm = agora
end

function ServicoDash.Liberar(jogador: Player)
	local dash = ativos[jogador]
	if dash then dash.Cancelado = true end
end

function ServicoDash.Parar()
	for _, dash in ativos do dash.Cancelado = true end
end

function ServicoDash.Tentar(jogador: Player, valor: any, modalidade: any, estado: any, estadoValido: () -> boolean): boolean
	local direcao = Regras.ObterDirecaoHorizontal(valor)
	if not direcao or not Regras.ModalidadeValida(modalidade) then return false end
	local personagem = jogador.Character
	local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
	local raiz = if personagem then personagem:FindFirstChild("HumanoidRootPart") else nil
	local agora = os.clock()
	if not personagem or not humanoide or not raiz or not raiz:IsA("BasePart")
		or raiz.Anchored or humanoide.Sit or humanoide.PlatformStand or ativos[jogador]
		or humanoide.FloorMaterial == Enum.Material.Air
		or not RegrasCombate.podeEsquivar(humanoide.Health > 0,
			jogador:GetAttribute("Downed") == true,
			jogador:GetAttribute("CarryingVulnerableCargo") == true,
			estado.ActionEndsAt, estado.DodgeCooldownEndsAt, agora) then return false end
	local frontal = modalidade == "Frente"
	local duracao = if frontal then Configuracao.DuracaoFrontal else Configuracao.DuracaoCurta
	local distancia = if frontal then Configuracao.DistanciaFrontal else Configuracao.DistanciaCurta
	local velocidade = distancia / duracao
	local total = duracao + (if frontal then Configuracao.DuracaoAtaque else 0)
	local parametros = RaycastParams.new()
	parametros.FilterType = Enum.RaycastFilterType.Exclude
	parametros.FilterDescendantsInstances = { personagem }
	parametros.RespectCanCollide = true
	local tamanho = Vector3.new(2.5, 3.5, 2.5)
	if Mundo:Blockcast(raiz.CFrame, tamanho, direcao * (Configuracao.MargemColisao + 0.5), parametros) then return false end
	if not raiz:CanSetNetworkOwnership() then return false end
	local trilha = AnimadorDash.Iniciar(personagem, modalidade)
	if not trilha then return false end
	raiz:SetNetworkOwner(nil)
	local rotacaoAutomatica = humanoide.AutoRotate
	humanoide.AutoRotate = false
	local armaInicial = inventario:ObterDefinicaoArmaEquipada(jogador)
	estado.Generation += 1
	local geracao = estado.Generation
	estado.Action = "Dodging"
	estado.ActionEndsAt = agora + total
	estado.DodgeCooldownEndsAt = agora + Configuracao.IntervaloRecarga
	estado.InvulnerableStartsAt = agora + Combate.Dodge.IFrameDelay
	estado.InvulnerableEndsAt = agora + Combate.Dodge.IFrameDelay + Combate.Dodge.IFrameDuration
	local dash: EstadoDash = {
		Direcao = direcao, AtualizadoEm = agora, Cancelado = false,
		Modalidade = modalidade, TerminaEm = agora + total, EstadoCombate = estado, Atacando = false,
	}
	ativos[jogador] = dash
	jogador:SetAttribute("CombatAction", "Dodging")
	remoto:FireAllClients("DashIniciado", jogador, modalidade, Mundo:GetServerTimeNow())
	task.spawn(function()
		local acertou = false
		local bloqueado = false
		local ultimaPosicao = raiz.Position
		local percorrido = 0
		local intervalo = 1 / 60
		local sincronizouTrilha = false
		local function continuaValido(): boolean
			return estadoValido() and not dash.Cancelado
				and Regras.MantemDash(geracao, estado.Generation, modalidade, dash.Atacando, estado.Action)
				and jogador.Character == personagem and personagem.Parent ~= nil
				and raiz.Parent ~= nil and humanoide.Health > 0
				and not jogador:GetAttribute("Downed") and not humanoide.PlatformStand
				and not humanoide.Sit and not jogador:GetAttribute("CarryingVulnerableCargo")
		end
		local function executar()
			while os.clock() - agora < total and continuaValido() do
				local tempo = os.clock() - agora
				local velocidadeAtual = velocidade * Regras.ObterMultiplicadorVelocidade(
					modalidade, tempo / duracao, Configuracao.IntensidadeImpulsoFrontal)
				if not sincronizouTrilha and trilha.Length > 0 then
					trilha.TimePosition = math.min(tempo, trilha.Length)
					sincronizouTrilha = true
				end
				local posicao = raiz.Position
				percorrido += Vector3.new(posicao.X - ultimaPosicao.X, 0, posicao.Z - ultimaPosicao.Z).Magnitude
				ultimaPosicao = posicao
				local frente = Regras.ObterFrente(dash.Direcao, modalidade)
				raiz.CFrame = CFrame.lookAt(posicao, posicao + frente)
				if tempo < duracao and not bloqueado then
					local passo = math.min(velocidadeAtual * math.min(intervalo, 0.1), distancia - percorrido)
					local obstaculo = Mundo:Blockcast(raiz.CFrame, tamanho,
						dash.Direcao * math.max(0.01, passo + Configuracao.MargemColisao), parametros)
					bloqueado = obstaculo ~= nil or passo <= 0
					if bloqueado then estado.InvulnerableEndsAt = os.clock() end
				end
				local deslocando = tempo < duracao and not bloqueado
				raiz.AssemblyLinearVelocity = (if deslocando then dash.Direcao * velocidadeAtual else Vector3.zero)
					+ Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
				if frontal and not acertou and tempo >= duracao + Configuracao.TempoAcerto then
					acertou = true
					local arma = inventario:ObterDefinicaoArmaEquipada(jogador)
					if arma and armaInicial and arma.Id == armaInicial.Id then
						local alvo = servicoCombate:EncontrarAlvos(jogador, arma.Range, frente, 0.15)[1]
						if alvo then
							if alvo.Kind == "Enemy" then
								inimigos:AplicarDano(alvo.Model, arma.Damage, jogador)
							elseif alvo.Player then
								servicoCombate:AplicarPostura(jogador, alvo.Player, Combate.BasicPostureDamage, frente)
							end
						end
					end
				end
				if bloqueado and not frontal then break end
				intervalo = Ciclo.Heartbeat:Wait()
			end
		end
		local sucesso, erro = pcall(executar)
		AnimadorDash.Parar(trilha)
		if raiz.Parent then
			-- Preserva um eventual impulso de knockdown que cancelou a acao.
			if continuaValido() then raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0) end
			if raiz:CanSetNetworkOwnership() then raiz:SetNetworkOwnershipAuto() end
		end
		if humanoide.Parent then humanoide.AutoRotate = rotacaoAutomatica end
		if ativos[jogador] == dash then
			ativos[jogador] = nil
			remoto:FireAllClients("DashEncerrado", jogador)
		end
		if estadoValido() then
			-- Um golpe iniciado no dash pode terminar depois do deslocamento.
			if estado.Action == "Dodging" then
				estado.Action = "Idle"
				estado.ActionEndsAt = os.clock()
				jogador:SetAttribute("CombatAction", "Idle")
			end
			estado.InvulnerableStartsAt = 0
			estado.InvulnerableEndsAt = 0
		end
		if not sucesso then warn("[Dash] " .. tostring(erro)) end
	end)
	return true
end

return ServicoDash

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
	Direcao: Vector3, Desejada: Vector3, Identificador: number, AtualizadoEm: number, Cancelado: boolean,
	Modalidade: string, TerminaEm: number, EstadoCombate: any, Atacando: boolean,
	InicioServidor: number, Personagem: Model, AvisouEncerramento: boolean,
}
local ativos: { [Player]: EstadoDash } = {}
local proximoIdentificador = 0

local function avisarEncerramento(jogador: Player, dash: EstadoDash, motivo: string)
	if dash.AvisouEncerramento then return end
	dash.AvisouEncerramento = true
	remoto:FireAllClients("DashEncerrado", jogador, dash.Modalidade, dash.InicioServidor,
		dash.Identificador, motivo, dash.Personagem)
end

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

function ServicoDash.AjustarDirecao(jogador: Player, valor: any, identificador: any)
	local dash = ativos[jogador]
	if not dash or dash.Cancelado or not Regras.IdentificadorCorresponde(identificador, dash.Identificador)
		or os.clock() >= dash.TerminaEm then return end
	local agora = os.clock()
	if agora - dash.AtualizadoEm < Configuracao.IntervaloDirecao then return end
	local direcao = Regras.ObterDirecaoHorizontal(valor)
	if not direcao then return end
	dash.Desejada = direcao
	dash.AtualizadoEm = agora
end

function ServicoDash.Liberar(jogador: Player)
	local dash = ativos[jogador]
	if dash then
		dash.Cancelado = true
		avisarEncerramento(jogador, dash, "Interrompido")
	end
end

function ServicoDash.Parar()
	for jogador in ativos do ServicoDash.Liberar(jogador) end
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
			estado.ActionEndsAt, estado.RecargasDash[Regras.ObterGrupoRecarga(modalidade)], agora) then return false end
	local frontal = modalidade == "Frente"
	local duracao = if frontal then Configuracao.DuracaoFrontal else Configuracao.DuracaoCurta
	local total = duracao + (if frontal then Configuracao.DuracaoAtaque else 0)
	local parametros = RaycastParams.new()
	parametros.FilterType = Enum.RaycastFilterType.Exclude
	parametros.FilterDescendantsInstances = { personagem }
	parametros.RespectCanCollide = true
	local quadroColisao, tamanho = Regras.ObterVolumeColisao(raiz.CFrame)
	local contatoInicial = Mundo:Blockcast(quadroColisao, tamanho, direcao * (Configuracao.MargemColisao + 0.5), parametros)
	if contatoInicial and Regras.ContatoBloqueiaDash(contatoInicial.Normal, humanoide.MaxSlopeAngle) then return false end
	if not raiz:CanSetNetworkOwnership() then return false end
	local trilha = AnimadorDash.Iniciar(personagem, modalidade)
	if not trilha then return false end
	raiz:SetNetworkOwner(jogador)
	local armaInicial = inventario:ObterDefinicaoArmaEquipada(jogador)
	estado.Generation += 1
	local geracao = estado.Generation
	estado.Action = "Dodging"
	estado.ActionEndsAt = agora + total
	Regras.RegistrarUso(estado.RecargasDash, modalidade, agora)
	estado.InvulnerableStartsAt = agora + Combate.Dodge.IFrameDelay
	estado.InvulnerableEndsAt = agora + Combate.Dodge.IFrameDelay + Combate.Dodge.IFrameDuration
	proximoIdentificador += 1
	local identificador = proximoIdentificador
	local inicioServidor = Mundo:GetServerTimeNow()
	local dash: EstadoDash = {
		Direcao = direcao, Desejada = direcao, Identificador = identificador, AtualizadoEm = agora, Cancelado = false,
		Modalidade = modalidade, TerminaEm = agora + total, EstadoCombate = estado, Atacando = false,
		InicioServidor = inicioServidor, Personagem = personagem, AvisouEncerramento = false,
	}
	ativos[jogador] = dash
	jogador:SetAttribute("CombatAction", "Dodging")
	remoto:FireAllClients("DashIniciado", jogador, modalidade, inicioServidor, identificador, direcao, personagem)
	task.spawn(function()
		local acertou = false
		local motivo = "Concluido"
		local ultimaPosicao = raiz.Position
		local ultimaValida = raiz.CFrame
		local ultimaMudanca = agora
		local percorrido = 0
		local intervalo = 1 / 60
		local sincronizouTrilha = false
		local function continuaValido(): boolean
			return estadoValido() and not dash.Cancelado
				and Regras.MantemDash(geracao, estado.Generation, modalidade, dash.Atacando, estado.Action)
				and jogador.Character == personagem and personagem.Parent ~= nil
				and raiz.Parent ~= nil and humanoide.Health > 0
				and humanoide:GetState() ~= Enum.HumanoidStateType.Freefall
				and humanoide:GetState() ~= Enum.HumanoidStateType.FallingDown
				and not jogador:GetAttribute("Downed") and not humanoide.PlatformStand
				and not humanoide.Sit and not jogador:GetAttribute("CarryingVulnerableCargo")
		end
		local function executar()
			while os.clock() - agora < total and continuaValido() do
				local tempo = os.clock() - agora
				dash.Direcao = Regras.SuavizarDirecao(dash.Direcao, dash.Desejada, intervalo)
				if not sincronizouTrilha and trilha.Length > 0 then
					trilha.TimePosition = math.min(tempo, trilha.Length)
					sincronizouTrilha = true
				end
				local posicao = raiz.Position
				local deslocamento = posicao - ultimaPosicao
				local passo = Vector3.new(deslocamento.X, 0, deslocamento.Z).Magnitude
				local invalido = not Regras.PosicaoValida(posicao)
					or not Regras.ValidarDeslocamento(modalidade, tempo, os.clock() - ultimaMudanca, percorrido, passo)
				local quadroValidacao, volume = Regras.ObterVolumeColisao(ultimaValida)
				local obstaculo = if not invalido and deslocamento.Magnitude > 0.001 then
					Mundo:Blockcast(quadroValidacao, volume, deslocamento, parametros) else nil
				local colisaoBloqueante = obstaculo ~= nil
					and Regras.ContatoBloqueiaDash(obstaculo.Normal, humanoide.MaxSlopeAngle)
				if invalido or colisaoBloqueante then
					motivo = if invalido then "MovimentoInvalido" else "Colisao"
					warn(string.format("[Dash] Correcao: motivo=%s tempo=%.3f passo=%.3f percurso=%.3f objeto=%s normal=%s origem=%s destino=%s",
						motivo, tempo, passo, percorrido,
						if obstaculo then obstaculo.Instance:GetFullName() else "nenhum",
						if obstaculo then tostring(obstaculo.Normal) else "nenhuma",
						tostring(ultimaPosicao), tostring(posicao)))
					estado.InvulnerableEndsAt = os.clock()
					-- A correcao e excepcional; o servidor nao disputa a simulacao normal.
					if raiz:CanSetNetworkOwnership() then raiz:SetNetworkOwner(nil) end
					raiz.CFrame = ultimaValida
					raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
					break
				end
				if deslocamento.Magnitude > 0.001 then ultimaMudanca = os.clock() end
				percorrido += passo
				ultimaPosicao = posicao
				ultimaValida = raiz.CFrame
				local frente = Regras.ObterFrente(dash.Direcao, modalidade)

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
				intervalo = Ciclo.Heartbeat:Wait()
			end
		end
		local sucesso, erro = pcall(executar)
		if not sucesso then motivo = "Falha" end
		if motivo == "Concluido" and not continuaValido() then motivo = "Interrompido" end
		AnimadorDash.Parar(trilha)
		if ativos[jogador] == dash then
			ativos[jogador] = nil
			avisarEncerramento(jogador, dash, motivo)
		end
		if raiz.Parent and raiz:CanSetNetworkOwnership() then
			if motivo == "MovimentoInvalido" or motivo == "Colisao" then
				-- Impede que um pacote fisico antigo desfaça a correcao imediatamente.
				task.delay(Configuracao.ToleranciaReplicacao, function()
					if raiz.Parent and not ativos[jogador] and raiz:CanSetNetworkOwnership() then raiz:SetNetworkOwnershipAuto() end
				end)
			elseif motivo ~= "Concluido" then
				raiz:SetNetworkOwnershipAuto()
			end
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
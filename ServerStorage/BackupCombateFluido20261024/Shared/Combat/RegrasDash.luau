--!strict

local RegrasDash = {}
local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoDash)

export type PrazosRecarga = { Curto: number, Frontal: number }

function RegrasDash.ObterGrupoRecarga(modalidade: string): "Curto" | "Frontal"
	return if modalidade == "Frente" then "Frontal" else "Curto"
end

function RegrasDash.ObterRecarga(modalidade: string): number
	return if modalidade == "Frente" then Configuracao.RecargaFrontal else Configuracao.RecargaCurta
end

function RegrasDash.RecargaDisponivel(prazos: PrazosRecarga, modalidade: string, agora: number): boolean
	return agora >= prazos[RegrasDash.ObterGrupoRecarga(modalidade)]
end

function RegrasDash.RegistrarUso(prazos: PrazosRecarga, modalidade: string, agora: number)
	prazos[RegrasDash.ObterGrupoRecarga(modalidade)] = agora + RegrasDash.ObterRecarga(modalidade)
end

function RegrasDash.ObterDuracao(modalidade: string): number
	return if modalidade == "Frente" then Configuracao.DuracaoFrontal else Configuracao.DuracaoCurta
end

function RegrasDash.ObterDuracaoTotal(modalidade: string): number
	return RegrasDash.ObterDuracao(modalidade) + (if modalidade == "Frente" then Configuracao.DuracaoAtaque else 0)
end

function RegrasDash.ObterDistancia(modalidade: string): number
	return if modalidade == "Frente" then Configuracao.DistanciaFrontal else Configuracao.DistanciaCurta
end

-- Integral da curva de velocidade: o orcamento termina no alcance original.
function RegrasDash.ObterDistanciaPlanejada(modalidade: string, tempo: number): number
	local progresso = math.clamp(tempo / RegrasDash.ObterDuracao(modalidade), 0, 1)
	local intensidade = if modalidade == "Frente" then Configuracao.IntensidadeImpulsoFrontal else 0
	return RegrasDash.ObterDistancia(modalidade) * (progresso + intensidade * (progresso - progresso * progresso))
end

function RegrasDash.ObterPasso(modalidade: string, tempo: number, intervalo: number, percorrido: number): number
	if intervalo <= 0 then return 0 end
	local planejado = RegrasDash.ObterDistanciaPlanejada(modalidade, tempo + intervalo)
		- RegrasDash.ObterDistanciaPlanejada(modalidade, tempo)
	return math.max(0, math.min(planejado, RegrasDash.ObterDistancia(modalidade) - percorrido))
end

function RegrasDash.SuavizarDirecao(atual: Vector3, desejada: Vector3, intervalo: number): Vector3
	local angulo = math.atan2(atual:Cross(desejada).Y, math.clamp(atual:Dot(desejada), -1, 1))
	local tempo = math.max(0, intervalo)
	local erro = math.abs(angulo)
	-- Integra exatamente a fase limitada e a fase exponencial, inclusive no mesmo quadro.
	local limiar = Configuracao.VelocidadeAngular / Configuracao.RespostaDirecao
	local tempoLimitado = math.min(tempo, math.max(0, (erro - limiar) / Configuracao.VelocidadeAngular))
	local restante = (erro - Configuracao.VelocidadeAngular * tempoLimitado)
		* math.exp(-Configuracao.RespostaDirecao * (tempo - tempoLimitado))
	local passo = math.sign(angulo) * (erro - restante)
	return CFrame.fromAxisAngle(Vector3.yAxis, passo):VectorToWorldSpace(atual).Unit
end

function RegrasDash.ObterFrenteCamera(valor: Vector3?, anterior: Vector3): Vector3
	local horizontal = if valor then RegrasDash.ObterDirecaoHorizontal(valor) else nil
	return horizontal or anterior
end

function RegrasDash.PosicaoValida(posicao: Vector3): boolean
	for _, componente in { posicao.X, posicao.Y, posicao.Z } do
		if componente ~= componente or math.abs(componente) > 1e7 then return false end
	end
	return true
end

function RegrasDash.ValidarDeslocamento(modalidade: string, tempo: number, intervalo: number, percorrido: number, passo: number): boolean
	if passo ~= passo or passo < 0 or percorrido ~= percorrido or percorrido < 0 then return false end
	local alcance = RegrasDash.ObterDistancia(modalidade)
	local velocidadeMaxima = alcance / RegrasDash.ObterDuracao(modalidade)
		* (if modalidade == "Frente" then 1 + Configuracao.IntensidadeImpulsoFrontal else 1)
	local tolerancia = Configuracao.ToleranciaReplicacao
	local margem = Configuracao.MargemNumericaDeslocamento
	-- A observacao replicada pode chegar durante a recuperacao do golpe frontal.
	-- O motor continua terminando o avanco no prazo original; o alcance nao e renovado.
	return (tempo <= RegrasDash.ObterDuracaoTotal(modalidade) + tolerancia or passo <= margem)
		and percorrido + passo <= alcance + margem
		and percorrido + passo <= RegrasDash.ObterDistanciaPlanejada(modalidade, tempo + tolerancia) + margem
		and passo <= velocidadeMaxima * (math.max(0, intervalo) + tolerancia) + margem
end

function RegrasDash.IdentificadorCorresponde(recebido: any, atual: number): boolean
	return typeof(recebido) == "number" and recebido == atual
end

-- Contato de pouso em piso transitavel nao deve provocar retorno de posicao.
function RegrasDash.ContatoBloqueiaDash(normal: Vector3, inclinacaoMaxima: number): boolean
	local limite = math.cos(math.rad(math.clamp(inclinacaoMaxima, 0, 89)))
	return normal.Y < limite - 0.0001
end

function RegrasDash.ObterVolumeColisao(quadro: CFrame): (CFrame, Vector3)
	-- Conserva a face superior e as laterais. A faixa inferior de meio stud
	-- acomoda bordas baixas do piso que o Humanoid ultrapassa ao pousar.
	return quadro + Vector3.new(0, 0.25, 0), Vector3.new(2.5, 3, 2.5)
end

function RegrasDash.PermiteAtaque(modalidade: any): boolean
	return modalidade == "Direita" or modalidade == "Esquerda" or modalidade == "Tras"
end

function RegrasDash.MantemDash(geracaoInicial: number, geracaoAtual: number, modalidade: string, ataqueSobreposto: boolean, acao: string): boolean
	return geracaoAtual == geracaoInicial or (RegrasDash.PermiteAtaque(modalidade)
		and ataqueSobreposto and (acao == "Attacking" or acao == "Dodging"))
end

-- O reforco inicial decai de forma simetrica e preserva a distancia total planejada.
function RegrasDash.ObterMultiplicadorVelocidade(modalidade: string, progresso: number, intensidade: number): number
	if modalidade ~= "Frente" then return 1 end
	return 1 + math.clamp(intensidade, 0, 0.1) * (1 - 2 * math.clamp(progresso, 0, 1))
end

function RegrasDash.ObterDirecaoHorizontal(valor: any): Vector3?
	if typeof(valor) ~= "Vector3" then
		return nil
	end
	for _, componente in { valor.X, valor.Y, valor.Z } do
		if componente ~= componente or math.abs(componente) > 10000 then
			return nil
		end
	end
	local horizontal = Vector3.new(valor.X, 0, valor.Z)
	return if horizontal.Magnitude >= 0.1 then horizontal.Unit else nil
end

function RegrasDash.ModalidadeValida(modalidade: any): boolean
	return modalidade == "Frente" or modalidade == "Tras"
		or modalidade == "Direita" or modalidade == "Esquerda"
end

function RegrasDash.ObterModalidade(movimento: Vector3, frente: Vector3): string
	if movimento.Magnitude < 0.1 then
		return "Frente"
	end
	local direita = frente:Cross(Vector3.yAxis)
	local lateral = movimento:Dot(direita)
	local frontal = movimento:Dot(frente)
	if math.abs(lateral) > math.abs(frontal) then
		return if lateral > 0 then "Direita" else "Esquerda"
	end
	return if frontal >= 0 then "Frente" else "Tras"
end

function RegrasDash.ObterDirecao(frente: Vector3, modalidade: string): Vector3
	if modalidade == "Tras" then
		return -frente
	elseif modalidade == "Direita" then
		return frente:Cross(Vector3.yAxis)
	elseif modalidade == "Esquerda" then
		return -frente:Cross(Vector3.yAxis)
	end
	return frente
end

function RegrasDash.ObterFrente(direcao: Vector3, modalidade: string): Vector3
	if modalidade == "Tras" then
		return -direcao
	elseif modalidade == "Direita" then
		return Vector3.yAxis:Cross(direcao)
	elseif modalidade == "Esquerda" then
		return direcao:Cross(Vector3.yAxis)
	end
	return direcao
end

function RegrasDash.LimitarCurva(atual: Vector3, desejada: Vector3, limite: number): Vector3
	local angulo = math.atan2(atual:Cross(desejada).Y, atual:Dot(desejada))
	return CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(angulo, -limite, limite)):VectorToWorldSpace(atual)
end

return RegrasDash
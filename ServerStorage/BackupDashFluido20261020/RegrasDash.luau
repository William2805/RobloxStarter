--!strict

local RegrasDash = {}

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

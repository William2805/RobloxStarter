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

function RegrasDash.RecargaDisponivel(
    prazos: PrazosRecarga,
    modalidade: string,
    agora: number
): boolean
    return agora >= prazos[RegrasDash.ObterGrupoRecarga(modalidade)]
end

function RegrasDash.RegistrarUso(prazos: PrazosRecarga, modalidade: string, agora: number)
    local prazo = agora + RegrasDash.ObterRecarga(modalidade)
    prazos[RegrasDash.ObterGrupoRecarga(modalidade)] = prazo
end

function RegrasDash.ObterDuracao(modalidade: string): number
    if modalidade == "Frente" then
        return Configuracao.DuracaoFrontal
    end
    if modalidade == "Direita" or modalidade == "Esquerda" then
        return Configuracao.DuracaoLateral
    end
    return Configuracao.DuracaoCurta
end

function RegrasDash.ObterDuracaoTotal(modalidade: string): number
    return if modalidade == "Frente"
        then Configuracao.TempoAcerto + math.max(
            Configuracao.DuracaoAtaque,
            Configuracao.DuracaoAnimacaoGolpeFrontal
        )
        else RegrasDash.ObterDuracao(modalidade)
end

function RegrasDash.ObterVelocidadeMaxima(modalidade: string): number
    if modalidade == "Frente" then
        return Configuracao.VelocidadeFrontal
    end
    return if modalidade == "Tras"
        then Configuracao.VelocidadeTraseira
        else Configuracao.VelocidadeLateral
end

-- O tempo do golpe permanece independente do fim fisico da frenagem.
function RegrasDash.ObterDuracaoImpulso(modalidade: string): number
    return if modalidade == "Frente"
        then Configuracao.InicioDesaceleracaoFrontal + Configuracao.DuracaoDesaceleracaoFrontal
        else RegrasDash.ObterDuracao(modalidade)
end

function RegrasDash.ObterFatorFrenagem(tempo: number, duracao: number): number
    local progresso = math.clamp(tempo / math.max(duracao, 0.001), 0, 1)
    return 1 - progresso * progresso * (3 - 2 * progresso)
end

function RegrasDash.ObterVelocidade(modalidade: string, tempo: number): number
    if tempo < 0 or tempo >= RegrasDash.ObterDuracaoImpulso(modalidade) then
        return 0
    end
    if modalidade == "Direita" or modalidade == "Esquerda" then
        local inicioParada = Configuracao.DuracaoLateral - Configuracao.DuracaoDesaceleracaoLateral
        local restante = 1
            - math.clamp((tempo - inicioParada) / Configuracao.DuracaoDesaceleracaoLateral, 0, 1)
        return Configuracao.VelocidadeLateral * restante ^ 2
    end
    if modalidade == "Frente" then
        local transicao = math.clamp(
            (tempo - Configuracao.DuracaoArranqueFrontal) / Configuracao.DuracaoTransicaoFrontal,
            0,
            1
        )
        local mistura = transicao * transicao * (3 - 2 * transicao)
        local velocidade = Configuracao.VelocidadeFrontal
            + (Configuracao.VelocidadeAproximacaoFrontal - Configuracao.VelocidadeFrontal)
                * mistura
        return velocidade
            * RegrasDash.ObterFatorFrenagem(
                tempo - Configuracao.InicioDesaceleracaoFrontal,
                Configuracao.DuracaoDesaceleracaoFrontal
            )
    end
    return RegrasDash.ObterVelocidadeMaxima(modalidade)
end

-- Estimativa documental, nunca utilizada para puxar o personagem ate um destino.
function RegrasDash.ObterDistancia(modalidade: string): number
    if modalidade == "Direita" or modalidade == "Esquerda" then
        return Configuracao.VelocidadeLateral
            * (Configuracao.DuracaoLateral - Configuracao.DuracaoDesaceleracaoLateral * 2 / 3)
    end
    if modalidade == "Frente" then
        return Configuracao.VelocidadeFrontal * Configuracao.DuracaoArranqueFrontal
            + (Configuracao.VelocidadeFrontal + Configuracao.VelocidadeAproximacaoFrontal) * Configuracao.DuracaoTransicaoFrontal / 2
            + Configuracao.VelocidadeAproximacaoFrontal
                * (Configuracao.InicioDesaceleracaoFrontal - Configuracao.DuracaoArranqueFrontal - Configuracao.DuracaoTransicaoFrontal + Configuracao.DuracaoDesaceleracaoFrontal / 2)
    end
    return RegrasDash.ObterVelocidadeMaxima(modalidade) * RegrasDash.ObterDuracao(modalidade)
end

function RegrasDash.SuavizarDirecao(atual: Vector3, desejada: Vector3, intervalo: number): Vector3
    local angulo = math.atan2(atual:Cross(desejada).Y, math.clamp(atual:Dot(desejada), -1, 1))
    local tempo = math.max(0, intervalo)
    local erro = math.abs(angulo)
    -- Integra exatamente a fase limitada e a fase exponencial, inclusive no mesmo quadro.
    local limiar = Configuracao.VelocidadeAngular / Configuracao.RespostaDirecao
    local tempoLimitado =
        math.min(tempo, math.max(0, (erro - limiar) / Configuracao.VelocidadeAngular))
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
        if componente ~= componente or math.abs(componente) > 1e7 then
            return false
        end
    end
    return true
end

-- Limite superior de velocidade por observacao. Colidir ou percorrer menos e valido.
function RegrasDash.ValidarDeslocamento(
    modalidade: string,
    _tempo: number,
    intervalo: number,
    _percorrido: number,
    passo: number,
    velocidadeCaminhada: number?
): boolean
    if passo ~= passo or passo < 0 or intervalo ~= intervalo or intervalo < 0 then
        return false
    end
    local limite = math.max(RegrasDash.ObterVelocidadeMaxima(modalidade), velocidadeCaminhada or 0)
    return passo
        <= limite * (intervalo + Configuracao.ToleranciaReplicacao)
            + Configuracao.MargemNumericaDeslocamento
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

function RegrasDash.PermiteEntradaAtaque(
    acao: any,
    dashOcupado: boolean,
    permiteAtaque: boolean
): boolean
    if acao ~= "Idle" and acao ~= "Attacking" and acao ~= "Dodging" then
        return false
    end
    return not dashOcupado or permiteAtaque
end

function RegrasDash.MantemDash(
    geracaoInicial: number,
    geracaoAtual: number,
    modalidade: string,
    ataqueSobreposto: boolean,
    acao: string
): boolean
    return geracaoAtual == geracaoInicial
        or (
            RegrasDash.PermiteAtaque(modalidade)
            and ataqueSobreposto
            and (acao == "Attacking" or acao == "Dodging")
        )
end

-- O reforco inicial decai de forma simetrica e preserva a distancia total planejada.
function RegrasDash.ObterMultiplicadorVelocidade(
    modalidade: string,
    progresso: number,
    intensidade: number
): number
    if modalidade ~= "Frente" then
        return 1
    end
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
    return modalidade == "Frente"
        or modalidade == "Tras"
        or modalidade == "Direita"
        or modalidade == "Esquerda"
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

function RegrasDash.PermiteEvasivo(modalidade: any): boolean
    return modalidade == "Tras" or modalidade == "Direita" or modalidade == "Esquerda"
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
    return CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(angulo, -limite, limite))
        :VectorToWorldSpace(atual)
end

return RegrasDash

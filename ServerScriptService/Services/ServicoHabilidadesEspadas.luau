--!strict

-- Sessões autoritativas: entrada, captura, carga, recarga e limpeza pertencem ao servidor.

local Jogadores = game:GetService("Players")
local Ciclo = game:GetService("RunService")
local Armazenamento = game:GetService("ReplicatedStorage")
local Colecao = game:GetService("CollectionService")

local Catalogo = require(Armazenamento.Shared.Config.ConfiguracaoHabilidadesEspadas)
local Regras = require(Armazenamento.Shared.Combat.RegrasHabilidadesEspadas)
local RegrasCombate = require(Armazenamento.Shared.Combat.CombatRules)
local RegrasImpacto = require(Armazenamento.Shared.Combat.RegrasImpacto)
local Hitboxes = require(script.Parent.ServicoHitboxes)
local Grupos = require(script.Parent.ServicoGruposColisao)
local Cache = require(Armazenamento.Shared.Utils.CacheAnimacoes)
local ValidarSolicitacao = require(Armazenamento.Shared.Utils.ValidarSolicitacao)
local RegrasDash = require(Armazenamento.Shared.Combat.RegrasDash)

local Servico = {}
local sessoes: { [Player]: any } = {}
local capturas: { [Model]: any } = {}
local recargas: { [Player]: { [string]: number } } = {}
local ultimasSolicitacoes: { [Player]: number } = {}
-- Folga de latência/replicação do avanço simulado pelo cliente.
local TOLERANCIA_LATENCIA = 0.15
local MARGEM_VELOCIDADE = 1.35
local FOLGA_DESLOCAMENTO = 3
local TEMPO_SEGURANCA_AVANCO = 0.35
local TEMPO_MAXIMO_AVANCO = 1.5
local MARGEM_FIM_DISTANCIA = 0.5
local VELOCIDADE_PARADO = 1
local TEMPO_PARADO = 0.12
local proximoIdentificador = 0
local combate: any
local inventario: any
local mundo: any
local remoto: RemoteEvent

local function obterRaiz(modelo: Model): BasePart?
    local raiz = modelo:FindFirstChild("HumanoidRootPart") or modelo.PrimaryPart
    return if raiz and raiz:IsA("BasePart") then raiz else nil
end

local function entidade(modelo: Model): any
    return Jogadores:GetPlayerFromCharacter(modelo) or modelo
end

local function definirAtributo(modelo: Model, nome: string, valor: any)
    modelo:SetAttribute(nome, valor)
    local jogador = Jogadores:GetPlayerFromCharacter(modelo)
    if jogador then
        jogador:SetAttribute(nome, valor)
    end
end

local function emitir(sessao: any, fase: string, dados: any?)
    remoto:FireAllClients("HabilidadeEspada", {
        Personagem = sessao.Personagem,
        Identificador = sessao.Identificador,
        Habilidade = sessao.Habilidade,
        Fase = fase,
        Inicio = workspace:GetServerTimeNow(),
        Dados = dados,
    })
end

local function animar(sessao: any, nome: string, duracao: number?, repetir: boolean?)
    if sessao.Trilha then
        sessao.Trilha:Stop(0.06)
        sessao.Trilha = nil
    end
    local identificador = Catalogo.Animacoes[nome]
    local animador = sessao.Humanoide:FindFirstChildOfClass("Animator")
    if not identificador or not animador then
        return
    end
    local trilha = Cache.Obter(animador, identificador, nome)
    if trilha then
        trilha.Priority = Enum.AnimationPriority.Action4
        trilha.Looped = repetir == true
        trilha:Play(0.06)
        if duracao and trilha.Length > 0 then
            trilha:AdjustSpeed(trilha.Length / duracao)
        end
        sessao.Trilha = trilha
    end
end

local function iniciarRecarga(sessao: any)
    if sessao.RecargaIniciada then
        return
    end
    sessao.RecargaIniciada = true
    local prazo = workspace:GetServerTimeNow() + sessao.Configuracao.Recarga
    recargas[sessao.Jogador] = recargas[sessao.Jogador] or {}
    recargas[sessao.Jogador][sessao.Habilidade] = prazo
    sessao.Jogador:SetAttribute("Recarga" .. sessao.Habilidade, prazo)
end

-- Devoluções de posse de rede em espera, por raiz. Evita que o cliente retome a posição que
-- simulava antes da parada (salto visível): o servidor segura a posse por uma janela curta.
local JANELA_DEVOLUCAO = 0.2
local devolucoes: { [BasePart]: any } = {}

local function restaurarPosse(registro: any)
    if registro.Raiz.Parent then
        pcall(function()
            if registro.Automatica then
                registro.Raiz:SetNetworkOwnershipAuto()
            else
                registro.Raiz:SetNetworkOwner(registro.Proprietario)
            end
        end)
    end
end

local function liberarFisica(registro: any)
    if not registro then
        return
    end
    local raiz: BasePart = registro.Raiz
    if not raiz.Parent then
        return
    end
    pcall(function()
        raiz:SetNetworkOwner(nil)
        local velocidade = raiz.AssemblyLinearVelocity
        raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
    end)
    local pendente = { Registro = registro }
    devolucoes[raiz] = pendente
    task.delay(JANELA_DEVOLUCAO, function()
        -- Cancelada se outra habilidade reassumiu a física nesse intervalo.
        if devolucoes[raiz] ~= pendente then
            return
        end
        devolucoes[raiz] = nil
        restaurarPosse(registro)
    end)
end

local function assumirFisica(raiz: BasePart): any
    local pendente = devolucoes[raiz]
    if pendente then
        -- Reaproveita o registro original: o estado atual (dono nil) não é o de origem.
        devolucoes[raiz] = nil
        pcall(function()
            raiz:SetNetworkOwner(nil)
        end)
        return pendente.Registro
    end
    local registro = { Raiz = raiz, Automatica = true, Proprietario = nil }
    pcall(function()
        registro.Automatica = raiz:GetNetworkOwnershipAuto()
        registro.Proprietario = raiz:GetNetworkOwner()
        raiz:SetNetworkOwner(nil)
    end)
    return registro
end

local function pararAvanco(sessao: any)
    if sessao.Deslocamento then
        sessao.Deslocamento:Disconnect()
        sessao.Deslocamento = nil
    end
    if sessao.Hitbox then
        sessao.Hitbox.Encerrar()
        sessao.Hitbox = nil
    end
    if sessao.GrupoAvanco then
        sessao.GrupoAvanco = nil
        Grupos.Restaurar(sessao.Personagem)
    end
    -- O atacante é simulado pelo cliente dono: o servidor não mexe na posse nem na velocidade.
end

local function liberarCaptura(sessao: any)
    local alvo = sessao.Alvo
    if not alvo or capturas[alvo] ~= sessao then
        return
    end
    capturas[alvo] = nil
    definirAtributo(alvo, "CapturadoHabilidade", false)
    combate:FinalizarRestricaoHabilidade(alvo)
    liberarFisica(sessao.FisicaAlvo)
    sessao.Alvo = nil
end

function Servico.Encerrar(jogador: Player, interrompido: boolean?)
    local sessao = sessoes[jogador]
    if not sessao then
        return
    end
    sessoes[jogador] = nil
    iniciarRecarga(sessao)
    pararAvanco(sessao)
    liberarCaptura(sessao)
    for _, conexao in sessao.Conexoes do
        conexao:Disconnect()
    end
    if sessao.Trilha then
        sessao.Trilha:Stop(0.08)
    end
    sessao.Humanoide.AutoRotate = sessao.RotacaoAnterior
    definirAtributo(sessao.Personagem, "HabilidadeEspadaAtiva", nil)
    definirAtributo(sessao.Personagem, "FaseHabilidadeEspada", nil)
    jogador:SetAttribute("InicioCargaCorteRapido", nil)
    combate:ConcluirHabilidade(jogador, if not interrompido then sessao.Combo else nil)
    emitir(sessao, "Encerrar")
end

local function vigente(sessao: any): boolean
    return sessoes[sessao.Jogador] == sessao
        and sessao.Jogador.Character == sessao.Personagem
        and sessao.Personagem:IsDescendantOf(workspace)
        and sessao.Humanoide.Health > 0
        and (sessao.Ferramenta.Parent == sessao.Personagem or sessao.Bloqueado == true)
end

local function fase(sessao: any, nome: string, dados: any?)
    sessao.Fase = nome
    definirAtributo(sessao.Personagem, "FaseHabilidadeEspada", nome)
    emitir(sessao, nome, dados)
end

local function recuperar(sessao: any, duracao: number, bloqueado: boolean?)
    pararAvanco(sessao)
    fase(sessao, "Recuperacao")
    if bloqueado then
        sessao.Bloqueado = true
        animar(sessao, "RecuperacaoOnda", duracao)
    end
    task.delay(duracao, function()
        if vigente(sessao) then
            Servico.Encerrar(sessao.Jogador)
        end
    end)
end

local function alvoValido(
    sessao: any,
    alvo: Model,
    permitirRagdoll: boolean?,
    pontoOrigem: Vector3?
): boolean
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local raiz = obterRaiz(alvo)
    local jogador = Jogadores:GetPlayerFromCharacter(alvo)
    if alvo == sessao.Personagem or not humanoide or humanoide.Health <= 0 or not raiz then
        return false
    end
    if alvo:FindFirstChildOfClass("ForceField") then
        return false
    end
    if
        not jogador
        and not Colecao:HasTag(alvo, "Enemy")
        and not combate:EhBonecoRegistrado(alvo)
    then
        return false
    end
    if
        not combate:EhBonecoRegistrado(alvo)
        and (mundo:EstaEmZonaSegura(alvo) or mundo:EstaEmZonaSegura(sessao.Personagem))
    then
        return false
    end
    local ragdoll = alvo:GetAttribute("Ragdoll") == true
        or entidade(alvo):GetAttribute("Ragdoll") == true
    if
        not Regras.PodeAtingir(
            ragdoll,
            if permitirRagdoll then "CorteVendaval" else sessao.Habilidade
        )
    then
        return false
    end
    return combate:PodeReceberHabilidade(alvo, sessao.Jogador)
        and combate:TemVisaoHabilidade(sessao.Personagem, alvo, pontoOrigem or sessao.Raiz.Position)
end

local function bloqueando(alvo: Model, origem: Vector3): boolean
    local raiz = obterRaiz(alvo)
    return raiz ~= nil
        and entidade(alvo):GetAttribute("Bloqueando") == true
        and RegrasImpacto.Bloqueia(raiz.CFrame.LookVector, raiz.Position, origem)
end

local function causarDano(sessao: any, alvo: Model, dano: number, extras: any?): boolean
    if
        not (extras and extras.ignoraBloqueio)
        and bloqueando(
            alvo,
            if extras and extras.OrigemHabilidade
                then extras.OrigemHabilidade
                else sessao.Raiz.Position
        )
    then
        remoto:FireAllClients("EfeitoCombate", "Bloqueio", alvo, nil, workspace:GetServerTimeNow())
        return false
    end
    local impacto = {
        Dano = dano,
        Alcance = 90,
        Basico = false,
        Habilidade = sessao.Habilidade,
        SemReacaoLeve = true,
    }
    for nome, valor in extras or {} do
        impacto[nome] = valor
    end
    return combate:ResolverImpacto(sessao.Personagem, alvo, impacto)
end

local function personagens(): { Instance }
    local lista: { Instance } = {}
    for _, jogador in Jogadores:GetPlayers() do
        if jogador.Character then
            table.insert(lista, jogador.Character)
        end
    end
    for _, modelo in Colecao:GetTagged("Enemy") do
        table.insert(lista, modelo)
    end
    for _, modelo in combate:ObterBonecosRegistrados() do
        table.insert(lista, modelo)
    end
    return lista
end

local function capturar(sessao: any, alvo: Model): boolean
    if not alvoValido(sessao, alvo) or capturas[alvo] or alvo:GetAttribute("AgarradoElemental") then
        return false
    end
    if bloqueando(alvo, sessao.Raiz.Position) then
        recuperar(sessao, sessao.Configuracao.RecuperacaoBloqueio, true)
        return true
    end
    pararAvanco(sessao)
    combate:PrepararRestricaoHabilidade(alvo)
    sessao.Alvo = alvo
    capturas[alvo] = sessao
    definirAtributo(alvo, "CapturadoHabilidade", true)
    local raizAlvo = obterRaiz(alvo) :: BasePart
    sessao.FisicaAlvo = assumirFisica(raizAlvo)
    -- Puxa o alvo para a frente do atacante, limitado por paredes do mapa.
    local destino = Regras.DestinoCaptura(
        sessao.Raiz.CFrame,
        raizAlvo.Position,
        sessao.Configuracao.DistanciaCaptura
    )
    local inicioRaio = Vector3.new(
        sessao.Raiz.Position.X,
        destino.Position.Y,
        sessao.Raiz.Position.Z
    )
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = personagens()
    parametros.RespectCanCollide = true
    local trecho = destino.Position - inicioRaio
    local parede = workspace:Raycast(inicioRaio, trecho, parametros)
    if parede then
        local recuo = math.max(0, parede.Distance - 0.5)
        local ponto = inicioRaio + trecho.Unit * recuo
        destino = CFrame.lookAt(ponto, ponto - destino.LookVector)
    end
    sessao.DestinoCaptura = destino
    sessao.OrigemPuxao = raizAlvo.CFrame
    sessao.InicioPuxao = os.clock()
    fase(sessao, "Sequencia")
    animar(
        sessao,
        "SequenciaOnda",
        sessao.Configuracao.Cortes * sessao.Configuracao.IntervaloCortes
    )
    for indice = 1, sessao.Configuracao.Cortes do
        task.delay(indice * sessao.Configuracao.IntervaloCortes, function()
            if not vigente(sessao) or capturas[alvo] ~= sessao then
                return
            end
            local humanoide = alvo:FindFirstChildOfClass("Humanoid")
            if not humanoide or humanoide.Health <= 0 or alvo:GetAttribute("Ragdoll") then
                Servico.Encerrar(sessao.Jogador, true)
                return
            end
            if
                not causarDano(sessao, alvo, sessao.Configuracao.Dano, { ignoraBloqueio = true })
            then
                Servico.Encerrar(sessao.Jogador, true)
                return
            end
            emitir(sessao, "Corte", { Alvo = alvo, Indice = indice })
            if indice == sessao.Configuracao.Cortes then
                liberarCaptura(sessao)
                if humanoide.Health > 0 then
                    combate:AtordoarAlvoHabilidade(alvo, sessao.Configuracao.DuracaoStun)
                end
                Servico.Encerrar(sessao.Jogador)
            end
        end)
    end
    return true
end

local function avancar(sessao: any, direcao: Vector3)
    local configuracao = sessao.Configuracao
    sessao.Humanoide.AutoRotate = false
    -- O cliente dono simula o avanço; o servidor só garante a posse e valida o resultado.
    if sessao.Raiz:GetNetworkOwner() ~= sessao.Jogador then
        pcall(function()
            sessao.Raiz:SetNetworkOwner(sessao.Jogador)
        end)
    end
    fase(sessao, "Avanco", {
        Direcao = direcao,
        Distancia = configuracao.Distancia,
        Duracao = configuracao.DuracaoAvanco,
        PerfilDash = configuracao.PerfilDash,
    })
    if configuracao.GrupoColisaoAvanco then
        sessao.GrupoAvanco = true
        Grupos.AplicarAvanco(sessao.Personagem, configuracao.GrupoColisaoAvanco)
    end
    animar(
        sessao,
        if sessao.Habilidade == "OndaCortes" then "AvancoOnda" else "DisparoRapido",
        configuracao.DuracaoAvanco + (configuracao.Recuperacao or 0)
    )
    local inicio = os.clock()
    local origem = sessao.Raiz.Position
    local anterior = origem
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = personagens()
    parametros.RespectCanCollide = true
    local function obterVelocidade(tempo: number): number
        return if configuracao.PerfilDash
            then RegrasDash.ObterVelocidade(configuracao.PerfilDash, tempo)
            else configuracao.Distancia / configuracao.DuracaoAvanco
    end
    local velocidadeMaxima = 0
    for passo = 0, 20 do
        velocidadeMaxima = math.max(
            velocidadeMaxima,
            obterVelocidade(configuracao.DuracaoAvanco * passo / 20)
        )
    end
    local ultimaObservacao = inicio
    local horizontal = Vector3.new(1, 0, 1)
    -- Fim por deslocamento/velocidade; o tempo é só rede de segurança e cresce com o ping.
    local limiteTempo = math.min(
        configuracao.DuracaoAvanco
            + TEMPO_SEGURANCA_AVANCO
            + 2 * sessao.Jogador:GetNetworkPing(),
        TEMPO_MAXIMO_AVANCO
    )
    local inicioParada: number? = nil
    sessao.Deslocamento = Ciclo.Heartbeat:Connect(function(intervalo)
        if not vigente(sessao) or sessao.Fase ~= "Avanco" then
            return
        end
        local posicao = sessao.Raiz.Position
        local agora = os.clock()
        local tempo = agora - inicio
        local passoHorizontal = ((posicao - anterior) * horizontal).Magnitude
        local percorrido = ((posicao - origem) * horizontal).Magnitude
        if
            not RegrasDash.PosicaoValida(posicao)
            or passoHorizontal
                > velocidadeMaxima * MARGEM_VELOCIDADE * (agora - ultimaObservacao + TOLERANCIA_LATENCIA)
                    + FOLGA_DESLOCAMENTO
            or percorrido > configuracao.Distancia + FOLGA_DESLOCAMENTO
        then
            local raiz = sessao.Raiz
            local jogador = sessao.Jogador
            pcall(function()
                raiz:SetNetworkOwner(nil)
            end)
            raiz.AssemblyLinearVelocity = Vector3.new(0, raiz.AssemblyLinearVelocity.Y, 0)
            Servico.Encerrar(jogador, true)
            task.delay(0.2, function()
                if raiz.Parent and not sessoes[jogador] then
                    pcall(function()
                        raiz:SetNetworkOwnershipAuto()
                    end)
                end
            end)
            return
        end
        if passoHorizontal > 0.001 then
            ultimaObservacao = agora
        end
        -- Consulta o trecho fisico completo antes de encerrar a fase ou destruir a hitbox.
        if sessao.Hitbox and sessao.Hitbox.Consultar then
            sessao.Hitbox.Consultar()
        end
        if not vigente(sessao) or sessao.Fase ~= "Avanco" then
            return
        end
        local velocidade = obterVelocidade(tempo)
        local deslocamento = posicao - anterior
        anterior = posicao
        local quadroColisao, tamanhoColisao = RegrasDash.ObterVolumeColisao(
            CFrame.lookAt(posicao - deslocamento, posicao - deslocamento + direcao)
        )
        local contato = workspace:Blockcast(
            quadroColisao,
            tamanhoColisao,
            deslocamento + direcao * velocidade * intervalo,
            parametros
        )
        -- Parado: o movimento já começou e a velocidade horizontal replicada zerou.
        local parado = false
        if percorrido > 1 then
            local velocidadeReplicada =
                (sessao.Raiz.AssemblyLinearVelocity * horizontal).Magnitude
            if velocidadeReplicada < VELOCIDADE_PARADO then
                inicioParada = inicioParada or agora
                parado = agora - (inicioParada :: number) >= TEMPO_PARADO
            else
                inicioParada = nil
            end
        end
        if
            (
                contato
                and RegrasDash.ContatoBloqueiaDash(contato.Normal, sessao.Humanoide.MaxSlopeAngle)
            )
            or tempo >= limiteTempo
            or percorrido >= configuracao.Distancia - MARGEM_FIM_DISTANCIA
            or parado
        then
            -- Varredura do trecho final (posição atual) antes de encerrar o avanço.
            if sessao.Hitbox and sessao.Hitbox.Consultar then
                sessao.Hitbox.Consultar()
            end
            if vigente(sessao) and sessao.Fase == "Avanco" then
                recuperar(sessao, configuracao.RecuperacaoErro or configuracao.Recuperacao)
            end
            return
        end
    end)
    local anteriorConsulta = origem
    sessao.Hitbox = Hitboxes.Iniciar(sessao.Personagem, {
        Tamanho = configuracao.TamanhoHitbox or Vector3.new(4.962646, 5.5, 3.674789),
        Deslocamento = CFrame.new(0, 0, configuracao.DeslocamentoHitbox or -2),
        Duracao = limiteTempo + 0.05,
        OrdenarPorDistancia = true,
        ObterQuadros = function()
            local atual = sessao.Raiz.Position
            local quadros = Regras.QuadrosAvanco(anteriorConsulta, atual, direcao)
            anteriorConsulta = atual
            return quadros
        end,
        ObterFrente = function()
            return direcao
        end,
    }, function()
        return vigente(sessao) and sessao.Fase == "Avanco"
    end, function(alvo)
        if not alvoValido(sessao, alvo) then
            return false
        end
        if sessao.Habilidade == "OndaCortes" then
            -- Um erro na captura não pode deixar atacante e alvo presos: encerra e libera tudo.
            local ok, resultado = pcall(capturar, sessao, alvo)
            if not ok then
                warn("[HabilidadesEspadas] Falha ao capturar: " .. tostring(resultado))
                Servico.Encerrar(sessao.Jogador, true)
                return false
            end
            return resultado
        end
        local maxima = sessao.Carga >= 1
        if
            causarDano(
                sessao,
                alvo,
                Regras.DanoCarregado(sessao.Carga, configuracao.DanoMinimo, configuracao.DanoMaximo),
                {
                    ignoraBloqueio = maxima,
                    QuebraBloqueio = maxima,
                }
            )
        then
            combate:AtordoarAlvoHabilidade(alvo, configuracao.DuracaoStun)
            return true
        end
        return false
    end)
    -- A solda da hitbox recalcula a posse de rede: reafirma o jogador como dono uma única vez.
    if sessao.Raiz.Parent and sessao.Raiz:GetNetworkOwner() ~= sessao.Jogador then
        pcall(function()
            sessao.Raiz:SetNetworkOwner(sessao.Jogador)
        end)
    end
    -- A consulta inicial pode capturar imediatamente, antes de Iniciar devolver o registro.
    if sessao.Fase ~= "Avanco" then
        pararAvanco(sessao)
    end
end

local function lancarVendaval(sessao: any, direcao: Vector3)
    local configuracao = sessao.Configuracao
    local inicio = os.clock()
    local origem = sessao.Raiz.Position + direcao * 2
    local posicao = origem
    local atingidos: { [Model]: boolean } = {}
    local filtro = personagens()
    local paredes = RaycastParams.new()
    paredes.FilterType = Enum.RaycastFilterType.Exclude
    paredes.FilterDescendantsInstances = filtro
    paredes.RespectCanCollide = true
    local consulta = OverlapParams.new()
    consulta.FilterType = Enum.RaycastFilterType.Include
    consulta.FilterDescendantsInstances = filtro
    emitir(sessao, "Vendaval", { Origem = origem, Direcao = direcao })
    local conexao: RBXScriptConnection
    conexao = Ciclo.Heartbeat:Connect(function()
        local distancia =
            math.min(configuracao.Alcance, (os.clock() - inicio) * configuracao.Velocidade)
        if not sessao.Personagem.Parent then
            conexao:Disconnect()
            return
        end
        local destino = origem + direcao * distancia
        local trecho = destino - posicao
        local contato = if trecho.Magnitude > 0
            then workspace:Blockcast(
                CFrame.lookAt(posicao, posicao + direcao),
                configuracao.Tamanho,
                trecho,
                paredes
            )
            else nil
        if contato then
            destino = posicao + trecho.Unit * contato.Distance
        end
        local passos = math.max(1, math.ceil((destino - posicao).Magnitude / 0.5))
        for indice = 1, passos do
            local ponto = posicao:Lerp(destino, indice / passos)
            for _, parte in
                workspace:GetPartBoundsInBox(
                    CFrame.lookAt(ponto, ponto + direcao),
                    configuracao.Tamanho,
                    consulta
                )
            do
                local ancestral: Instance? = parte.Parent
                while
                    ancestral
                    and not (ancestral:IsA("Model") and ancestral:FindFirstChildOfClass("Humanoid"))
                do
                    ancestral = ancestral.Parent
                end
                local alvo = if ancestral and ancestral:IsA("Model") then ancestral else nil
                if alvo and not atingidos[alvo] and alvoValido(sessao, alvo, true, ponto) then
                    atingidos[alvo] = true
                    Servico.Interromper(alvo)
                    causarDano(sessao, alvo, configuracao.Dano, {
                        ataqueRagdoll = true,
                        InterrupcaoForte = true,
                        OrigemHabilidade = ponto,
                        Finalizador = true,
                        Variante = "Normal",
                        SemReacaoLeve = false,
                    })
                end
            end
        end
        posicao = destino
        if contato or distancia >= configuracao.Alcance then
            conexao:Disconnect()
            emitir(sessao, "FimVendaval")
        end
    end)
end

function Servico.Solicitar(
    jogador: Player,
    habilidade: any,
    acao: any,
    direcao: any,
    solicitacao: any
)
    if not ValidarSolicitacao.ehNova(solicitacao, ultimasSolicitacoes[jogador]) then
        return
    end
    ultimasSolicitacoes[jogador] = solicitacao
    local sessao = sessoes[jogador]
    if acao == "Cancelar" then
        if sessao and sessao.Habilidade == "CorteRapido" and sessao.Fase == "Carga" then
            Servico.Encerrar(jogador, true)
        end
        return
    end
    if not RegrasCombate.direcaoEhFinita(direcao) then
        return
    end
    if acao == "Mirar" then
        if
            sessao
            and vigente(sessao)
            and sessao.Fase == "Carga"
            and os.clock() - (sessao.UltimaMira or 0) >= 0.05
        then
            local horizontal = direcao * Vector3.new(1, 0, 1)
            if horizontal.Magnitude > 0.001 then
                sessao.UltimaMira = os.clock()
                -- Só registra a mira validada; o cliente gira o próprio personagem.
                sessao.DirecaoMira = horizontal.Unit
            end
        end
        return
    end
    if acao == "Soltar" then
        if not sessao or sessao.Habilidade ~= "CorteRapido" or sessao.Fase ~= "Carga" then
            return
        end
        if not vigente(sessao) then
            Servico.Encerrar(jogador, true)
            return
        end
        local horizontal = direcao * Vector3.new(1, 0, 1)
        if horizontal.Magnitude < 0.001 then
            return
        end
        sessao.Carga = Regras.ProgressoCarga(
            workspace:GetServerTimeNow(),
            sessao.Inicio,
            sessao.Configuracao.TempoCarga
        )
        iniciarRecarga(sessao)
        jogador:SetAttribute("InicioCargaCorteRapido", nil)
        avancar(sessao, horizontal.Unit)
        return
    end
    local configuracao = Catalogo.StarterSword[habilidade]
    local pode, personagem, raiz = combate:PodeAgir(jogador)
    local ferramenta = inventario:ObterArmaEquipada(jogador)
    local definicao = inventario:ObterDefinicaoArmaEquipada(jogador)
    local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
    local estado = combate:ObterEstadoHabilidade(jogador)
    if
        acao ~= "Ativar"
        or not configuracao
        or sessao
        or not pode
        or not raiz
        or not humanoide
        or not ferramenta
        or not definicao
        or definicao.Id ~= "StarterSword"
        or humanoide.FloorMaterial == Enum.Material.Air
        or humanoide.Sit
        or humanoide.PlatformStand
        or estado.ActionEndsAt > os.clock()
        or jogador:GetAttribute("AgarradoElemental")
        or ((recargas[jogador] or {})[habilidade] or 0) > workspace:GetServerTimeNow()
    then
        return
    end
    local horizontal = direcao * Vector3.new(1, 0, 1)
    if horizontal.Magnitude < 0.001 then
        return
    end
    proximoIdentificador += 1
    sessao = {
        Jogador = jogador,
        Personagem = personagem,
        Raiz = raiz,
        Humanoide = humanoide,
        Ferramenta = ferramenta,
        Configuracao = configuracao,
        Habilidade = habilidade,
        Identificador = proximoIdentificador,
        Inicio = workspace:GetServerTimeNow(),
        Conexoes = {},
        RotacaoAnterior = humanoide.AutoRotate,
        Combo = if habilidade == "OndaCortes"
            then Regras.GuardarCombo(estado.ComboStage, estado.ComboExpiresAt, os.clock())
            else nil,
    }
    combate:IniciarHabilidade(jogador)
    sessoes[jogador] = sessao
    definirAtributo(personagem, "HabilidadeEspadaAtiva", habilidade)
    combate:AtualizarMovimento(jogador)
    table.insert(
        sessao.Conexoes,
        humanoide.Died:Connect(function()
            Servico.Encerrar(jogador, true)
        end)
    )
    local vidaAnterior = humanoide.Health
    table.insert(
        sessao.Conexoes,
        humanoide.HealthChanged:Connect(function(vida)
            if vida < vidaAnterior and sessao.Fase == "Carga" then
                Servico.Encerrar(jogador, true)
            end
            vidaAnterior = vida
        end)
    )
    table.insert(
        sessao.Conexoes,
        ferramenta.AncestryChanged:Connect(function()
            if ferramenta.Parent ~= personagem and not sessao.Bloqueado then
                Servico.Encerrar(jogador, true)
            end
        end)
    )
    table.insert(
        sessao.Conexoes,
        jogador.CharacterRemoving:Connect(function(removido)
            if removido == personagem then
                Servico.Encerrar(jogador, true)
            end
        end)
    )
    table.insert(
        sessao.Conexoes,
        Ciclo.Heartbeat:Connect(function()
            if not vigente(sessao) then
                Servico.Encerrar(jogador, true)
                return
            end
            if sessao.Alvo then
                local alvo = sessao.Alvo
                local vida = alvo:FindFirstChildOfClass("Humanoid")
                local raizAlvo = obterRaiz(alvo)
                if not alvo.Parent or not vida or vida.Health <= 0 or not raizAlvo then
                    Servico.Encerrar(jogador, true)
                    return
                end
                raizAlvo.AssemblyLinearVelocity = Vector3.zero
                sessao.Raiz.AssemblyLinearVelocity = Vector3.zero
                if sessao.DestinoCaptura then
                    local duracao = math.max(sessao.Configuracao.DuracaoPuxao, 0.001)
                    local alfa = math.clamp((os.clock() - sessao.InicioPuxao) / duracao, 0, 1)
                    raizAlvo.CFrame = sessao.OrigemPuxao:Lerp(sessao.DestinoCaptura, alfa)
                end
            end
        end)
    )
    if habilidade == "CorteRapido" then
        fase(sessao, "Carga")
        humanoide.AutoRotate = true
        jogador:SetAttribute("InicioCargaCorteRapido", sessao.Inicio)
        animar(sessao, "PreparacaoRapida", nil, true)
    elseif habilidade == "OndaCortes" then
        iniciarRecarga(sessao)
        avancar(sessao, horizontal.Unit)
    else
        iniciarRecarga(sessao)
        humanoide.AutoRotate = false
        raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + horizontal.Unit)
        fase(sessao, "Preparacao")
        animar(sessao, "CorteVendaval", configuracao.Preparacao + configuracao.Recuperacao)
        task.delay(configuracao.Preparacao, function()
            if vigente(sessao) then
                -- Só a direção horizontal: a onda segue reta no plano, sem subir nem descer com a câmera.
                lancarVendaval(sessao, horizontal.Unit)
                recuperar(sessao, configuracao.Recuperacao)
            end
        end)
    end
end

function Servico.ResisteInterrupcao(modelo: Model): boolean
    local jogador = Jogadores:GetPlayerFromCharacter(modelo)
    local sessao = jogador and sessoes[jogador]
    return sessao ~= nil and sessao.Habilidade == "OndaCortes" and sessao.Fase == "Sequencia"
end

function Servico.AoReceberDano(modelo: Model, impacto: any)
    local jogador = Jogadores:GetPlayerFromCharacter(modelo)
    local sessao = jogador and sessoes[jogador]
    if
        sessao
        and not (Servico.ResisteInterrupcao(modelo) and not Regras.InterrompeSequencia(impacto))
    then
        Servico.Encerrar(jogador :: Player, true)
    end
    local captura = capturas[modelo]
    if captura and Regras.InterrompeSequencia(impacto) then
        Servico.Encerrar(captura.Jogador, true)
    end
end

function Servico.Interromper(modelo: Model)
    local jogador = Jogadores:GetPlayerFromCharacter(modelo)
    if jogador then
        Servico.Encerrar(jogador, true)
    end
    local captura = capturas[modelo]
    if captura then
        Servico.Encerrar(captura.Jogador, true)
    end
end

function Servico.Inicializar(
    servicoCombate: any,
    servicoInventario: any,
    servicoMundo: any,
    evento: RemoteEvent
)
    combate = servicoCombate
    inventario = servicoInventario
    mundo = servicoMundo
    remoto = evento
    Jogadores.PlayerRemoving:Connect(function(jogador)
        Servico.Encerrar(jogador, true)
        recargas[jogador] = nil
        ultimasSolicitacoes[jogador] = nil
    end)
end

return Servico

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Conteudo = game:GetService("ContentProvider")
local Ciclo = game:GetService("RunService")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Catalogo = require(Armazenamento.Shared.Config.CatalogoElemental)
local Regras = require(Armazenamento.Shared.Combat.RegrasElemental)
local ConfiguracaoAprendizado = require(script.Parent.ConfiguracaoAprendizadoElemental)
local Aprendizado = require(script.Parent.AprendizadoElemental)
local Observador = require(script.Parent.ObservadorJogadorElemental)
local Estrategias = require(script.Parent.EstrategiasElemental)
local Diagnostico = require(script.Parent.DiagnosticoAprendizadoElemental)
local Movimento = require(script.Parent.MovimentacaoCriatura)
local Executor = require(script.Parent.ExecutorAcoesCriatura)
local Parry = require(script.Parent.ServicoParry)
local Posse = require(script.Parent.ServicoPosseElemental)
local ConfiguracaoImpactos = require(Armazenamento.Shared.Config.ConfiguracaoImpactos)

local Cerebro = {}
Cerebro.__index = Cerebro

function Cerebro.Novo(estado: any, dependencias: any): any
    local instancia = setmetatable({
        EstadoEncontro = estado,
        Modelo = estado.Model,
        Definicao = estado.Definition,
        Animador = estado.Animator,
        Dependencias = dependencias,
        Estado = "Entrada",
        Agressividade = 0,
        Recompensa = 0,
        AtualizacaoRecompensa = (dependencias.Relogio or os.clock)(),
        ProximoCombo = 0,
        ProximoDash = 0,
        ProximasPosImagens = 0,
        ProximoSaltoImpacto = 0,
        ProximoAgarrar = 0,
        ProximaDecisao = 0,
        AtordoadoAte = 0,
        ImuneStunBasicoAte = 0,
        EmRagdoll = false,
        LadoReacao = "Direita",
        Encerrado = false,
        Sorteio = dependencias.Sorteio or Random.new(),
        Relogio = dependencias.Relogio or os.clock,
        Escala = (estado.Model:GetAttribute("EscalaAutoria") or 1)
            * (estado.Model:GetAttribute("EscalaCombate") or 1),
        EscalaCombate = estado.Model:GetAttribute("EscalaCombate") or 1,
        Trajetorias = Catalogo.Trajetorias,
    }, Cerebro)
    instancia.Movimento = Movimento.Novo(estado.Model, estado.RoomBounds)
    instancia.Executor = Executor.Novo(instancia)
    instancia.Aprendiz = Aprendizado.Novo(ConfiguracaoAprendizado, instancia.Sorteio)
    instancia.Observador = Observador.Novo(ConfiguracaoAprendizado)
    instancia.Estrategias =
        Estrategias.Novo(instancia.Aprendiz, ConfiguracaoAprendizado, instancia.Relogio)
    instancia.EventosResultados = {}
    instancia.OrdemResultados = {}
    instancia.Diagnostico = Diagnostico.Novo(
        if dependencias.EhStudio ~= nil then dependencias.EhStudio else Ciclo:IsStudio(),
        instancia.Relogio,
        dependencias.Agendar or task.delay,
        ConfiguracaoAprendizado.IntervaloDiagnostico
    )
    estado.Model:SetAttribute("IAElemental", true)
    return instancia
end

function Cerebro:EstaVivo(): boolean
    local humanoide = self.Modelo:FindFirstChildOfClass("Humanoid")
    return not self.Encerrado
        and self.EstadoEncontro.Alive
        and self.Modelo.Parent ~= nil
        and humanoide ~= nil
        and humanoide.Health > 0
end

function Cerebro:Apresentar(
    tipo: string,
    mao: string,
    duracao: number,
    golpe: string?,
    identificador: number?,
    instante: number?,
    posicao: Vector3?
)
    self.Dependencias.Remoto:FireAllClients(
        "EfeitoElemental",
        tipo,
        self.Modelo,
        mao,
        instante or Mundo:GetServerTimeNow(),
        duracao,
        golpe,
        identificador,
        posicao
    )
end

-- Emite o plano a todos os clientes e entrega a simulação ao ocupante (ou ao servidor).
function Cerebro:ExecutarPlano(plano: any)
    self.Dependencias.Remoto:FireAllClients("MovimentoElemental", self.Modelo, plano)
    Posse.Iniciar(self, plano)
end

-- Cancela o plano ativo (se houver): emite "Parar" na posição atual e devolve a posse ao servidor.
function Cerebro:PararMovimento()
    local ativo = Posse.ObterPlano(self.Modelo)
    if not ativo then
        return
    end
    -- Plano já cumprido: confere o fim (alinha só se passar da tolerância). Cancelado no meio:
    -- apenas devolve a posse e fixa a posição atual.
    Posse.Encerrar(self.Modelo, Mundo:GetServerTimeNow() >= ativo.Instante + ativo.Duracao)
    local plano = self.Movimento:Planejar("Parar")
    self.Dependencias.Remoto:FireAllClients("MovimentoElemental", self.Modelo, plano)
end

-- Janela em que M1 comuns não reaplicam stun (após sair de stun ou ragdoll).
function Cerebro:IniciarImunidadeStunBasico()
    self.ImuneStunBasicoAte = self.Relogio() + ConfiguracaoImpactos.ImunidadeStunBasico
    self.Modelo:SetAttribute("ImuneStunBasicoAte", self.ImuneStunBasicoAte)
end

function Cerebro:RegistrarResultado(
    resultado: any,
    alvo: Model,
    identificadorGolpe: string?,
    identificadorEstrategia: number?
)
    if self.Encerrado or self.TerminalAprendizado or alvo ~= self.AlvoAprendizado then
        return
    end
    local ativa = self.Estrategias.Ativa
    if
        identificadorEstrategia and (not ativa or ativa.Identificador ~= identificadorEstrategia)
    then
        return
    end
    if resultado.Resultado == "Rejeitado" then
        return
    end
    if identificadorGolpe then
        if self.EventosResultados[identificadorGolpe] then
            return
        end
        self.EventosResultados[identificadorGolpe] = true
        table.insert(self.OrdemResultados, identificadorGolpe)
        if #self.OrdemResultados > 64 then
            self.EventosResultados[table.remove(self.OrdemResultados, 1)] = nil
        end
    end
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local recompensa = 0
    if resultado.Resultado == "Acerto" and humanoide then
        recompensa = ConfiguracaoAprendizado.Recompensas.DanoCausado
            * resultado.Dano
            / math.max(1, humanoide.MaxHealth)
        self.Recompensa += Configuracao.Recompensas.DanoCausado * resultado.Dano / math.max(
            1,
            humanoide.MaxHealth
        )
    elseif resultado.Resultado == "Parry" then
        recompensa = ConfiguracaoAprendizado.Recompensas.Parry
        self.Observador:RegistrarParry(self.Relogio())
        self.Recompensa += Configuracao.Recompensas.Parry
    elseif resultado.Resultado == "Bloqueio" then
        recompensa = ConfiguracaoAprendizado.Recompensas.Bloqueio
        self.Recompensa += Configuracao.Recompensas.Bloqueio
    elseif resultado.Resultado == "Erro" then
        self.Recompensa += Configuracao.Recompensas.Erro
    end
    if resultado.Resultado == "Erro" or resultado.Resultado == "Esquiva" then
        recompensa = ConfiguracaoAprendizado.Recompensas.Erro
    end
    if not self.TerminalAprendizado then
        self.Estrategias:Recompensar(recompensa, identificadorEstrategia)
        if resultado.Resultado == "Acerto" and humanoide and humanoide.Health <= 0 then
            self:FinalizarAprendizado("Vitoria")
        end
    end
end

-- Died pode acontecer dentro de TakeDamage: o fechamento aguarda o dano efetivo.
function Cerebro:PrepararDano()
    self.RecebendoDano = true
end

function Cerebro:ReceberDano(dano: number, impacto: any?)
    self.RecebendoDano = false
    local humanoide = self.Modelo:FindFirstChildOfClass("Humanoid")
    local fracao = math.max(0, dano) / math.max(1, if humanoide then humanoide.MaxHealth else 1)
    self.Recompensa += Configuracao.Recompensas.DanoRecebido * fracao
    if not self.TerminalAprendizado then
        self.Estrategias:Recompensar(ConfiguracaoAprendizado.Recompensas.DanoRecebido * fracao)
    end
    if self.MotivoEncerramentoPendente then
        self:Destruir(self.MotivoEncerramentoPendente)
        return
    end
    if humanoide and humanoide.Health <= 0 then
        self:Destruir("Derrota")
        return
    end
    if dano <= 0 then
        return
    end
    local forte = impacto ~= nil and impacto.ReacaoForte == true
    if not self:EstaVivo() then
        return
    end
    -- Alterna o lado a cada golpe leve para hits seguidos não reiniciarem a mesma pose.
    local lado = self.LadoReacao
    if not forte then
        lado = if self.LadoReacao == "Esquerda" then "Direita" else "Esquerda"
        self.LadoReacao = lado
    end
    -- Ataques especiais (SemReacaoLeve): a habilidade controla posição e interrupção,
    -- então não há recuo nem stun aqui, mas a reação visual sempre toca.
    if impacto and impacto.SemReacaoLeve then
        self.Executor:ReagirGolpeHabilidade(lado)
        return
    end
    -- Durante o combo, ou dentro da janela de imunidade a M1 comum, só há reação visual:
    -- sem stun, sem mover e sem cancelar a ação em curso.
    -- Padrão do projeto: Basico ausente = M1 comum; só habilidades marcam Basico = false.
    local basicoImune = impacto ~= nil
        and impacto.Basico ~= false
        and self.Relogio() < (self.ImuneStunBasicoAte or 0)
    if not forte and (self.Modelo:GetAttribute("ComboAtivo") or basicoImune) then
        self.Executor:ReagirGolpeSobreposto(lado)
        return
    end
    if self.ContextoAtual and not self.TerminalAprendizado then
        local contexto = table.clone(self.ContextoAtual)
        contexto.Acoes = {}
        self.Estrategias:Finalizar(contexto, false, "Atordoado")
    end
    if self.ReacaoForteAtiva and self.Executor.Ativo then
        self.AtordoadoAte = math.max(self.AtordoadoAte, self.Relogio() + Configuracao.DuracaoStun)
        self.Modelo:SetAttribute("AtordoadoAte", self.AtordoadoAte)
        return
    end
    self.Executor:ReagirGolpe(forte, if impacto then impacto.Direction else nil, lado)
end

function Cerebro:SuspenderHabilidade()
    -- Preserva a animação e mantém a guarda: capturado por habilidade nunca cai na pose de Idle.
    self.Executor:Cancelar("Interno", true)
    if not tostring(self.Animador.CurrentState or ""):find("^Reacao_") then
        self.Animador:ReproduzirClipe("Guarda_Combate", true)
    end
    if self.ContextoAtual and self.Estrategias.Ativa then
        self.Estrategias:Finalizar(self.ContextoAtual, false, "Atordoado")
    end
    self.Movimento:Parar()
    self.Modelo:SetAttribute("Bloqueando", false)
    self.Modelo:SetAttribute("ComboAtivo", false)
end

function Cerebro:ObterPontoGolpe(dados: any, tempo: number, mao: string): Vector3
    if not dados or #dados == 0 then
        return Vector3.new(0, 0, -4)
    end
    local indice = math.clamp(math.floor(tempo * 30) + 1, 1, #dados)
    local proximo = math.min(indice + 1, #dados)
    local fator = math.clamp(tempo * 30 - (indice - 1), 0, 1)

    local function ponto(amostra: any): Vector3
        if mao == "Ambas" then
            return (Vector3.new(table.unpack(amostra.R)) + Vector3.new(table.unpack(amostra.L)))
                * 0.5
        end
        return Vector3.new(table.unpack(amostra[mao]))
    end
    return ponto(dados[indice]):Lerp(ponto(dados[proximo]), fator) * self.EscalaCombate
end

function Cerebro:Destruir(motivo: string?)
    if self.Encerrado then
        return
    end
    if self.RecebendoDano then
        self.MotivoEncerramentoPendente = motivo or "Administrativo"
        return
    end
    if motivo == "Derrota" then
        self:FinalizarAprendizado("Derrota")
    elseif not self.TerminalAprendizado then
        self:EnviarDiagnostico(true, motivo or "Administrativo")
    end
    self.Encerrado = true
    self.Executor:Cancelar("Interno")
    self.Estado = "Morto"
    self.Estrategias:Limpar()
    self.Observador:Limpar()
    Parry.LiberarCriatura(self.Modelo)
end

function Cerebro:AoEncerrarAcao(identificador: number, motivo: string)
    self.Estrategias:NotificarExecucao(identificador, motivo)
end

function Cerebro:EnviarDiagnostico(encerrado: boolean?, motivo: string?)
    if not self.Diagnostico.Habilitado or not self.JogadorAprendizado or not self.ContextoAtual then
        return
    end
    local agora = self.Relogio()
    if not encerrado and agora < self.Diagnostico.ProximoEnvio then
        return
    end
    local contexto = self.ContextoAtual
    local resumo =
        self.Aprendiz:ObterResumo(contexto.Estado, self.Estrategias:ObterDisponiveis(contexto))
    local ativa = self.Estrategias.Ativa
    resumo.Modelo = self.Modelo
    resumo.Encontro = self.Modelo:GetAttribute("EncounterId")
    resumo.Padrao = contexto.Padrao
    resumo.Estrategia = if ativa then ativa.Decisao.Estrategia else "Nenhuma"
    resumo.Etapa = if ativa then ativa.Etapa else 0
    resumo.Acao = self.Estado
    resumo.Explorando = ativa ~= nil and ativa.Decisao.Explorando
    resumo.Recompensa = if ativa
        then ativa.Recompensa
        elseif self.Estrategias.UltimaAtualizacao then self.Estrategias.UltimaAtualizacao.Recompensa
        else 0
    resumo.Encerrado = encerrado == true
    resumo.Motivo = motivo
    resumo.Instante = agora
    self.Diagnostico:Enviar(self.JogadorAprendizado, self.Dependencias.Remoto, resumo)
end

function Cerebro:FinalizarAprendizado(motivo: string)
    if self.TerminalAprendizado then
        return
    end
    self.TerminalAprendizado = true
    if self.ContextoAtual then
        self.Estrategias:Recompensar(ConfiguracaoAprendizado.Recompensas[motivo])
        self.Estrategias:Finalizar(self.ContextoAtual, true, motivo)
        self:EnviarDiagnostico(true, motivo)
    end
    self.Estrategias:Limpar()
    self.Observador:Limpar()
end

function Cerebro:DescartarAprendizado()
    if self.ContextoAtual and not self.TerminalAprendizado then
        self:EnviarDiagnostico(true, "AlvoInvalido")
    end
    self.Executor:Cancelar("Interno", true)
    self.Estado = "Observando"
    self.Animador:ReproduzirClipe("Guarda_Combate", true)
    self.Estrategias:Limpar()
    self.Observador:Limpar()
    self.ContextoAtual = nil
    self.TerminalAprendizado = false
    self.Agressividade = 0
    self.Recompensa = 0
    table.clear(self.EventosResultados)
    table.clear(self.OrdemResultados)
end

function Cerebro:ExecutarPasso(passo: any, contexto: any)
    if passo.Acao == "Cancelar" then
        self.Executor:Cancelar("Interno", true)
        self.Estado = "Observando"
        self.Animador:ReproduzirClipe("Guarda_Combate", true)
        return
    end
    if passo.Acao == "Combo" then
        if passo.Iniciar then
            self.Executor:ComboM(contexto.Alvo, passo.Identificador)
        end
        return
    elseif passo.Acao == "DashCombo" then
        if passo.Iniciar then
            self.Executor:Dash(contexto.Plano, contexto.Alvo, passo.Identificador)
        end
        return
    elseif passo.Acao == "PosImagens" then
        if passo.Iniciar then
            self.Executor:PosImagens(contexto.Alvo, passo.Identificador)
        end
        return
    elseif passo.Acao == "SaltoImpacto" then
        if passo.Iniciar then
            self.Executor:SaltoImpacto(contexto.Alvo, passo.Identificador)
        end
        return
    elseif passo.Acao == "Agarrar" then
        if passo.Iniciar then
            self.Executor:Agarrar(contexto.Alvo, passo.Identificador)
        end
        return
    end
    self.Modelo:SetAttribute("Bloqueando", passo.Acao == "Bloqueio")
    self.Movimento:Orientar(contexto.Raiz.Position, Configuracao.IntervaloDecisao)
    if passo.Acao == "Bloqueio" then
        self.Estado = "Bloqueando"
        self.Movimento:Parar()
        self.Animador:ReproduzirClipe("Bloqueio", true)
        return
    end
    local vetor = contexto.Raiz.Position - self.Movimento.Raiz.Position
    local corrida = passo.Acao == "Aproximar" and contexto.Distancia > 14
    local clipe = if corrida then "Running" else "Walk"
    local direcao = vetor
    self.Estado = "Aproximando"
    if passo.Acao == "Reposicionar" then
        self.Estado = "Reposicionando"
        local perfil = Regras.ObterPerfil(self.Agressividade)
        local ideal = Configuracao.Distancias[perfil] or Configuracao.Distancias.Neutra
        if contexto.Distancia < ideal then
            direcao = -vetor
            clipe = "Walk_Tras"
        else
            if passo.Iniciar then
                self.SinalReposicao = if self.Sorteio:NextNumber() < 0.5 then -1 else 1
            end
            local sinal = self.SinalReposicao or 1
            direcao = self.Movimento.Raiz.CFrame.RightVector * sinal
            corrida = perfil == "Agressiva"
            clipe = if corrida
                then (if sinal < 0 then "Running_Esquerda" else "Running_Direita")
                else (if sinal < 0 then "Walk_Esquerda" else "Walk_Direita")
        end
    end
    local moveu = self.Movimento:Andar(
        direcao,
        if corrida then self.Definicao.WalkSpeed else self.Definicao.WalkSpeed * 0.5
    )
    self.Animador:ReproduzirClipe(if moveu == false then "Guarda_Combate" else clipe, true)
end

function Cerebro:Atualizar(agora: number)
    local emRagdoll = self.Modelo:GetAttribute("Ragdoll") == true
    if self.EmRagdoll and not emRagdoll then
        self:IniciarImunidadeStunBasico()
    end
    self.EmRagdoll = emRagdoll
    if
        self.Modelo:GetAttribute("CapturadoHabilidade")
        or self.Modelo:GetAttribute("Ragdoll")
        or (tonumber(self.Modelo:GetAttribute("AtordoadoHabilidadeAte")) or 0) > agora
    then
        self.Movimento:Parar()
        return
    end
    if self.Executor.Ativo and self.Estado == "Atordoado" then
        self.Modelo:SetAttribute("Atordoado", true)
        return
    end
    local jogador, alvo, distancia = self.Dependencias.ObterAlvo()
    local humanoideAlvo = alvo and alvo:FindFirstChildOfClass("Humanoid")
    if alvo ~= self.AlvoAprendizado then
        self:DescartarAprendizado()
        self.AlvoAprendizado = alvo
        self.JogadorAprendizado = jogador
    end
    if
        not alvo
        or not humanoideAlvo
        or humanoideAlvo.Health <= 0
        or not self.Dependencias.ValidarAlvo(alvo)
    then
        if self.ContextoAtual then
            self:DescartarAprendizado()
        end
        local retorno = self.EstadoEncontro.EnemyAnchor.Position - self.Movimento.Raiz.Position
        local distanciaHorizontal = Vector3.new(retorno.X, 0, retorno.Z).Magnitude
        if distanciaHorizontal > 2 then
            local moveu = self.Movimento:Andar(retorno, self.Definicao.WalkSpeed * 0.5)
            self.Animador:ReproduzirClipe(if moveu == false then "Idle" else "Walk", true)
        else
            self.Movimento:Parar()
            self.Animador:ReproduzirClipe("Idle", true)
        end
        return
    end
    self.Observador:Registrar({
        Tempo = agora,
        Alvo = alvo,
        Jogador = jogador,
        Distancia = distancia,
        Bloqueando = jogador ~= nil and jogador:GetAttribute("Bloqueando") == true,
        Atacando = jogador ~= nil and jogador:GetAttribute("CombatAction") == "Attacking",
    })
    local observacao, padrao = self.Observador:Obter(agora)
    if not observacao or observacao.Alvo ~= alvo or self.TerminalAprendizado then
        return
    end
    local raiz = alvo:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoide = self.Modelo:FindFirstChildOfClass("Humanoid")
    if not raiz or not humanoide then
        self:DescartarAprendizado()
        return
    end
    if agora - self.AtualizacaoRecompensa >= 1 then
        self.Agressividade = Regras.AtualizarAgressividade(
            self.Agressividade,
            self.Recompensa,
            agora - self.AtualizacaoRecompensa
        )
        self.Recompensa = 0
        self.AtualizacaoRecompensa = agora
        self.Modelo:SetAttribute("Agressividade", self.Agressividade)
    end
    local atordoado = agora < self.AtordoadoAte
    self.Modelo:SetAttribute("Atordoado", atordoado)
    local podeCombo = not atordoado
        and agora >= self.ProximoCombo
        and distancia <= Configuracao.Distancias.Ataque
        and self.Movimento:TemVisao(raiz)
    local plano = nil
    if
        not atordoado
        and not self.Executor.Ativo
        and agora >= self.ProximoDash
        and agora + Configuracao.DuracaoDash >= self.ProximoCombo
    then
        plano = self.Movimento:PlanejarFlanco(raiz)
    end
    local contexto = {
        Estado = self.Observador:ObterEstado(
            observacao.Distancia,
            padrao,
            humanoide.Health / math.max(1, humanoide.MaxHealth)
        ),
        Padrao = padrao,
        Alvo = alvo,
        Jogador = jogador,
        Raiz = raiz,
        Distancia = observacao.Distancia,
        Plano = plano,
        Acoes = {
            Aproximar = not atordoado
                and observacao.Distancia > Configuracao.Distancias.Ataque - 0.5,
            Combo = podeCombo and observacao.Distancia <= Configuracao.Distancias.Ataque,
            DashCombo = plano ~= nil,
            PosImagens = not atordoado
                and not self.Executor.Ativo
                and agora >= self.ProximasPosImagens
                and observacao.Distancia >= Configuracao.PosImagens.DistanciaMinima
                and observacao.Distancia <= Configuracao.PosImagens.DistanciaMaxima
                and self.Movimento:TemVisao(raiz)
                and self.Executor:PodePosImagens(raiz),
            SaltoImpacto = not atordoado
                and not self.Executor.Ativo
                and agora >= self.ProximoSaltoImpacto
                and observacao.Distancia <= Configuracao.SaltoImpacto.DistanciaMaxima
                and self.Movimento:TemVisao(raiz)
                and self.Executor:PodeSaltar(raiz),
            Agarrar = not atordoado
                and not self.Executor.Ativo
                and agora >= self.ProximoAgarrar
                and observacao.Distancia >= Configuracao.Agarrar.DistanciaMinima
                and observacao.Distancia <= Configuracao.Agarrar.DistanciaMaxima
                and self.Movimento:TemVisao(raiz),
            Bloqueio = not atordoado
                and observacao.Distancia <= ConfiguracaoAprendizado.DistanciaMedia,
            Reposicionar = not atordoado
                and plano == nil
                and observacao.Distancia <= ConfiguracaoAprendizado.DistanciaMedia,
        },
    }
    self.ContextoAtual = contexto
    if atordoado then
        self.Estrategias:Finalizar(contexto, false, "Atordoado")
    else
        local passo = self.Estrategias:ObterPasso(contexto)
        if passo then
            self:ExecutarPasso(passo, contexto)
        end
    end
    self.Modelo:SetAttribute("EstadoCriatura", self.Estado)
    self:EnviarDiagnostico()
end

function Cerebro:Executar()
    local pasta = Armazenamento.Shared.Animations.Monsters:FindFirstChild("CaveGuardian")
    if not pasta or not self.Animador:CarregarClipes(Configuracao.Clipes) then
        warn("[Elemental] Catálogo incompleto; encontro não ativado.")
        return
    end
    local objetos = {}
    for _, nome in Configuracao.Clipes do
        table.insert(objetos, pasta[nome])
    end
    -- Reações laterais são opcionais: sem asset publicado, o Executor cai em Reacao_Golpe_Leve.
    if self.Animador.CarregarOpcionais then
        self.Animador:CarregarOpcionais({ Configuracao.Reacoes.Esquerda, Configuracao.Reacoes.Direita })
    end
    local concluido = false
    local sucesso = false
    task.spawn(function()
        local falhou = false
        local carregou = pcall(function()
            Conteudo:PreloadAsync(objetos, function(_identificador, estado)
                if estado ~= Enum.AssetFetchStatus.Success then
                    falhou = true
                end
            end)
        end)
        sucesso = carregou and not falhou
        concluido = true
    end)
    local limite = os.clock() + Configuracao.LimitePreparacao
    while
        self:EstaVivo()
        and (not concluido or not self.Animador:ClipesProntos(Configuracao.Clipes))
        and os.clock() < limite
    do
        task.wait(0.1)
    end
    if
        not concluido
        or not sucesso
        or not self:EstaVivo()
        or not self.Animador:ClipesProntos(Configuracao.Clipes)
    then
        self.Modelo:SetAttribute("FalhaAnimacoes", true)
        warn("[Elemental] Pré-carga incompleta.")
        return
    end
    self.Modelo:SetAttribute("AnimacoesElementalProntas", true)
    self.Movimento:Parar()
    self.Animador:ReproduzirClipe("Idle", true)
    while self:EstaVivo() and self.EstadoEncontro.AguardandoOcupante do
        task.wait(0.1)
    end
    if not self:EstaVivo() then
        return
    end
    self.Animador:ReproduzirClipe("Inicio_Combate", false, true)
    local entrada = os.clock() + Catalogo.Duracoes.Inicio_Combate
    while self:EstaVivo() and os.clock() < entrada do
        if self.AtordoadoAte > os.clock() then
            break
        end
        self.Movimento:Parar()
        task.wait(0.1)
    end
    if not self:EstaVivo() then
        return
    end
    if self.AtordoadoAte <= self.Relogio() then
        self.Estado = "Observando"
        self.Animador:ReproduzirClipe("Guarda_Combate", true)
    end
    while self:EstaVivo() do
        self:Atualizar(self.Relogio())
        task.wait(Configuracao.IntervaloDecisao)
    end
    self:Destruir(
        if self.Modelo:FindFirstChildOfClass("Humanoid")
                and self.Modelo:FindFirstChildOfClass("Humanoid").Health <= 0
            then "Derrota"
            else "Administrativo"
    )
end

return Cerebro

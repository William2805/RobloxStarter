--!strict

local Ciclo = game:GetService("RunService")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Catalogo = require(Armazenamento.Shared.Config.CatalogoElemental)
local Dash = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Combate = require(Armazenamento.Shared.Config.CombatConfig)
local PlanoMovimento = require(Armazenamento.Shared.Combat.PlanoMovimentoElemental)
local Hitboxes = require(script.Parent.Parent.ServicoHitboxes)
local Parry = require(script.Parent.ServicoParry)
local Especiais = require(script.Parent.GolpesEspeciaisElemental)

local Executor = {}
Executor.__index = Executor

function Executor.Novo(controlador: any): any
    return setmetatable({
        Controlador = controlador,
        Geracao = 0,
        Ativo = false,
        Combo = 0,
        Hitbox = nil,
        Conexao = nil,
        IdentificadorExecucao = nil :: number?,
    }, Executor)
end

function Executor:EncerrarApresentacao()
    if not self.ApresentacaoAtiva then
        return
    end

    self.Controlador:Apresentar("EncerrarAtaque", "", 0, nil, self.ApresentacaoAtiva)
    self.ApresentacaoAtiva = nil
end

function Executor:Cancelar(motivo: string?, preservarAnimacao: boolean?)
    local identificador = self.IdentificadorExecucao
    self.IdentificadorExecucao = nil
    self:EncerrarApresentacao()
    self.Geracao += 1
    self.Ativo = false
    -- A reação forte só é desligada pelo próprio Heartbeat; se ela for interrompida (captura
    -- por habilidade, especial, morte), a flag ficaria presa e bloquearia todos os stuns.
    self.Controlador.ReacaoForteAtiva = false
    if self.LimparEspecial then
        self.LimparEspecial()
        self.LimparEspecial = nil
    end
    if self.Conexao then
        self.Conexao:Disconnect()
        self.Conexao = nil
    end
    if self.Hitbox then
        self.Hitbox.Encerrar()
        self.Hitbox = nil
    end
    local controle = self.Controlador
    if controle.Modelo:GetAttribute("ComboAtivo") then
        Parry.EncerrarCombo(controle.Modelo, self.Combo, os.clock())
    end
    controle.Modelo:SetAttribute("ComboAtivo", false)
    controle.Modelo:SetAttribute("Bloqueando", false)
    controle.Modelo:SetAttribute("EsquivaElementalAte", nil)
    controle.Modelo:SetAttribute("InicioEsquivaElemental", nil)
    -- Plano em curso: emite "Parar" e devolve a posse ao servidor antes de mexer na física.
    controle:PararMovimento()
    controle.Movimento:Parar()
    controle.Movimento.DirecaoImpulso = nil
    controle.Movimento.Raiz.AssemblyLinearVelocity =
        Vector3.new(0, controle.Movimento.Raiz.AssemblyLinearVelocity.Y, 0)
    if not preservarAnimacao then
        controle.Animador:CancelarClipes()
    end
    if motivo ~= "Interno" and identificador and controle.AoEncerrarAcao then
        controle:AoEncerrarAcao(identificador, motivo or "Cancelada")
    end
end

function Executor:FinalizarCombo()
    local identificador = self.IdentificadorExecucao
    self:Cancelar("Interno", true)

    local controle = self.Controlador
    controle.ProximoCombo = os.clock() + Configuracao.IntervaloCombo
    controle.ProximaDecisao = 0
    controle.Estado = "Recuperacao"
    controle.Modelo:SetAttribute("EstadoCriatura", "Recuperacao")
    controle.Animador:ReproduzirClipe("Guarda_Combate", true)
    if identificador and controle.AoEncerrarAcao then
        controle:AoEncerrarAcao(identificador, "Concluida")
    end
end

function Executor:ComboM(alvo: Model, identificador: number?, apenasFinalizador: boolean?)
    if self.Ativo then
        return
    end
    self:Cancelar("Interno", true)
    self.IdentificadorExecucao = identificador
    self.Ativo = true
    self.Combo += 1
    local controle = self.Controlador
    controle.Estado = "Combo"
    controle.Modelo:SetAttribute("ComboAtivo", true)
    controle.Modelo:SetAttribute("ComboElemental", self.Combo)
    controle.Modelo:SetAttribute("EstadoCriatura", "Combo")
    local etapa = 0
    local inicioEtapa = os.clock()
    local brilho = false
    local atingiu = false
    local aplicou = false
    local frente = controle.Movimento.Raiz.CFrame.LookVector
    -- Plano de avanço da etapa atual; também é a posição de referência das hitboxes.
    local planoAvanco: any = nil
    local abandonarSequencia = false
    local inicioVisual = 0
    local numeroCombo = self.Combo

    local function terminarEtapa()
        if etapa > 0 and not atingiu then
            controle:RegistrarResultado(
                { Resultado = "Erro", Dano = 0 },
                alvo,
                tostring(numeroCombo) .. ":" .. tostring(etapa),
                identificador
            )
        end
    end

    local function iniciarEtapa(numero: number)
        if self.Hitbox then
            local registro = self.Hitbox
            if registro.Consultar then
                registro.Consultar()
            end
            registro.Encerrar()
            self.Hitbox = nil
        end
        if not self.Ativo or not controle:EstaVivo() then
            return
        end
        terminarEtapa()
        self:EncerrarApresentacao()
        if numero > 4 or abandonarSequencia then
            self:FinalizarCombo()
            return
        end

        if numero > 1 and etapa > 0 then
            inicioEtapa += Configuracao.Combo[numero - 1].Duracao
        end
        etapa = numero
        brilho = false
        atingiu = false
        aplicou = false
        planoAvanco = nil
        local trilha =
            controle.Animador:ReproduzirClipe(Configuracao.Combo[etapa].Nome, false, true)
        if trilha then
            trilha.TimePosition = math.max(0, os.clock() - inicioEtapa)
        end
        local definicao = Configuracao.Combo[etapa]
        inicioVisual = Mundo:GetServerTimeNow() - (os.clock() - inicioEtapa)
        self.ApresentacaoAtiva = self.Geracao * 10 + etapa
        controle:Apresentar(
            "Preparacao",
            definicao.Mao,
            definicao.Duracao,
            definicao.Nome,
            self.ApresentacaoAtiva,
            inicioVisual
        )
    end
    iniciarEtapa(if apenasFinalizador then 4 else 1)
    if not self.Ativo then
        return
    end

    self.Conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        if
            not controle:EstaVivo()
            or not alvo.Parent
            or not controle.Dependencias.ValidarAlvo(alvo)
        then
            self:Cancelar()
            return
        end
        local humanoide = alvo:FindFirstChildOfClass("Humanoid")
        if not humanoide or humanoide.Health <= 0 then
            self:Cancelar()
            return
        end
        local definicao = Configuracao.Combo[etapa]
        local tempo = os.clock() - inicioEtapa
        if not controle.Movimento.PlanoAtivo then
            controle.Movimento:Parar()
        end
        local raizAlvo = alvo:FindFirstChild("HumanoidRootPart") :: BasePart?
        if not raizAlvo or not raizAlvo:IsA("BasePart") then
            self:Cancelar()
            return
        end

        local distancia = (raizAlvo.Position - controle.Movimento.Raiz.Position).Magnitude
        if distancia > Configuracao.Distancias.Ataque then
            abandonarSequencia = true
        end

        if tempo < definicao.Aceleracao and raizAlvo then
            controle.Movimento:Orientar(raizAlvo.Position, intervalo)
            frente = controle.Movimento.Raiz.CFrame.LookVector
        end
        local apresentacao = Configuracao.ApresentacaoAtaques
        local aviso = math.max(0, definicao.Impacto - apresentacao.Antecedencia)
        if tempo >= aviso and not brilho then
            brilho = true
            controle:Apresentar(
                "Brilho",
                definicao.Mao,
                apresentacao.DuracaoBrilho,
                definicao.Nome,
                self.ApresentacaoAtiva,
                inicioVisual + aviso
            )
        end
        if tempo >= definicao.Aceleracao and not planoAvanco then
            -- O avanço vira um plano único (curva exponencial) até o instante do impacto;
            -- o dono da posse o simula e o servidor só valida.
            planoAvanco = controle.Movimento:Planejar("Avanco", {
                Frente = frente,
                Distancia = Configuracao.AvancoGolpe * (controle.EscalaCombate or 1),
                Duracao = math.max(1 / 30, definicao.Impacto - tempo),
            })
            controle:ExecutarPlano(planoAvanco)
        end
        if tempo >= definicao.Aceleracao and not aplicou then
            aplicou = true
            local dados = controle.Trajetorias[definicao.Nome]
            local ultimaAmostra = math.floor(definicao.Aceleracao * 30) - 1
            self.Hitbox = Hitboxes.Iniciar(controle.Modelo, {
                Tamanho = Vector3.one * (if etapa == 4 then 4.5 else 3) * controle.Escala,
                Deslocamento = CFrame.identity,
                Duracao = math.max(0.01, definicao.Impacto + Configuracao.DuracaoHitbox - tempo),
                ObterQuadros = function()
                    local decorrido = math.min(
                        os.clock() - inicioEtapa,
                        definicao.Impacto + Configuracao.DuracaoHitbox
                    )
                    local atual = math.floor(decorrido * 30)
                    local quadros = {}
                    -- Posição PLANEJADA, não a real: um cliente que segura o elemental
                    -- (dono da posse) não consegue tirá-lo do alcance do golpe.
                    local posicaoRaiz = if planoAvanco
                        then PlanoMovimento.PosicaoEsperada(planoAvanco, Mundo:GetServerTimeNow())
                        else controle.Movimento.Raiz.Position
                    local quadroRaiz = CFrame.lookAt(posicaoRaiz, posicaoRaiz + frente)
                    for amostra = ultimaAmostra + 1, atual do
                        table.insert(
                            quadros,
                            quadroRaiz
                                * CFrame.new(
                                    controle:ObterPontoGolpe(dados, amostra / 30, definicao.Mao)
                                )
                        )
                    end
                    ultimaAmostra = atual
                    table.insert(
                        quadros,
                        quadroRaiz
                            * CFrame.new(controle:ObterPontoGolpe(dados, decorrido, definicao.Mao))
                    )
                    return quadros
                end,
            }, function()
                return self.Ativo
                    and controle:EstaVivo()
                    and controle.Modelo:GetAttribute("ComboElemental") == self.Combo
            end, function(vitima)
                if vitima ~= alvo then
                    return false
                end
                local resultado = controle.Dependencias.Resolver(controle.Modelo, vitima, {
                    Dano = if apenasFinalizador and etapa == 4
                        then Configuracao.PosImagens.Dano
                        else controle.Definicao.Damage,
                    GolpeElemental = definicao.Nome,
                    Alcance = 25,
                    ParryPermitido = true,
                    Combo = self.Combo,
                    ignoraBloqueio = etapa == 4,
                    QuebraBloqueio = etapa == 4,
                    Finalizador = etapa == 4,
                    Variante = "Normal",
                })
                atingiu = resultado.Resultado == "Acerto"
                    or resultado.Resultado == "Bloqueio"
                    or resultado.Resultado == "Parry"
                    or resultado.Resultado == "Esquiva"
                controle:RegistrarResultado(
                    resultado,
                    vitima,
                    tostring(numeroCombo) .. ":" .. tostring(etapa),
                    identificador
                )
                return resultado.Resultado == "Acerto"
            end)
        end
        if tempo >= definicao.Duracao then
            iniciarEtapa(etapa + 1)
        end
    end)
end

function Executor:PosImagens(alvo: Model, identificador: number?)
    Especiais.PosImagens(self, alvo, identificador)
end

function Executor:PodePosImagens(alvo: BasePart): boolean
    return Especiais.PodePosImagens(self.Controlador, alvo)
end

function Executor:SaltoImpacto(alvo: Model, identificador: number?)
    Especiais.SaltoImpacto(self, alvo, identificador)
end

function Executor:Agarrar(alvo: Model, identificador: number?)
    Especiais.Agarrar(self, alvo, identificador)
end

function Executor:PodeSaltar(alvo: BasePart): boolean
    return Especiais.PodeSaltar(self.Controlador, alvo)
end

function Executor:Dash(plano: any, alvo: Model, identificador: number?)
    if self.Ativo then
        return
    end
    self:Cancelar("Interno", true)
    self.IdentificadorExecucao = identificador
    self.Ativo = true
    local controle = self.Controlador
    controle.Estado = "Dash"
    controle.ProximoDash = os.clock() + Dash.RecargaCurta
    controle.Modelo:SetAttribute("EstadoCriatura", "Dash")
    controle.Animador:ReproduzirClipe(
        if plano.Sinal < 0
            then Configuracao.ClipesDash.Esquerda
            else Configuracao.ClipesDash.Direita,
        false,
        true
    )
    local inicio = os.clock()
    local velocidade = controle.Movimento.Raiz.AssemblyLinearVelocity
    controle.Movimento.Raiz.AssemblyLinearVelocity =
        Vector3.new(velocidade.X, math.sqrt(2 * Mundo.Gravity * 0.45), velocidade.Z)
    controle.Modelo:SetAttribute(
        "EsquivaElementalAte",
        inicio + Combate.Dodge.IFrameDelay + Combate.Dodge.IFrameDuration
    )
    controle.Modelo:SetAttribute("InicioEsquivaElemental", inicio + Combate.Dodge.IFrameDelay)
    -- O percurso do flanco vira um plano (perfil de velocidade do dash); o dono da posse o
    -- simula. A origem é a posição atual: o plano de flanco foi calculado alguns quadros antes.
    local caminho = { controle.Movimento.Raiz.Position }
    for posicao = 2, #plano.Pontos do
        table.insert(caminho, plano.Pontos[posicao])
    end
    local raizInicial = alvo:FindFirstChild("HumanoidRootPart") :: BasePart?
    controle:ExecutarPlano(controle.Movimento:Planejar("Dash", {
        Caminho = caminho,
        Duracao = Configuracao.DuracaoDash,
        Alvo = if raizInicial then raizInicial.Position else nil,
    }))
    self.Conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        if
            not controle:EstaVivo()
            or not alvo.Parent
            or not controle.Dependencias.ValidarAlvo(alvo)
        then
            self:Cancelar()
            return
        end
        local tempo = os.clock() - inicio
        local raizAlvo = alvo:FindFirstChild("HumanoidRootPart") :: BasePart?
        if raizAlvo then
            -- Sem efeito enquanto o cliente dono simula o plano (Olhar vai no plano).
            controle.Movimento:Orientar(raizAlvo.Position, intervalo)
        end
        if tempo >= Configuracao.DuracaoDash then
            self:FinalizarDash(alvo)
        end
    end)
end

-- O alvo já foi observado antes do dash; não há novo sorteio nem espera de reação aqui.
function Executor:FinalizarDash(alvo: Model)
    local identificador = self.IdentificadorExecucao
    self:Cancelar("Interno", true)
    local controle = self.Controlador
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    local raiz = alvo:FindFirstChild("HumanoidRootPart") :: BasePart?
    if
        controle:EstaVivo()
        and controle.Dependencias.ValidarAlvo(alvo)
        and humanoide
        and humanoide.Health > 0
        and raiz
        and os.clock() >= controle.ProximoCombo
        and os.clock() >= controle.AtordoadoAte
        and (raiz.Position - controle.Movimento.Raiz.Position).Magnitude <= Configuracao.Distancias.Ataque
        and controle.Movimento:TemVisao(raiz)
    then
        self:ComboM(alvo, identificador)
        return
    end
    controle.Estado = "Observando"
    controle.ProximaDecisao = 0
    controle.Modelo:SetAttribute("EstadoCriatura", "Observando")
    controle.Animador:ReproduzirClipe("Guarda_Combate", true)
    if identificador and controle.AoEncerrarAcao then
        controle:AoEncerrarAcao(identificador, "EtapaInviavel")
    end
end

-- Clipe de reação leve do lado; sem asset publicado (catálogo/trilha), cai em Reacao_Golpe_Leve.
local function nomeReacaoLeve(controle: any, lado: string?): string
    local nome = if lado == "Esquerda" then Configuracao.Reacoes.Esquerda elseif lado == "Direita" then Configuracao.Reacoes.Direita else nil
    local trilhas = controle.Animador.Tracks
    if nome and Catalogo.Identificadores[nome] and trilhas and trilhas[nome] then
        return nome
    end
    return Configuracao.Reacoes.Leve
end

-- Reação só visual (durante o combo ou na imunidade a M1 comum): peso parcial por cima da ação
-- atual, sem cancelar, sem stun e sem mover.
function Executor:ReagirGolpeSobreposto(lado: string?)
    local controle = self.Controlador
    local reacao = Configuracao.ReacaoLeve
    controle.Animador:ReproduzirSobreposicao(
        nomeReacaoLeve(controle, lado),
        reacao.PesoDuranteCombo,
        reacao.Duracao,
        Configuracao.Transicoes.Reacao
    )
end

-- Golpe de habilidade (qualquer ataque especial que controla o alvo): reação completa,
-- sem stun, sem mover e sem plano; a habilidade é dona da posição. Volta à guarda ao fim.
function Executor:ReagirGolpeHabilidade(lado: string?)
    -- Durante uma ação própria (salto, agarrar, combo, reação forte) não troca o clipe base:
    -- só sobrepõe a reação, para não quebrar a ação nem deixar estado pendurado.
    if self.Ativo then
        self:ReagirGolpeSobreposto(lado)
        return
    end
    local controle = self.Controlador
    local nome = nomeReacaoLeve(controle, lado)
    if not controle.Animador:ReproduzirClipe(nome, false, true) then
        return
    end
    local duracao = Catalogo.Duracoes[nome] or Configuracao.ReacaoLeve.Duracao
    task.delay(duracao, function()
        if
            controle:EstaVivo()
            and not self.Ativo
            and controle.Animador.CurrentState == nome
        then
            controle.Animador:ReproduzirClipe("Guarda_Combate", true)
        end
    end)
end

-- O recuo vira plano "Recuo" (dono da posse simula; servidor valida, com colisões e arena).
function Executor:ReagirGolpe(forte: boolean, direcao: Vector3?, lado: string?)
    self:Cancelar("Atordoado", true)
    self.Ativo = true

    local controle = self.Controlador
    local nome = if forte then Configuracao.Reacoes.Forte else nomeReacaoLeve(controle, lado)
    local duracao = Catalogo.Duracoes[nome] or Catalogo.Duracoes[Configuracao.Reacoes.Leve]
    local inicio = (controle.Relogio or os.clock)()
    local horizontal = if direcao then Vector3.new(direcao.X, 0, direcao.Z) else Vector3.zero
    local sentido = if horizontal.Magnitude > 0.001
        then horizontal.Unit
        else -controle.Movimento.Raiz.CFrame.LookVector

    controle.Estado = "Atordoado"
    controle.ReacaoForteAtiva = forte
    controle.AtordoadoAte =
        math.max(controle.AtordoadoAte, inicio + math.max(duracao, Configuracao.DuracaoStun))
    controle.Modelo:SetAttribute("Atordoado", true)
    controle.Modelo:SetAttribute("AtordoadoAte", controle.AtordoadoAte)
    controle.Modelo:SetAttribute("EstadoCriatura", "Atordoado")
    controle.Animador:ReproduzirClipe(nome, false, true)
    if forte then
        controle:Apresentar("Arrasto", "", Configuracao.RastroArrasto.Duracao, nome, self.Geracao)
    end
    if forte then
        controle:ExecutarPlano(controle.Movimento:Planejar("Recuo", {
            Direcao = sentido,
            Duracao = duracao,
            Curva = Catalogo.Deslocamentos[nome],
            Multiplicador = Configuracao.MultiplicadorRecuoForte,
        }))
    else
        controle:ExecutarPlano(controle.Movimento:Planejar("Recuo", {
            Direcao = sentido,
            Duracao = Configuracao.ReacaoLeve.Duracao,
            Distancia = Configuracao.ReacaoLeve.Recuo,
        }))
    end

    self.Conexao = Ciclo.Heartbeat:Connect(function()
        if not controle:EstaVivo() then
            self:Cancelar()
            return
        end
        if (controle.Relogio or os.clock)() >= controle.AtordoadoAte then
            self:Cancelar("Atordoado", true)
            -- Só a saída do stun de golpe forte abre a janela em que M1 comuns não atordoam.
            if forte then
                controle:IniciarImunidadeStunBasico()
            end
            controle.ReacaoForteAtiva = false
            controle.Estado = "Observando"
            controle.ProximaDecisao = 0
            controle.Modelo:SetAttribute("Atordoado", false)
            controle.Modelo:SetAttribute("EstadoCriatura", "Observando")
            controle.Animador:ReproduzirClipe("Guarda_Combate", true)
        end
    end)
end

return Executor

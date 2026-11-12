--!strict

local Ciclo = game:GetService("RunService")
local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local ProtecaoAterrissagem =
    require(game:GetService("ServerScriptService").Services.Criaturas.ProtecaoAterrissagem)

local Especiais = {}

local function parametrosMovimento(movimento: any): RaycastParams
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.RespectCanCollide = true
    local ignorados = { movimento.Modelo }
    for _, jogador in Jogadores:GetPlayers() do
        if jogador.Character then
            table.insert(ignorados, jogador.Character)
        end
    end
    parametros.FilterDescendantsInstances = ignorados
    return parametros
end

local function obterRaiz(alvo: Model): BasePart?
    local raiz = alvo:FindFirstChild("HumanoidRootPart")
    return if raiz and raiz:IsA("BasePart") then raiz else nil
end

local function validarAlvo(controle: any, alvo: Model): boolean
    local humanoide = alvo:FindFirstChildOfClass("Humanoid")
    return controle:EstaVivo()
        and alvo.Parent ~= nil
        and humanoide ~= nil
        and humanoide.Health > 0
        and obterRaiz(alvo) ~= nil
        and controle.Dependencias.ValidarAlvo(alvo)
end

local function mover(movimento: any, destino: Vector3): boolean
    local deslocamento = destino - movimento.Raiz.Position
    if not movimento:Dentro(destino) then
        return false
    end
    if deslocamento.Magnitude > 0.001 then
        local quadro = movimento.Raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0)
        local contato =
            Mundo:Blockcast(quadro, movimento.Volume, deslocamento, parametrosMovimento(movimento))
        if
            contato
            and not (
                deslocamento.Y < 0
                and contato.Normal.Y > 0.6
                and deslocamento.Magnitude <= contato.Distance + 0.15
            )
        then
            return false
        end
    end
    movimento.Raiz.CFrame += deslocamento
    return true
end

-- A colisao do volume pode chegar ao piso antes da raiz atingir o destino calculado.
local function descer(movimento: any, destino: Vector3): (boolean, boolean)
    local deslocamento = destino - movimento.Raiz.Position
    if not movimento:Dentro(destino) then
        return false, false
    end
    if deslocamento.Magnitude < 0.001 then
        return true, false
    end
    local quadro = movimento.Raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0)
    local contato =
        Mundo:Blockcast(quadro, movimento.Volume, deslocamento, parametrosMovimento(movimento))
    if contato then
        if deslocamento.Y >= 0 or contato.Normal.Y <= 0.6 then
            return false, false
        end
        local distancia = math.max(0, math.min(deslocamento.Magnitude, contato.Distance - 0.05))
        movimento.Raiz.CFrame += deslocamento.Unit * distancia
        return true, true
    end
    movimento.Raiz.CFrame += deslocamento
    return true, false
end

local function calcularDestinoDash(
    movimento: any,
    alvo: BasePart,
    restante: number,
    sinal: number
): Vector3?
    local origem = movimento.Raiz.Position
    local radial = Vector3.new(origem.X - alvo.Position.X, 0, origem.Z - alvo.Position.Z)
    if radial.Magnitude < 0.01 then
        return nil
    end
    local raio = radial.Magnitude
    local final = math.max(
        Configuracao.PosImagens.DistanciaFinal,
        raio - (raio - Configuracao.PosImagens.DistanciaFinal) / restante
    )
    local direcao = CFrame.fromAxisAngle(Vector3.yAxis, sinal * math.rad(35))
        :VectorToWorldSpace(radial.Unit)
    return Vector3.new(alvo.Position.X, origem.Y, alvo.Position.Z) + direcao * final
end

local function podeMover(movimento: any, destino: Vector3): boolean
    local deslocamento = destino - movimento.Raiz.Position
    if not movimento:Dentro(destino) or deslocamento.Magnitude < 0.01 then
        return false
    end
    local quadro = movimento.Raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0)
    return Mundo:Blockcast(quadro, movimento.Volume, deslocamento, parametrosMovimento(movimento))
        == nil
end

function Especiais.PodePosImagens(controle: any, alvo: BasePart): boolean
    for _, sinal in { -1, 1 } do
        local destino = calcularDestinoDash(controle.Movimento, alvo, 1, sinal)
        if destino and podeMover(controle.Movimento, destino) then
            return true
        end
    end
    return false
end

function Especiais.PodeSaltar(controle: any, alvo: BasePart): boolean
    local movimento = controle.Movimento
    if not movimento:Dentro(alvo.Position) then
        return false
    end
    local parametros = parametrosMovimento(movimento)
    local piso = Mundo:Raycast(movimento.Raiz.Position, Vector3.new(0, -20, 0), parametros)
    local destino =
        Mundo:Raycast(alvo.Position + Vector3.yAxis * 10, Vector3.new(0, -30, 0), parametros)
    if not piso or piso.Normal.Y < 0.6 or not destino or destino.Normal.Y < 0.6 then
        return false
    end
    local altura = Configuracao.SaltoImpacto.AlturaMaxima
    local quadro = movimento.Raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0)
    local contato = Mundo:Blockcast(quadro, movimento.Volume, Vector3.yAxis * altura, parametros)
    return not contato
        or contato.Distance > movimento.Volume.Y + Configuracao.SaltoImpacto.MargemTeto
end

local function iniciar(executor: any, identificador: number?, estado: string)
    executor:Cancelar("Interno", true)
    executor.IdentificadorExecucao = identificador
    executor.Ativo = true
    local controle = executor.Controlador
    local raiz = controle.Movimento.Raiz
    local estavaAncorada = raiz.Anchored
    controle.Movimento:Parar()
    raiz.Anchored = true
    local encerrarProtecao = if estado == "SaltoImpacto" or estado == "Agarrar"
        then ProtecaoAterrissagem.Iniciar(controle.Modelo)
        else nil
    executor.LimparEspecial = function()
        if encerrarProtecao then
            encerrarProtecao()
        end
        controle:Apresentar("CancelarEspecial", "", 0, nil, executor.Geracao)
        if raiz.Parent then
            raiz.Anchored = estavaAncorada
            raiz.AssemblyLinearVelocity = Vector3.zero
        end
    end
    controle.Estado = estado
    controle.Modelo:SetAttribute("EstadoCriatura", estado)
end

local function falhar(executor: any, alvo: Model, identificador: number?, motivo: string)
    local controle = executor.Controlador
    if motivo == "EtapaInviavel" then
        controle:RegistrarResultado({ Resultado = "Erro", Dano = 0 }, alvo, nil, identificador)
    end
    executor:Cancelar(motivo)
end

function Especiais.PosImagens(executor: any, alvo: Model, identificador: number?)
    if executor.Ativo then
        return
    end
    local controle = executor.Controlador
    local raizAlvo = obterRaiz(alvo)
    if
        not raizAlvo
        or not validarAlvo(controle, alvo)
        or not Especiais.PodePosImagens(controle, raizAlvo)
    then
        falhar(executor, alvo, identificador, "EtapaInviavel")
        if identificador and controle.AoEncerrarAcao then
            controle:AoEncerrarAcao(identificador, "EtapaInviavel")
        end
        return
    end
    iniciar(executor, identificador, "PosImagens")
    controle.ProximasPosImagens = controle.Relogio() + Configuracao.PosImagens.Recarga
    local quantidade = controle.Sorteio:NextInteger(1, 3)
    local numero = 0
    local sinal = if controle.Sorteio:NextNumber() < 0.5 then -1 else 1
    local inicio = 0
    local origem = controle.Movimento.Raiz.Position
    local destino = origem

    local function iniciarDash(): boolean
        raizAlvo = obterRaiz(alvo)
        if not raizAlvo then
            return false
        end
        local movimento = controle.Movimento
        local restante = quantidade - numero
        local proximo = calcularDestinoDash(movimento, raizAlvo, restante, sinal)
        if not proximo or not podeMover(movimento, proximo) then
            sinal = -sinal
            proximo = calcularDestinoDash(movimento, raizAlvo, restante, sinal)
        end
        if not proximo or not podeMover(movimento, proximo) then
            return false
        end
        numero += 1
        origem = movimento.Raiz.Position
        destino = proximo
        inicio = controle.Relogio()
        local clipe = if sinal < 0
            then Configuracao.ClipesDash.Esquerda
            else Configuracao.ClipesDash.Direita
        local trilha = controle.Animador:ReproduzirClipe(clipe, false, true)
        if trilha then
            trilha:AdjustSpeed(3)
        end
        controle:Apresentar(
            "PosImagem",
            "",
            Configuracao.PosImagens.DuracaoDash,
            nil,
            executor.Geracao
        )
        sinal = -sinal
        return true
    end

    if not iniciarDash() then
        falhar(executor, alvo, identificador, "EtapaInviavel")
        return
    end
    executor.Conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        if not validarAlvo(controle, alvo) then
            falhar(executor, alvo, identificador, "AlvoInvalido")
            return
        end
        local progresso =
            math.clamp((controle.Relogio() - inicio) / Configuracao.PosImagens.DuracaoDash, 0, 1)
        local posicao = origem:Lerp(destino, progresso)
        if not mover(controle.Movimento, posicao) then
            falhar(executor, alvo, identificador, "EtapaInviavel")
            return
        end
        controle.Movimento:Orientar((obterRaiz(alvo) :: BasePart).Position, intervalo)
        if progresso >= 1 then
            if numero < quantidade then
                if not iniciarDash() then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                end
            else
                local raiz = obterRaiz(alvo) :: BasePart
                if
                    (raiz.Position - controle.Movimento.Raiz.Position).Magnitude
                        > Configuracao.Distancias.Ataque
                    or not controle.Movimento:TemVisao(raiz)
                then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                    return
                end
                executor:Cancelar("Interno", true)
                executor:ComboM(alvo, identificador, true)
            end
        end
    end)
end

function Especiais.Agarrar(executor: any, alvo: Model, identificador: number?)
    if executor.Ativo then
        return
    end
    local controle = executor.Controlador
    if not validarAlvo(controle, alvo) or not controle.Dependencias.Capturar then
        if identificador and controle.AoEncerrarAcao then
            controle:AoEncerrarAcao(identificador, "EtapaInviavel")
        end
        return
    end
    iniciar(executor, identificador, "Agarrar")
    controle.ProximoAgarrar = controle.Relogio() + Configuracao.Agarrar.Recarga
    local movimento = controle.Movimento
    local raiz = movimento.Raiz
    local fase = "Preparacao"
    local inicio = controle.Relogio()
    local origem = raiz.Position
    local destino = origem
    local preso = false
    local vinculo: WeldConstraint? = nil
    local limparAnterior = executor.LimparEspecial
    executor.LimparEspecial = function()
        if vinculo then
            vinculo:Destroy()
            vinculo = nil
        end
        if preso then
            preso = false
            controle.Dependencias.LiberarCaptura(controle.Modelo, alvo)
        end
        limparAnterior()
    end
    controle.Animador:ReproduzirClipe("Agarrar_Preparacao", false, true)
    controle:Apresentar(
        "Preparacao",
        "Ambas",
        Configuracao.Agarrar.DuracaoPreparacao,
        "m4",
        executor.Geracao
    )

    executor.Conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        if not validarAlvo(controle, alvo) then
            falhar(executor, alvo, identificador, "AlvoInvalido")
            return
        end
        local tempo = controle.Relogio() - inicio
        local raizAlvo = obterRaiz(alvo) :: BasePart
        if fase == "Preparacao" then
            movimento:Orientar(raizAlvo.Position, intervalo)
            if tempo >= Configuracao.Agarrar.DuracaoPreparacao then
                fase = "Avanco"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Running", true, true)
            end
        elseif fase == "Avanco" then
            local diferenca = raizAlvo.Position - raiz.Position
            local horizontal = Vector3.new(diferenca.X, 0, diferenca.Z)
            movimento:Orientar(raizAlvo.Position, intervalo)
            if
                horizontal.Magnitude
                <= Configuracao.Agarrar.AlcanceCaptura + Configuracao.Agarrar.ToleranciaCaptura
            then
                local resultado = controle.Dependencias.Capturar(controle.Modelo, alvo)
                controle:RegistrarResultado(
                    resultado,
                    alvo,
                    tostring(executor.Geracao) .. ":captura",
                    identificador
                )
                if resultado.Resultado ~= "Acerto" then
                    falhar(
                        executor,
                        alvo,
                        identificador,
                        if resultado.Resultado == "Rejeitado"
                            then "EtapaInviavel"
                            else resultado.Resultado
                    )
                    return
                end
                preso = true
                raizAlvo.CFrame = raiz.CFrame * CFrame.new(0, 0, -5.5)
                vinculo = Instance.new("WeldConstraint")
                vinculo.Name = "VinculoAgarradoElemental"
                vinculo.Part0 = raiz
                vinculo.Part1 = raizAlvo
                vinculo.Parent = raiz
                local teto = Mundo:Blockcast(
                    raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0),
                    movimento.Volume,
                    Vector3.yAxis * Configuracao.Agarrar.Altura,
                    parametrosMovimento(movimento)
                )
                if teto then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                    return
                end
                origem = raiz.Position
                destino = origem + Vector3.yAxis * Configuracao.Agarrar.Altura
                fase = "Subida"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Salto_Impulso", false, true)
            elseif tempo >= Configuracao.Agarrar.DuracaoAvanco then
                falhar(executor, alvo, identificador, "EtapaInviavel")
            elseif horizontal.Magnitude > 0.01 then
                local passo = math.min(
                    horizontal.Magnitude - Configuracao.Agarrar.AlcanceCaptura,
                    intervalo * 42
                )
                if not mover(movimento, raiz.Position + horizontal.Unit * passo) then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                end
            end
        elseif fase == "Subida" then
            local progresso = math.clamp(tempo / Configuracao.Agarrar.DuracaoSubida, 0, 1)
            if not mover(movimento, origem:Lerp(destino, progresso)) then
                falhar(executor, alvo, identificador, "EtapaInviavel")
                return
            end
            if progresso >= 1 then
                fase = "Queda"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Queda_Mira", false, true)
            end
        elseif fase == "Queda" then
            local progresso = math.clamp(tempo / Configuracao.Agarrar.DuracaoQueda, 0, 1)
            local valido, tocou = descer(movimento, destino:Lerp(origem, progresso * progresso))
            if not valido then
                falhar(executor, alvo, identificador, "EtapaInviavel")
                return
            end
            if tocou or progresso >= 1 then
                local profundidade = movimento.AlturaVolume + movimento.Volume.Y * 0.5 + 3
                local chao = Mundo:Raycast(
                    raiz.Position,
                    Vector3.new(0, -profundidade, 0),
                    parametrosMovimento(movimento)
                )
                if not chao or chao.Normal.Y < 0.6 then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                    return
                end
                fase = "Impacto"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Impacto_Soco", false, true)
                controle:Apresentar(
                    "ImpactoSalto",
                    "",
                    Configuracao.Agarrar.DuracaoImpacto,
                    nil,
                    executor.Geracao,
                    nil,
                    chao.Position
                )
                for _, jogador in Jogadores:GetPlayers() do
                    local vitima = jogador.Character
                    local raizVitima = if vitima then obterRaiz(vitima) else nil
                    if vitima and raizVitima and controle.Dependencias.ValidarAlvo(vitima) then
                        local diferenca = raizVitima.Position - chao.Position
                        if
                            Vector3.new(diferenca.X, 0, diferenca.Z).Magnitude
                                <= Configuracao.Agarrar.Raio
                            and math.abs(diferenca.Y) <= 12
                        then
                            local resultado =
                                controle.Dependencias.Resolver(controle.Modelo, vitima, {
                                    Dano = Configuracao.Agarrar.Dano,
                                    Alcance = Configuracao.Agarrar.Raio + 15,
                                    Basico = false,
                                    ataqueRagdoll = true,
                                    ignoraBloqueio = vitima == alvo,
                                })
                            controle:RegistrarResultado(
                                resultado,
                                vitima,
                                tostring(executor.Geracao) .. ":agarrar",
                                identificador
                            )
                        end
                    end
                end
                if vinculo then
                    vinculo:Destroy()
                    vinculo = nil
                end
                controle.Dependencias.LiberarCaptura(controle.Modelo, alvo)
                preso = false
            end
        elseif fase == "Impacto" and tempo >= Configuracao.Agarrar.DuracaoImpacto then
            executor:FinalizarCombo()
        end
    end)
end

function Especiais.SaltoImpacto(executor: any, alvo: Model, identificador: number?)
    if executor.Ativo then
        return
    end
    local controle = executor.Controlador
    local raizAlvo = obterRaiz(alvo)
    if
        not raizAlvo
        or not validarAlvo(controle, alvo)
        or not Especiais.PodeSaltar(controle, raizAlvo)
    then
        if identificador and controle.AoEncerrarAcao then
            controle:AoEncerrarAcao(identificador, "EtapaInviavel")
        end
        return
    end
    iniciar(executor, identificador, "SaltoImpacto")
    controle.ProximoSaltoImpacto = controle.Relogio() + Configuracao.SaltoImpacto.Recarga
    local movimento = controle.Movimento
    local raiz = movimento.Raiz
    local origem = raiz.Position
    local parametros = parametrosMovimento(movimento)
    local piso = Mundo:Raycast(origem, Vector3.new(0, -20, 0), parametros)
    if not piso or piso.Normal.Y < 0.6 then
        falhar(executor, alvo, identificador, "EtapaInviavel")
        return
    end
    local alturaRaiz = origem.Y - piso.Position.Y
    local quadro = raiz.CFrame + Vector3.new(0, movimento.AlturaVolume + 0.1, 0)
    local teto = Mundo:Blockcast(
        quadro,
        movimento.Volume,
        Vector3.yAxis * Configuracao.SaltoImpacto.AlturaMaxima,
        parametros
    )
    local limiteSala = movimento.Limites.CFrame:PointToWorldSpace(
        Vector3.new(0, movimento.Limites.Size.Y / 2, 0)
    ).Y
    local altura =
        math.min(Configuracao.SaltoImpacto.AlturaMaxima, limiteSala - origem.Y - movimento.Volume.Y)
    if teto then
        altura = math.min(altura, teto.Distance - Configuracao.SaltoImpacto.MargemTeto)
    end
    if altura < movimento.Volume.Y then
        falhar(executor, alvo, identificador, "EtapaInviavel")
        return
    end
    local fase = "Subida"
    local inicio = controle.Relogio()
    local destino = origem
    local inicioQueda = origem
    local atingiu = false
    controle.Animador:ReproduzirClipe("Salto_Impulso", false, true)

    executor.Conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        if not validarAlvo(controle, alvo) then
            falhar(executor, alvo, identificador, "AlvoInvalido")
            return
        end
        local decorrido = controle.Relogio() - inicio
        if fase == "Subida" then
            local progresso = math.clamp(decorrido / Configuracao.SaltoImpacto.DuracaoSubida, 0, 1)
            local alvoAtual = obterRaiz(alvo) :: BasePart
            local horizontal =
                Vector3.new(alvoAtual.Position.X, raiz.Position.Y, alvoAtual.Position.Z)
            local diferenca = horizontal - raiz.Position
            local passo = if diferenca.Magnitude > 0.01
                then diferenca.Unit * math.min(diferenca.Magnitude, intervalo * 24)
                else Vector3.zero
            local posicao = Vector3.new(
                raiz.Position.X + passo.X,
                origem.Y + altura * (1 - (1 - progresso) ^ 2),
                raiz.Position.Z + passo.Z
            )
            if not mover(movimento, posicao) then
                falhar(executor, alvo, identificador, "EtapaInviavel")
                return
            end
            movimento:Orientar(alvoAtual.Position, intervalo)
            if progresso >= 1 then
                local chao =
                    Mundo:Raycast(raiz.Position, Vector3.new(0, -altura - 30, 0), parametros)
                if not chao or chao.Normal.Y < 0.6 then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                    return
                end
                destino =
                    Vector3.new(raiz.Position.X, chao.Position.Y + alturaRaiz, raiz.Position.Z)
                inicioQueda = raiz.Position
                fase = "Aviso"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Queda_Mira", false, true)
                controle:Apresentar(
                    "AvisoSalto",
                    "",
                    Configuracao.SaltoImpacto.DuracaoAviso,
                    nil,
                    executor.Geracao,
                    nil,
                    chao.Position
                )
            end
        elseif fase == "Aviso" and decorrido >= Configuracao.SaltoImpacto.DuracaoAviso then
            fase = "Queda"
            inicio = controle.Relogio()
        elseif fase == "Queda" then
            local progresso = math.clamp(decorrido / Configuracao.SaltoImpacto.DuracaoQueda, 0, 1)
            local valido, tocouPiso =
                descer(movimento, inicioQueda:Lerp(destino, progresso * progresso))
            if not valido then
                falhar(executor, alvo, identificador, "EtapaInviavel")
                return
            end
            if tocouPiso or progresso >= 1 then
                local profundidade =
                    math.max(alturaRaiz + 2, movimento.AlturaVolume + movimento.Volume.Y * 0.5 + 2)
                local chao =
                    Mundo:Raycast(raiz.Position, Vector3.new(0, -profundidade, 0), parametros)
                if not chao or chao.Normal.Y < 0.6 then
                    falhar(executor, alvo, identificador, "EtapaInviavel")
                    return
                end
                fase = "Impacto"
                inicio = controle.Relogio()
                controle.Animador:ReproduzirClipe("Impacto_Soco", false, true)
                controle:Apresentar(
                    "ImpactoSalto",
                    "",
                    Configuracao.SaltoImpacto.DuracaoImpacto,
                    nil,
                    executor.Geracao,
                    nil,
                    chao.Position
                )
                for _, jogador in Jogadores:GetPlayers() do
                    local vitima = jogador.Character
                    local raizVitima = if vitima then obterRaiz(vitima) else nil
                    if vitima and raizVitima and controle.Dependencias.ValidarAlvo(vitima) then
                        local diferenca = raizVitima.Position - chao.Position
                        if
                            Vector3.new(diferenca.X, 0, diferenca.Z).Magnitude
                                <= Configuracao.SaltoImpacto.Raio
                            and math.abs(diferenca.Y) <= 8
                        then
                            local resultado =
                                controle.Dependencias.Resolver(controle.Modelo, vitima, {
                                    Dano = Configuracao.SaltoImpacto.Dano,
                                    Alcance = Configuracao.SaltoImpacto.Raio + 10,
                                    Basico = false,
                                    ignoraBloqueio = true,
                                    ataqueRagdoll = true,
                                })
                            atingiu = atingiu
                                or vitima == alvo and resultado.Resultado ~= "Rejeitado"
                            controle:RegistrarResultado(
                                resultado,
                                vitima,
                                tostring(executor.Geracao) .. ":salto",
                                identificador
                            )
                        end
                    end
                end
                if not atingiu then
                    controle:RegistrarResultado(
                        { Resultado = "Erro", Dano = 0 },
                        alvo,
                        tostring(executor.Geracao) .. ":salto",
                        identificador
                    )
                end
            end
        elseif fase == "Impacto" and decorrido >= Configuracao.SaltoImpacto.DuracaoImpacto then
            executor:FinalizarCombo()
        end
    end)
end

return Especiais

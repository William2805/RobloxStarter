--!strict

return function(animadorInformado: any?, cerebroInformado: any?, executorInformado: any?)
    local Animador = animadorInformado or require(script.Parent.Parent.Services.EnemyAnimator)
    local Cerebro = cerebroInformado
        or require(script.Parent.Parent.Services.Criaturas.CerebroCriatura)
    local Executor = executorInformado
        or require(script.Parent.Parent.Services.Criaturas.ExecutorAcoesCriatura)
    local eventos = {}

    local function criarTrilha(nome: string): any
        local trilha: any = {
            IsPlaying = false,
            Looped = true,
            Speed = 1,
            Length = 1,
            TimePosition = 0,
        }
        trilha.Play = function(_, tempo: number)
            table.insert(eventos, { Tipo = "Iniciar", Nome = nome, Tempo = tempo })
            trilha.IsPlaying = true
        end
        trilha.Stop = function(_, tempo: number)
            table.insert(eventos, { Tipo = "Parar", Nome = nome, Tempo = tempo })
            trilha.IsPlaying = false
        end
        trilha.AdjustSpeed = function(_, velocidade: number)
            trilha.Speed = velocidade
        end
        trilha.AdjustWeight = function(_, _peso: number, tempo: number)
            table.insert(eventos, { Tipo = "Peso", Nome = nome, Tempo = tempo })
        end
        return trilha
    end

    local trilhaAtaque = criarTrilha("m4")
    local trilhaGuarda = criarTrilha("Guarda_Combate")
    local trilhaParado = criarTrilha("Idle")
    trilhaAtaque.IsPlaying = true
    local animador: any = setmetatable({
        Tracks = { m4 = trilhaAtaque, Guarda_Combate = trilhaGuarda, Idle = trilhaParado },
        CurrentState = "m4",
        Destroyed = false,
        AttackGeneration = 0,
        PreservarPoseFinal = function() end,
    }, Animador)
    animador:ReproduzirClipe("Guarda_Combate", true)
    assert(eventos[1].Tipo == "Iniciar" and eventos[1].Nome == "Guarda_Combate")
    assert(eventos[2].Tipo == "Parar" and eventos[1].Tempo == eventos[2].Tempo)
    assert(eventos[1].Tempo >= 0.25, "A guarda precisa de transicao perceptivel")
    local quantidade = #eventos
    animador:ReproduzirClipe("Guarda_Combate", true)
    assert(#eventos == quantidade, "Nao reiniciar uma guarda que ja esta ativa")
    animador:ReproduzirClipe("Idle", true)
    assert(eventos[quantidade + 1].Tempo >= 0.4, "O repouso aberto deve entrar gradualmente")

    animador.CurrentState = "m4"
    trilhaAtaque.IsPlaying = true
    trilhaAtaque.TimePosition = 0.98
    animador:AtualizarPoseFinal("m4", trilhaAtaque, 1 / 30)
    assert(trilhaAtaque.Speed == 0 and trilhaAtaque.TimePosition < trilhaAtaque.Length)
    assert(trilhaAtaque.IsPlaying, "Manter a pose final sem retornar ao rig em repouso")

    local modelo = Instance.new("Model")
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = modelo
    local reacoes = {}
    local controle: any = setmetatable({
        Modelo = modelo,
        Recompensa = 0,
        AtordoadoAte = 0,
        TerminalAprendizado = true,
        Relogio = os.clock,
        EstaVivo = function()
            return true
        end,
        Executor = {
            -- Ação em curso: a extensão por ReacaoForteAtiva só vale com Executor.Ativo.
            Ativo = true,
            ReagirGolpe = function(_, forte: boolean, direcao: Vector3?)
                table.insert(reacoes, { Forte = forte, Direcao = direcao })
            end,
            ReagirGolpeSobreposto = function() end,
        },
    }, Cerebro)
    controle:ReceberDano(5, { ReacaoForte = false, Direction = Vector3.zAxis })
    controle:ReceberDano(15, { ReacaoForte = true, Direction = Vector3.zAxis })
    assert(#reacoes == 2 and not reacoes[1].Forte and reacoes[2].Forte)
    modelo:SetAttribute("ComboAtivo", true)
    controle:ReceberDano(5, { ReacaoForte = false })
    assert(#reacoes == 2, "Preservar a resistencia a interrupcao durante o combo")
    controle:ReceberDano(5, { ReacaoForte = true })
    assert(
        #reacoes == 3 and reacoes[3].Forte,
        "Golpe forte precisa interromper e empurrar o elemental"
    )
    modelo:SetAttribute("ComboAtivo", false)
    controle.ReacaoForteAtiva = true
    controle.AtordoadoAte = os.clock() + 2
    local prazo = controle.AtordoadoAte
    controle:ReceberDano(5, { ReacaoForte = false })
    assert(#reacoes == 3 and controle.AtordoadoAte >= prazo, "Golpe leve nao corta o levantamento")
    controle:ReceberDano(0)
    assert(#reacoes == 3, "Bloqueio sem dano nao deve disparar reacao")

    local cancelamentos = 0
    local raiz = Instance.new("Part")
    local executor = Executor.Novo({
        Modelo = modelo,
        Movimento = { Raiz = raiz, Parar = function() end },
        PararMovimento = function() end,
        Animador = {
            CancelarClipes = function()
                cancelamentos += 1
            end,
        },
    })
    executor:Cancelar(nil, true)
    assert(cancelamentos == 0, "Transicoes nao devem zerar as trilhas antes do crossfade")
    executor:Cancelar()
    assert(cancelamentos == 1, "Cancelamento definitivo deve liberar as trilhas")
    raiz:Destroy()
    modelo:Destroy()
end

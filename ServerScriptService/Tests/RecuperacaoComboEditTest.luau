--!strict

return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local servicos = script.Parent.Parent.Services:Clone()
    servicos.Name = "TesteRecuperacaoCombo"
    servicos.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte = servicos.CombatService.Source
        fonte = fonte:gsub(
            "local AnimadorAtaquesServidor = [^\n]+",
            "local AnimadorAtaquesServidor = ambiente.Animador"
        )
        fonte = fonte:gsub("local ServicoDash = [^\n]+", "local ServicoDash = ambiente.Dash")
        fonte = fonte:gsub(
            "local InventoryService: any = nil",
            "local InventoryService = ambiente.Inventario"
        )
        fonte =
            fonte:gsub("local RemotoCombate: RemoteEvent", "local RemotoCombate = ambiente.Remoto")
        fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo")
        fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
        servicos.CombatService.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        local definicao =
            require(game.ReplicatedStorage.Shared.Definitions.WeaponDefinitions).ObterPorNivel(1)
        local ambiente: any = { Tempo = 0 }
        local adiados: { any } = {}
        local recuperacoes: { number } = {}
        local notificacoes: { any } = {}
        ambiente.Adiar = function(tempo: number, retorno: () -> ())
            table.insert(adiados, { Prazo = ambiente.Tempo + tempo, Retorno = retorno })
        end
        ambiente.Animador = {
            Reproduzir = function()
                return true
            end,
            Parar = function() end,
            Recuperar = function(_personagem: Model, duracao: number)
                table.insert(recuperacoes, duracao)
            end,
        }
        ambiente.Dash = {
            PermiteAtaque = function()
                return false
            end,
            ObterFimDash = function()
                return nil
            end,
            Liberar = function() end,
        }
        ambiente.Inventario = {
            ObterDefinicaoArmaEquipada = function()
                return definicao
            end,
        }
        ambiente.Remoto = {
            FireAllClients = function() end,
            FireClient = function(_remoto: any, _jogador: any, acao: string, ...: any)
                table.insert(notificacoes, { Acao = acao, Dados = { ... } })
            end,
        }
        local combate = require(servicos.CombatService)(ambiente)
        local personagem = Instance.new("Model")
        personagem.Parent = servicos
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Parent = personagem
        local aoEncerrar: ((boolean) -> ())? = nil
        combate.IniciarHitboxJogador = function(
            _combate: any,
            _jogador: any,
            _frontal: boolean,
            _valido: any,
            _aoAlvo: any,
            retorno: any
        )
            aoEncerrar = retorno
        end

        local function avancar(prazo: number)
            while true do
                table.sort(adiados, function(a, b)
                    return a.Prazo < b.Prazo
                end)
                if #adiados == 0 or adiados[1].Prazo > prazo then
                    break
                end
                local proximo = table.remove(adiados, 1)
                ambiente.Tempo = proximo.Prazo
                proximo.Retorno()
            end
            ambiente.Tempo = prazo
        end
        for indice, acertou in { false, true, false } do
            local atributos: { [string]: any } = {}
            local jogador: any = {
                Parent = game.Players,
                Character = personagem,
                GetAttribute = function(_jogador: any, nome: string)
                    return atributos[nome]
                end,
                SetAttribute = function(_jogador: any, nome: string, valor: any)
                    atributos[nome] = valor
                end,
            }
            local inicio = indice * 10
            for etapa = 1, 4 do
                avancar(inicio + (etapa - 1) * 0.46)
                assert(combate:TentarAtaqueBasico(jogador, Vector3.zAxis, etapa))
                assert(atributos.ComboStage == etapa)
            end
            local fimJanela = inicio + 3 * 0.46 + 0.5
            avancar(fimJanela)
            assert(aoEncerrar, "Quarto golpe deve consultar o resultado da hitbox")
            local encerrar = aoEncerrar :: (boolean) -> ()
            encerrar(acertou)
            local duracao = if acertou then 0.5 else 1.5
            assert(recuperacoes[#recuperacoes] == duracao)
            assert(
                atributos.RecuperandoCombo
                    and humanoide.WalkSpeed == 0
                    and humanoide.JumpPower == 0
                    and humanoide.JumpHeight == 0
            )
            assert(not combate:TentarAtaqueBasico(jogador, Vector3.zAxis, 5))
            combate:DefinirBloqueio(jogador, true)
            assert(not atributos.Bloqueando)
            local aviso = notificacoes[#notificacoes]
            assert(
                aviso.Acao == "RecuperacaoCombo"
                    and aviso.Dados[2] == personagem
                    and aviso.Dados[4] == 4
            )
            avancar(fimJanela + duracao - 0.001)
            assert(atributos.RecuperandoCombo)
            if indice == 3 then
                combate:InterromperJogador(jogador)
                atributos.CombatAction = "Atordoado"
                avancar(fimJanela + duracao + 0.01)
                assert(
                    atributos.CombatAction == "Atordoado",
                    "Fim antigo nao libera uma interrupcao posterior"
                )
            else
                avancar(fimJanela + duracao + 0.01)
                assert(
                    not atributos.RecuperandoCombo
                        and atributos.CombatAction == "Idle"
                        and humanoide.WalkSpeed > 0
                )
                assert(combate:TentarAtaqueBasico(jogador, Vector3.zAxis, 5))
                assert(atributos.ComboStage == 1, "Novo combo comeca pelo primeiro ataque")
            end
        end
        assert(not combate:TentarAtaqueBoneco(personagem), "Modelo sem registro nao pode atacar")
        personagem.Name = "BonecoCombo"
        combate:RegistrarBonecoTreino(personagem)
        local avisosAntes = #notificacoes
        for etapa = 1, 4 do
            avancar(60 + (etapa - 1) * 0.46)
            assert(combate:TentarAtaqueBoneco(personagem))
            assert(
                personagem:GetAttribute("ComboStage") == etapa
                    and personagem:GetAttribute("VarianteAtaque") == "Normal"
            )
        end
        avancar(61.88)
        assert(aoEncerrar)
        local encerrarBoneco = aoEncerrar :: (boolean) -> ()
        encerrarBoneco(false)
        assert(personagem:GetAttribute("RecuperandoCombo") and recuperacoes[#recuperacoes] == 1.5)
        assert(#notificacoes == avisosAntes, "Dummy nao usa FireClient nem finge ser jogador")
        avancar(63.39)
        assert(
            not personagem:GetAttribute("RecuperandoCombo")
                and combate:TentarAtaqueBoneco(personagem)
        )
        combate:LiberarBonecoTreino(personagem)
    end)
    servicos:Destroy()
    assert(sucesso, erro)
end

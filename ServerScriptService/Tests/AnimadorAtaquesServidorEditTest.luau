--!strict

return function()
    local modulo = Instance.new("ModuleScript")
    local fonte = game.ServerScriptService.Services.AnimadorAtaquesServidor.Source
    fonte = fonte:gsub("local Cache = [^\n]+", "local Cache = ambiente.Cache")
    fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
    modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
    modulo.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local carregamentos, reproducoes = 0, 0
        local trilhas: { [string]: any } = {}
        local adiados: { any } = {}
        local ambiente: any = {
            Adiar = function(tempo: number, retorno: any)
                table.insert(adiados, { Tempo = tempo, Retorno = retorno })
            end,
            Cache = {
                Obter = function(_animador: any, identificador: string)
                    if not trilhas[identificador] then
                        carregamentos += 1
                        trilhas[identificador] = {
                            Length = 5 / 6,
                            TimePosition = 0.5,
                            Play = function()
                                reproducoes += 1
                            end,
                            Stop = function() end,
                            AdjustSpeed = function(eu: any, velocidade: number)
                                eu.Velocidade = velocidade
                            end,
                        }
                    end
                    return trilhas[identificador]
                end,
            },
        }
        local personagem: any = {
            FindFirstChildOfClass = function()
                return {
                    FindFirstChildOfClass = function()
                        return {}
                    end,
                }
            end,
        }
        local animador = require(modulo)(ambiente)
        animador.Preparar(personagem)
        assert(carregamentos == 6 and reproducoes == 0, "Preparar nao inicia animacoes")
        assert(animador.Reproduzir(personagem, 1, "Normal"))
        assert(animador.Reproduzir(personagem, 1, "Normal"))
        assert(carregamentos == 6 and reproducoes == 2, "Servidor reutiliza as trilhas preparadas")
        assert(animador.Reproduzir(personagem, 4, "Uppercut"))
        assert(not animador.Reproduzir(personagem, 99, "Normal"))
        animador.Recuperar(personagem, 1.5)
        assert(#adiados == 1 and adiados[1].Tempo == 1.5)
        local configuracao = require(game.ReplicatedStorage.Shared.Config.AnimacoesJogador)
        local trilha = trilhas[configuracao.Finalizadores.Uppercut.Id]
        assert(
            trilha.TimePosition == 0.5
                and math.abs(trilha.Velocidade - math.max(0.8, (5 / 6 - 0.5) / 1.5)) < 0.00001,
            "Erro desacelera o trecho restante sem congelar ou saltar a pose"
        )
        animador.Recuperar(personagem, 0.5)
        assert(
            trilha.TimePosition == 0.5
                and math.abs(trilha.Velocidade - math.max(0.8, (5 / 6 - 0.5) / 0.5)) < 0.00001,
            "Acerto termina a animacao junto com recuperacao curta"
        )
        trilha.Length = 0
        animador.Recuperar(personagem, 1.5)
        assert(trilha.Velocidade > 0, "Duracao configurada cobre Length ainda indisponivel")
        trilha.Length = 5 / 6
        animador.Parar(personagem)
        assert(animador.Reproduzir(personagem, 4, "Uppercut"))
        local parou = false
        trilha.Stop = function()
            parou = true
        end
        for _, adiado in adiados do
            adiado.Retorno()
        end
        assert(not parou, "Callback antigo nao para uma trilha reutilizada pelo cache")
        for _, variante in { "Normal", "Uppercut", "Downslam" } do
            assert(animador.Reproduzir(personagem, 4, variante))
            local definicao = if variante == "Normal"
                then configuracao.Ataques[4]
                else configuracao.Finalizadores[variante]
            local atual = trilhas[definicao.Id]
            atual.TimePosition = 0.5
            atual.Length = 5 / 6
            for _, duracao in { 0.5, 1.5 } do
                animador.Recuperar(personagem, duracao)
                assert(
                    atual.TimePosition + atual.Velocidade * duracao >= atual.Length - 0.00001
                        and atual.Velocidade >= 0.8,
                    "Variantes terminam ate o fim da recuperacao sem camera lenta excessiva"
                )
                assert(atual.Velocidade > 0 and atual.TimePosition == 0.5)
            end
        end
        animador.Parar(personagem)
    end)
    modulo:Destroy()
    assert(sucesso, erro)
end

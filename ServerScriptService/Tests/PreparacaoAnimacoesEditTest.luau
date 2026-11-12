--!strict

-- Executa a fonte real com rede, relogio e Animator substituidos. Nao reproduz animacoes.

return function()
    local temporario = Instance.new("Folder")
    temporario.Name = "TestePreparacaoAnimacoes"
    temporario.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte =
            game:GetService("ReplicatedStorage").Client.Controllers.PreparadorAnimacoes.Source
        fonte = fonte:gsub("local Jogadores = [^\n]+", "local Jogadores = ambiente.Jogadores")
        fonte = fonte:gsub("local Conteudo = [^\n]+", "local Conteudo = ambiente.Conteudo")
        fonte = fonte:gsub("local Cache = [^\n]+", "local Cache = ambiente.Cache")
        fonte = fonte:gsub("task%.", "ambiente.Tarefas.")
        fonte = fonte:gsub("warn%(", "ambiente.Avisar(")
        local modulo = Instance.new("ModuleScript")
        modulo.Name = "PreparadorIsolado"
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        local fabricar = require(modulo)
        local ambiente: any = {
            Tempo = 0,
            Fila = {},
            Atraso = 0,
            Falha = false,
            Comprimento = 1,
            Carregamentos = 0,
            Trilhas = {},
        }

        local function agendar(atraso: number, retorno: any, ...: any)
            table.insert(ambiente.Fila, {
                Prazo = ambiente.Tempo + atraso,
                Rotina = if typeof(retorno) == "thread" then retorno else coroutine.create(retorno),
                Argumentos = table.pack(...),
            })
        end
        ambiente.Tarefas = {
            spawn = function(retorno: any, ...: any)
                agendar(0, retorno, ...)
            end,
            defer = function(retorno: any, ...: any)
                agendar(0, retorno, ...)
            end,
            delay = agendar,
            wait = function(intervalo: number)
                return coroutine.yield(intervalo)
            end,
        }

        local function avancar(prazo: number)
            for _ = 1, 2000 do
                table.sort(ambiente.Fila, function(a, b)
                    return a.Prazo < b.Prazo
                end)
                local proximo = ambiente.Fila[1]
                if not proximo or proximo.Prazo > prazo then
                    ambiente.Tempo = prazo
                    return
                end
                table.remove(ambiente.Fila, 1)
                ambiente.Tempo = proximo.Prazo
                local executou, atraso = coroutine.resume(
                    proximo.Rotina,
                    table.unpack(proximo.Argumentos, 1, proximo.Argumentos.n)
                )
                assert(executou, tostring(atraso))
                if coroutine.status(proximo.Rotina) ~= "dead" then
                    agendar(atraso or 0, proximo.Rotina)
                end
            end
            error("Agendamento excedeu o limite do teste")
        end

        local function criarEvento()
            local evento: any = { Retornos = {} }

            function evento:Connect(retorno: any)
                table.insert(self.Retornos, retorno)
            end

            function evento:Disparar(...: any)
                for _, retorno in self.Retornos do
                    retorno(...)
                end
            end
            return evento
        end
        local jogador: any = { CharacterAdded = criarEvento(), CharacterRemoving = criarEvento() }
        local interface = Instance.new("Folder")
        interface.Parent = temporario

        function jogador:WaitForChild(_nome: string)
            return interface
        end
        ambiente.Jogadores = { LocalPlayer = jogador }
        ambiente.Avisar = function(_texto: string) end
        ambiente.Conteudo = {
            PreloadAsync = function(_conteudo: any, objetos: { Animation }, retorno: any)
                local vistos: { [string]: boolean } = {}
                for _, objeto in objetos do
                    assert(not vistos[objeto.AnimationId], "Catalogo deve eliminar IDs repetidos")
                    vistos[objeto.AnimationId] = true
                end
                assert(#objetos >= 20, "Preparacao deve incluir movimento, ataques, estados e dash")
                if ambiente.Atraso > 0 then
                    coroutine.yield(ambiente.Atraso)
                end
                retorno(
                    objetos[1].AnimationId,
                    if ambiente.Falha
                        then Enum.AssetFetchStatus.Failure
                        else Enum.AssetFetchStatus.Success
                )
            end,
        }
        ambiente.Cache = {
            Liberar = function(_animador: any)
                ambiente.Trilhas = {}
            end,
            Obter = function(_animador: any, identificador: string, _nome: string)
                if not ambiente.Trilhas[identificador] then
                    ambiente.Carregamentos += 1
                    ambiente.Trilhas[identificador] = { Length = ambiente.Comprimento }
                end
                return ambiente.Trilhas[identificador]
            end,
        }

        local function criarPersonagem(): any
            local animador: any = {
                IsA = function()
                    return true
                end,
            }
            local humanoide: any = {
                IsA = function()
                    return true
                end,
                WaitForChild = function()
                    return animador
                end,
                FindFirstChildOfClass = function()
                    return animador
                end,
            }
            return {
                Parent = true,
                WaitForChild = function()
                    return humanoide
                end,
                FindFirstChildOfClass = function()
                    return humanoide
                end,
            }
        end
        local preparador = fabricar(ambiente)
        preparador.Iniciar()
        local primeiro = criarPersonagem()
        jogador.CharacterAdded:Disparar(primeiro)
        assert(not preparador.EstaPronto(primeiro), "Entrada deve aguardar a carga inicial")
        avancar(0)
        assert(preparador.EstaPronto(primeiro))
        avancar(16)
        assert(
            preparador.EstaPronto(primeiro),
            "Prazo antigo nao pode desfazer uma carga concluida"
        )
        jogador.CharacterRemoving:Disparar(primeiro)
        assert(not preparador.EstaPronto(primeiro))
        local segundo = criarPersonagem()
        ambiente.Atraso = 20
        jogador.CharacterAdded:Disparar(segundo)
        avancar(31)
        assert(not preparador.EstaPronto(segundo), "Timeout nao libera combate")
        local painel = interface.PreparacaoAnimacoes
        assert(painel.Enabled and painel:FindFirstChildOfClass("TextButton").Visible)
        ambiente.Atraso = 0
        ambiente.Falha = true
        ambiente.Comprimento = 0
        preparador.Preparar(segundo)
        avancar(31)
        assert(not preparador.EstaPronto(segundo), "Falha com trilhas vazias nao libera combate")
        ambiente.Falha = false
        ambiente.Comprimento = 0
        preparador.Preparar(segundo)
        avancar(31.1)
        assert(
            not preparador.EstaPronto(segundo),
            "PreloadAsync sozinho nao garante trilhas prontas"
        )
        for _, trilha in ambiente.Trilhas do
            trilha.Length = 1
        end
        avancar(31.2)
        assert(preparador.EstaPronto(segundo), "Nova tentativa deve poder concluir")
        avancar(60)
        assert(
            preparador.EstaPronto(segundo),
            "Carga atrasada da tentativa anterior nao altera a atual"
        )
        assert(not preparador.EstaPronto(primeiro), "Respawn invalida o personagem anterior")
        ambiente.Falha = true
        preparador.Preparar(segundo)
        avancar(60)
        assert(
            preparador.EstaPronto(segundo),
            "Preload transitorio nao bloqueia trilhas ja carregadas pelo Animator"
        )
        assert(not painel.Enabled and painel:GetAttribute("QuantidadeAnimacoesPendentes") == 0)
        jogador.CharacterRemoving:Disparar(segundo)
        avancar(60)
        ambiente.Comprimento = 0
        local terceiro = criarPersonagem()
        jogador.CharacterAdded:Disparar(terceiro)
        avancar(76)
        assert(not preparador.EstaPronto(terceiro), "Sem trilhas reais, tela de falha permanece")
        assert(
            painel.Enabled and painel:GetAttribute("QuantidadeAnimacoesPendentes") >= 20,
            "Timeout identifica os assets que ainda nao carregaram"
        )
    end)
    temporario:Destroy()
    assert(sucesso, erro)
end

--!strict

return function()
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte = game.ServerScriptService.Services.ServicoHitboxes.Source
        fonte = fonte:gsub("local Mundo = [^\n]+", "local Mundo = ambiente.Mundo")
        fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
        fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo"):gsub("task.delay%(", "ambiente.Adiar(")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = pasta
        local atualizar: (() -> ())? = nil
        local presentes: { BasePart } = {}
        local consultas = 0
        local ambiente: any = { Tempo = 0, Adiar = function() end }
        ambiente.Ciclo = {
            IsStudio = function()
                return false
            end,
            Heartbeat = {
                Connect = function(_eu: any, retorno: any)
                    atualizar = retorno
                    return {
                        Disconnect = function()
                            atualizar = nil
                        end,
                    }
                end,
            },
        }
        ambiente.Mundo = {
            GetPartBoundsInBox = function(_eu: any, quadro: CFrame, tamanho: Vector3)
                consultas += 1
                local partes = {}
                for _, parte in presentes do
                    local posicao = quadro:PointToObjectSpace(parte.Position)
                    if
                        math.abs(posicao.X) <= tamanho.X / 2 + 0.05
                        and math.abs(posicao.Y) <= tamanho.Y / 2 + 0.05
                        and math.abs(posicao.Z) <= tamanho.Z / 2 + 0.05
                    then
                        table.insert(partes, parte)
                    end
                end
                return partes
            end,
        }
        local servico = require(modulo)(ambiente)
        local atacante = Instance.new("Model")
        atacante.Parent = pasta
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Parent = atacante

        local function alvo(posicao: Vector3): BasePart
            local modelo = Instance.new("Model")
            modelo.Parent = pasta
            Instance.new("Humanoid").Parent = modelo
            local parte = Instance.new("Part")
            parte.Size = Vector3.one * 0.1
            parte.Position = posicao
            parte.Parent = modelo
            return parte
        end

        local function avancar(tempo: number)
            ambiente.Tempo = tempo
            assert(atualizar)
            local retorno = atualizar :: () -> ()
            retorno()
        end
        for _, quadros in { 30, 60, 144 } do
            for _, graus in { 90, 180, 360 } do
                ambiente.Tempo = 0
                raiz.CFrame = CFrame.identity
                local angulo = math.rad(graus / 2)
                local parte = alvo((CFrame.Angles(0, angulo, 0) * CFrame.new(0, 0, -4)).Position)
                presentes = { parte, parte }
                local acertos = 0
                local registro = servico.Iniciar(atacante, {
                    Tamanho = Vector3.one * 0.4,
                    Deslocamento = CFrame.new(0, 0, -4),
                    Duracao = 0.3,
                }, function()
                    return true
                end, function()
                    acertos += 1
                    return true
                end)
                local tempo = 0
                while tempo < 0.29 do
                    tempo = math.min(0.29, tempo + 1 / quadros)
                    raiz.CFrame = CFrame.Angles(0, math.rad(graus) * tempo / 0.29, 0)
                    avancar(tempo)
                end
                assert(acertos == 1, "Arco detecta alvo entre consultas sem duplicar dano")
                assert(registro)
                registro.Encerrar()
            end
        end
        for _, quadros in { 30, 60, 144 } do
            ambiente.Tempo = 0
            raiz.CFrame = CFrame.identity
            presentes = { alvo(Vector3.new(1.1, 0, -4)), alvo(Vector3.new(3.1, 0, -4)) }
            local acertos = 0
            local registro = servico.Iniciar(
                atacante,
                { Tamanho = Vector3.one * 0.4, Deslocamento = CFrame.new(0, 0, -4), Duracao = 0.12 },
                function()
                    return true
                end,
                function()
                    acertos += 1
                    return true
                end
            )
            local tempo = 0
            while tempo < 0.1 do
                tempo = math.min(0.1, tempo + 1 / quadros)
                raiz.CFrame = CFrame.new(60 * tempo, 0, 0)
                avancar(tempo)
            end
            assert(
                acertos == 2,
                "Deslocamento durante frontal encontra multiplos alvos em qualquer FPS"
            )
            assert(registro)
            registro.Encerrar()
            ambiente.Tempo = 0
            raiz.CFrame = CFrame.identity
            presentes = {}
            acertos = 0
            for _, graus in { 0, 90, 180, 270 } do
                table.insert(
                    presentes,
                    alvo((CFrame.Angles(0, math.rad(graus), 0) * CFrame.new(0, 0, -4)).Position)
                )
            end
            local giro = servico.Iniciar(
                atacante,
                { Tamanho = Vector3.one * 0.4, Deslocamento = CFrame.new(0, 0, -4), Duracao = 0.3 },
                function()
                    return true
                end,
                function()
                    acertos += 1
                    return true
                end
            )
            tempo = 0
            while tempo < 0.29 do
                tempo = math.min(0.29, tempo + 1 / quadros)
                raiz.CFrame = CFrame.Angles(0, math.pi * 2 * tempo / 0.29, 0)
                avancar(tempo)
            end
            assert(acertos == 4, "Volta completa acerta cada alvo uma unica vez")
            assert(giro)
            giro.Encerrar()
        end
        ambiente.Tempo = 0
        raiz.CFrame = CFrame.identity
        local primeiro = alvo(Vector3.new(1, 0, -4))
        local segundo = alvo(Vector3.new(2, 0, -4))
        local bloqueado = alvo(Vector3.new(3, 0, -4))
        presentes = { primeiro, primeiro, segundo, bloqueado }
        local acertos, contatosBloqueados = 0, 0
        local resultado: boolean? = nil
        local registro = servico.Iniciar(
            atacante,
            { Tamanho = Vector3.one * 0.4, Deslocamento = CFrame.new(0, 0, -4), Duracao = 0.12 },
            function()
                return true
            end,
            function(modelo: Model)
                if modelo == bloqueado.Parent then
                    contatosBloqueados += 1
                    return false
                end
                acertos += 1
                return true
            end,
            function(acertou: boolean)
                resultado = acertou
            end
        )
        raiz.CFrame = CFrame.new(4, 0, 0)
        avancar(0.05)
        avancar(0.06)
        assert(
            acertos == 2 and contatosBloqueados == 1,
            "Multiplos alvos e bloqueios sao deduplicados"
        )
        assert(registro)
        registro.Encerrar()
        assert(resultado == true)
        -- Nem teleporte nem intervalo grande podem varrer o espaco intermediario.
        for _, intervalo in { 0.01, 0.16 } do
            ambiente.Tempo = 0
            raiz.CFrame = CFrame.identity
            acertos = 0
            presentes = { alvo(Vector3.new(10, 0, -4)) }
            local teste = servico.Iniciar(
                atacante,
                { Tamanho = Vector3.one * 0.2, Deslocamento = CFrame.new(0, 0, -4), Duracao = 0.3 },
                function()
                    return true
                end,
                function()
                    acertos += 1
                    return true
                end
            )
            consultas = 0
            raiz.CFrame = CFrame.new(if intervalo == 0.01 then 100 else 20, 0, 0)
            avancar(intervalo)
            assert(acertos == 0 and consultas == 1, "Descontinuidade consulta somente destino")
            assert(teste)
            teste.Encerrar()
        end
        ambiente.Tempo = 0
        raiz.CFrame = CFrame.identity
        presentes = {}
        acertos = 0
        local teste = servico.Iniciar(
            atacante,
            { Tamanho = Vector3.one * 0.2, Deslocamento = CFrame.new(0, 0, -4), Duracao = 0.12 },
            function()
                return true
            end,
            function()
                acertos += 1
                return true
            end
        )
        raiz.CFrame = CFrame.new(4, 0, 0)
        avancar(0.05)
        presentes = { alvo(Vector3.new(1, 0, -4)) }
        avancar(0.06)
        assert(acertos == 0, "Alvo novo nao recebe dano de trajetoria antiga")
        presentes = { alvo(Vector3.new(4, 0, -4)) }
        avancar(0.12)
        assert(acertos == 0 and teste and teste.Caixa.Parent == nil, "Fim da janela nao causa dano")
    end)
    pasta:Destroy()
    assert(sucesso, erro)
end

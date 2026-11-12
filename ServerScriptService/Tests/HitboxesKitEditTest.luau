--!strict

return function()
    local temporario = Instance.new("Folder")
    temporario.Name = "TesteHitboxesKit"
    temporario.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local configuracao =
            require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoAtaques)
        assert(
            configuracao.TamanhoBasico.X == configuracao.TamanhoDash.X
                and configuracao.TamanhoBasico.Y == configuracao.TamanhoDash.Y
        )
        assert(
            configuracao.TamanhoBasico.Z == 5 and configuracao.DeslocamentoBasico.Position.Z == -2.5,
            "M1 cobre de zero a cinco studs a frente"
        )
        assert(
            math.abs(configuracao.TamanhoDash.Z - 3.674789) < 0.00001,
            "Alcance do frontal permanece preservado"
        )
        local fonte = game.ServerScriptService.Services.ServicoHitboxes.Source
        fonte = fonte:gsub("local Mundo = [^\n]+", "local Mundo = ambiente.Mundo")
        fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
        fonte = fonte:gsub("os.clock%(%)", "ambiente.Tempo")
        fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        local consultar: (() -> ())? = nil
        local presentes: { BasePart } = {}
        local desconectou = false
        local adiados = {}
        local ambiente: any = {
            Tempo = 0,
            Adiar = function(_tempo: number, retorno: any)
                table.insert(adiados, retorno)
            end,
        }
        ambiente.Mundo = {
            GetPartBoundsInBox = function()
                return presentes
            end,
        }
        ambiente.Ciclo = {
            IsStudio = function()
                return true
            end,
            Heartbeat = {
                Connect = function(_evento: any, retorno: () -> ())
                    consultar = retorno
                    return {
                        Disconnect = function()
                            desconectou = true
                        end,
                    }
                end,
            },
        }
        local servico = require(modulo)(ambiente)
        local atacante = Instance.new("Model")
        atacante.Parent = temporario
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.CFrame = CFrame.new(10, 20, 30)
        raiz.Parent = atacante
        local alvo = Instance.new("Model")
        alvo.Parent = temporario
        Instance.new("Humanoid").Parent = alvo
        local torso = Instance.new("Part")
        torso.Parent = alvo
        local valida = true
        local impactos = 0
        local resultado: boolean? = nil
        local registro = servico.Iniciar(atacante, {
            Tamanho = configuracao.TamanhoBasico,
            Deslocamento = configuracao.DeslocamentoBasico,
            Duracao = 0.3,
        }, function()
            return valida
        end, function(encontrado: Model)
            assert(encontrado == alvo)
            impactos += 1
            return true
        end, function(acertou: boolean)
            resultado = acertou
        end)
        assert(registro and impactos == 0)
        assert(
            (registro.Caixa.Position - (raiz.CFrame * configuracao.DeslocamentoBasico).Position).Magnitude
                < 0.0001
        )
        local vinculo = registro.Caixa.VinculoHitbox
        assert(
            vinculo.Part0 == raiz
                and vinculo.Part1 == registro.Caixa
                and vinculo.C0 == configuracao.DeslocamentoBasico
        )
        assert(
            not registro.Caixa.Anchored
                and registro.Caixa.Massless
                and not registro.Caixa.CanCollide
        )
        assert(not registro.Caixa.CanTouch and not registro.Caixa.CanQuery)
        presentes = { torso, torso }
        assert(consultar)
        local avancar = consultar :: () -> ()
        avancar()
        avancar()
        assert(impactos == 1, "Contato repetido nao pode duplicar dano")
        valida = false
        avancar()
        assert(
            desconectou and registro.Caixa.Parent == nil and resultado == true,
            "Interrupcao limpa a consulta"
        )
        adiados[1]()
        assert(impactos == 1, "Timer antigo nao reaplica dano")
        -- O frontal usa a orientacao validada, mesmo antes da raiz replicar o giro.
        valida = true
        presentes = {}
        ambiente.Tempo = 1
        local frenteValidada = Vector3.xAxis
        local quadroConsultado = CFrame.identity
        ambiente.Mundo.GetPartBoundsInBox = function(_eu: any, quadro: CFrame)
            quadroConsultado = quadro
            return presentes
        end
        local frontal = servico.Iniciar(atacante, {
            Tamanho = configuracao.TamanhoDash,
            Deslocamento = configuracao.DeslocamentoDash,
            Duracao = 0.12,
            ObterFrente = function()
                return frenteValidada
            end,
        }, function()
            return valida
        end, function()
            impactos += 1
            return true
        end)
        assert(frontal and quadroConsultado.LookVector:Dot(frenteValidada) > 0.999)
        local posicaoRaiz = raiz.Position
        frenteValidada = -Vector3.zAxis
        assert(consultar)
        local atualizarFrontal = consultar :: () -> ()
        atualizarFrontal()
        assert(
            quadroConsultado.LookVector:Dot(frenteValidada) > 0.999 and raiz.Position == posicaoRaiz
        )
        presentes = { torso, torso }
        atualizarFrontal()
        atualizarFrontal()
        assert(impactos == 2, "Giro do frontal nao duplica acertos")
        frontal.Encerrar()
        -- Consulta real do motor, em um WorldModel isolado e sem simular fisica.
        local cenario = Instance.new("WorldModel")
        cenario.Parent = temporario
        local caixaReal = Instance.new("Part")
        caixaReal.Size = configuracao.TamanhoBasico
        caixaReal.CFrame = configuracao.DeslocamentoBasico
        caixaReal.Anchored = true
        caixaReal.CanCollide = false
        caixaReal.CanQuery = false
        caixaReal.Parent = cenario
        local frente = Instance.new("Part")
        frente.Anchored = true
        frente.Size = Vector3.one
        frente.Position = Vector3.new(0, 0, -5)
        frente.Parent = cenario
        local costas = frente:Clone()
        costas.Position = Vector3.new(0, 0, 5)
        costas.Parent = cenario
        local parametros = OverlapParams.new()
        local encontrados = cenario:GetPartsInPart(caixaReal, parametros)
        assert(
            table.find(encontrados, frente) and not table.find(encontrados, costas),
            "Caixa consulta a frente, mesmo com CanQuery=false"
        )
        local limite = frente:Clone()
        limite.Size = Vector3.one * 0.1
        limite.Position = Vector3.new(0, 0, -4.9)
        limite.Parent = cenario
        local distante = limite:Clone()
        distante.Position = Vector3.new(0, 0, -5.1)
        distante.Parent = cenario
        local lateral = limite:Clone()
        lateral.Position = Vector3.new(3, 0, -4)
        lateral.Parent = cenario
        encontrados = cenario:GetPartsInPart(caixaReal, parametros)
        assert(
            table.find(encontrados, limite) and not table.find(encontrados, distante),
            "M1 atinge ate a borda de cinco studs"
        )
        assert(not table.find(encontrados, lateral), "Aumentar profundidade nao alarga o M1")
    end)
    temporario:Destroy()
    assert(sucesso, erro)
end

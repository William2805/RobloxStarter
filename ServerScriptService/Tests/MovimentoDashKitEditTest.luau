--!strict

return function()
    local temporario = Instance.new("Folder")
    temporario.Parent = game.ServerStorage
    local movimento: any = nil
    local desaceleracao = require(game.ReplicatedStorage.Shared.Combat.DesaceleracaoCombate)
    local estadoTrava = require(game.ReplicatedStorage.Client.Controllers.EstadoTravaCamera)
    local personagem = Instance.new("Model")
    personagem.Parent = temporario
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = personagem
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Position = Vector3.new(0, 5, 0)
    raiz.Parent = personagem
    local sucesso, erro = pcall(function()
        local fonte = game.ReplicatedStorage.Client.Controllers.MovimentoDash.Source
        for _, nome in { "Ciclo", "Mundo", "Jogadores", "Animador" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        local passo: any = nil
        local bloqueado = false
        local ambiente: any = { Tempo = 0 }
        ambiente.Ciclo = {
            PreSimulation = {
                Connect = function(_eu: any, retorno: any)
                    passo = retorno
                    return {
                        Disconnect = function()
                            passo = nil
                        end,
                    }
                end,
            },
        }
        ambiente.Mundo = {
            GetServerTimeNow = function()
                return ambiente.Tempo
            end,
            CurrentCamera = { CFrame = CFrame.identity },
            Blockcast = function()
                return if bloqueado then { Normal = Vector3.xAxis } else nil
            end,
        }
        ambiente.Jogadores = {
            LocalPlayer = {
                Character = personagem,
                GetAttribute = function()
                    return false
                end,
            },
        }
        ambiente.Animador = { Parar = function() end }
        movimento = require(modulo)(ambiente)

        local function avancar(tempo: number)
            ambiente.Tempo = tempo
            assert(passo)
            passo(1 / 60)
        end
        local posicao = raiz.Position
        for _, modalidade in { "Direita", "Esquerda" } do
            ambiente.Tempo = 0
            ambiente.Mundo.CurrentCamera = { CFrame = CFrame.identity }
            local sinal = if modalidade == "Direita" then 1 else -1
            raiz.AssemblyLinearVelocity = Vector3.new(0, 23, 0)
            movimento.Iniciar(personagem, modalidade, 0, 1, Vector3.xAxis * sinal)
            avancar(0.1)
            local impulso = raiz:FindFirstChild("ImpulsoDash") :: LinearVelocity
            assert(
                impulso
                    and impulso.Enabled
                    and (impulso.PlaneVelocity - Vector2.new(55 * sinal, 0)).Magnitude < 0.001
            )
            local alinhamento = raiz:FindFirstChild("OrientacaoDash") :: AlignOrientation
            assert(alinhamento and not humanoide.AutoRotate)
            ambiente.Mundo.CurrentCamera.CFrame = CFrame.Angles(0, math.pi / 2, 0)
            avancar(0.12)
            local identificador, direcao = movimento.ObterDirecaoDesejada()
            assert(identificador == 1 and direcao)
            assert(
                direcao:Dot(Vector3.xAxis * sinal) < 0.999
                    and direcao:Dot(ambiente.Mundo.CurrentCamera.CFrame.RightVector * sinal)
                        < 0.999,
                "Curva avanca gradualmente sem inverter velocidade em um quadro"
            )
            assert(
                raiz.Position == posicao and raiz.AssemblyLinearVelocity == Vector3.new(0, 23, 0),
                "Controladores nao reescrevem posicao nem velocidade a cada quadro"
            )
            assert(
                alinhamento.CFrame.LookVector:Dot(ambiente.Mundo.CurrentCamera.CFrame.LookVector)
                    < 0.999
            )
            ambiente.Mundo.CurrentCamera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.yAxis)
            avancar(0.14)
            assert(
                impulso.PlaneVelocity.Magnitude <= 55.001,
                "Camera vertical nao amplifica o impulso"
            )
            avancar(0.3)
            assert(impulso.PlaneVelocity.Magnitude < 15, "Parada lateral ocorre antes do fim")
            avancar(0.36)
            assert(
                not raiz:FindFirstChild("ImpulsoDash")
                    and not raiz:FindFirstChild("OrientacaoDash")
                    and humanoide.AutoRotate
            )
            assert(
                not raiz:FindFirstChild("DesaceleracaoCombate"),
                "Fim lateral nao acrescenta outra cauda"
            )
        end
        ambiente.Tempo = 1
        ambiente.Mundo.CurrentCamera = { CFrame = CFrame.identity }
        movimento.Iniciar(personagem, "Frente", 1, 2, Vector3.new(0, 0, -1))
        avancar(1.1)
        local impulso = raiz:FindFirstChild("ImpulsoDash") :: LinearVelocity
        assert(math.abs(impulso.PlaneVelocity.Magnitude - 75) < 0.001)
        avancar(1.29)
        assert(math.abs(impulso.PlaneVelocity.Magnitude - 22) < 0.001)
        raiz.AssemblyLinearVelocity = Vector3.new(0, -12, -22)
        movimento.FinalizarFrontal(personagem)
        assert(
            raiz:FindFirstChild("ImpulsoDash") and not raiz:FindFirstChild("DesaceleracaoCombate"),
            "Contato conserva o controlador durante frenagem"
        )
        local alinhamento = raiz:FindFirstChild("OrientacaoDash") :: AlignOrientation
        ambiente.Mundo.CurrentCamera.CFrame = CFrame.Angles(0, math.pi / 2, 0)
        avancar(1.33)
        assert(impulso.PlaneVelocity.Magnitude < 22 and impulso.PlaneVelocity.Magnitude > 0)
        movimento.FinalizarFrontal(personagem)
        avancar(1.46)
        assert(
            not raiz:FindFirstChild("ImpulsoDash")
                and raiz:FindFirstChild("OrientacaoDash") == alinhamento
        )
        assert(not humanoide.AutoRotate and personagem:GetAttribute("OrientacaoDashAtiva"))
        local identificador, direcao = movimento.ObterDirecaoDesejada()
        assert(
            identificador == 2 and direcao and direcao:Dot(Vector3.xAxis) < -0.1,
            "Golpe continua atualizando direcao"
        )
        movimento.RecuperarFrontal(personagem)
        avancar(1.6)
        assert(raiz:FindFirstChild("OrientacaoDash"), "Recuperacao mantem o mesmo controlador")
        movimento.Parar(false)
        assert(humanoide.AutoRotate and not personagem:GetAttribute("OrientacaoDashAtiva"))
        assert(
            not raiz:FindFirstChild("DesaceleracaoCombate"),
            "Encerramento frontal nao acrescenta outra cauda"
        )
        assert(raiz.AssemblyLinearVelocity.Y == -12)
        desaceleracao.Parar(personagem)
        ambiente.Tempo = 2
        movimento.Iniciar(personagem, "Frente", 2, 3, Vector3.new(0, 0, -1))
        bloqueado = true
        avancar(2.1)
        impulso = raiz:FindFirstChild("ImpulsoDash") :: LinearVelocity
        assert(
            not impulso.Enabled and raiz.AssemblyLinearVelocity == Vector3.new(0, -12, 0),
            "Parede para horizontal sem alterar queda"
        )
        avancar(2.2)
        assert(not impulso.Enabled)
        movimento.Parar(true)
        for _, momento in { 0.1, 0.2, 0.29 } do
            ambiente.Tempo = 3
            bloqueado = false
            ambiente.Mundo.CurrentCamera.CFrame = CFrame.identity
            movimento.Iniciar(personagem, "Frente", 3, 4, -Vector3.zAxis)
            avancar(3 + momento)
            local velocidade = if momento == 0.1 then 75 else 22
            raiz.AssemblyLinearVelocity = Vector3.new(0, -12, -velocidade)
            movimento.FinalizarFrontal(personagem)
            avancar(3 + momento)
            local propulsao = raiz:FindFirstChild("ImpulsoDash") :: LinearVelocity
            assert(
                math.abs(propulsao.PlaneVelocity.Magnitude - velocidade) < 0.001,
                "Contato inicia na velocidade existente"
            )
            movimento.FinalizarFrontal(personagem)
            avancar(3 + momento + 0.17)
            assert(not raiz:FindFirstChild("ImpulsoDash"), "Evento repetido nao reinicia frenagem")
            assert(raiz.AssemblyLinearVelocity.Y == -12)
            movimento.Parar(true)
        end
        ambiente.Tempo = 4
        humanoide.AutoRotate = false
        movimento.Iniciar(personagem, "Frente", 4, 5, -Vector3.zAxis)
        avancar(4.5)
        assert(
            raiz:FindFirstChild("OrientacaoDash"),
            "Fim natural conserva giro ate fim autoritativo"
        )
        movimento.Parar(true)
        assert(not humanoide.AutoRotate, "Respeita AutoRotate anterior")
        humanoide.AutoRotate = true
        personagem:SetAttribute("RotacaoAutomaticaAnteriorCamera", true)
        humanoide.AutoRotate = false
        ambiente.Tempo = 4.6
        movimento.Iniciar(personagem, "Frente", 4.6, 7, -Vector3.zAxis)
        personagem:SetAttribute("RotacaoAutomaticaAnteriorCamera", nil)
        movimento.Parar(true)
        assert(humanoide.AutoRotate, "Dash restaura estado anterior a posse da camera")
        humanoide.AutoRotate = true
        ambiente.Tempo = 5
        estadoTrava.DefinirPersonagem(personagem)
        movimento.Iniciar(personagem, "Direita", 5, 8, Vector3.xAxis)
        avancar(5.1)
        local orientacao = raiz:FindFirstChild("OrientacaoDash") :: AlignOrientation
        assert(not orientacao.Enabled, "Dash cede orientacao ao shift lock")
        estadoTrava.DefinirPersonagem(nil)
        avancar(5.12)
        assert(orientacao.Enabled, "Desligar shift lock durante dash retoma alinhador")
        estadoTrava.DefinirPersonagem(personagem)
        avancar(5.14)
        movimento.Parar(true)
        assert(not humanoide.AutoRotate, "Fim do dash nao libera rotacao controlada pela camera")
        estadoTrava.DefinirPersonagem(nil)
        humanoide.AutoRotate = true
        for _, motivo in { "Morte", "Troca", "Atordoado", "TempoLimite" } do
            ambiente.Tempo = 5
            movimento.Iniciar(personagem, "Frente", 5, 6, -Vector3.zAxis)
            if motivo == "Morte" then
                humanoide.Health = 0
            elseif motivo == "Troca" then
                ambiente.Jogadores.LocalPlayer.Character = nil
            elseif motivo == "Atordoado" then
                ambiente.Jogadores.LocalPlayer.GetAttribute = function(_eu: any, nome: string)
                    return nome == "Atordoado"
                end
            end
            avancar(if motivo == "TempoLimite" then 7 else 5.1)
            assert(
                not raiz:FindFirstChild("OrientacaoDash") and not raiz:FindFirstChild("ImpulsoDash")
            )
            humanoide.Health = 100
            humanoide.AutoRotate = true
            ambiente.Jogadores.LocalPlayer.Character = personagem
            ambiente.Jogadores.LocalPlayer.GetAttribute = function()
                return false
            end
        end
    end)
    if movimento then
        movimento.Parar(true)
    end
    estadoTrava.DefinirPersonagem(nil)
    desaceleracao.Parar(personagem)
    temporario:Destroy()
    assert(sucesso, erro)
end

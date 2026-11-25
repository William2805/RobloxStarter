--!strict

return function()
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local controlador: any = nil
    local estadoTrava = require(game.ReplicatedStorage.Client.Controllers.EstadoTravaCamera)
    local sucesso, erro = pcall(function()
        local personagem = Instance.new("Model")
        personagem.Parent = pasta
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Position = Vector3.new(3, 7, 9)
        raiz.Parent = personagem
        local ferramenta = Instance.new("Tool")
        ferramenta.Parent = personagem
        local atributos: { [string]: any } = {}
        local passo: ((number) -> ())? = nil
        local enviados = 0
        local ultimaDirecao = Vector3.zero
        local ambiente: any = { Tempo = 0 }
        ambiente.Jogadores = {
            LocalPlayer = {
                Character = personagem,
                GetAttribute = function(_eu: any, nome: string)
                    return atributos[nome]
                end,
            },
        }
        ambiente.Mundo = {
            CurrentCamera = { CFrame = CFrame.Angles(0, math.pi / 2, 0) },
            GetServerTimeNow = function()
                return ambiente.Tempo
            end,
        }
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
        ambiente.Remoto = {
            FireServer = function(_eu: any, acao: string, direcao: Vector3, geracao: number)
                assert(acao == "AjustarMiraAtaque" and geracao == 7)
                enviados += 1
                ultimaDirecao = direcao
            end,
        }
        local fonte = game.ReplicatedStorage.Client.Controllers.ControladorMiraAtaque.Source
        -- "local Remoto" ocupa varias linhas no modulo; troca o bloco inteiro antes do loop.
        fonte = fonte:gsub("local Remoto = %(.-%) :: RemoteEvent%?", "local Remoto = ambiente.Remoto")
        for _, nome in { "Ciclo", "Mundo", "Jogadores", "Remoto" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = pasta
        controlador = require(modulo)(ambiente)

        local function avancar(tempo: number, intervalo: number?)
            ambiente.Tempo = tempo
            assert(passo)
            local retorno = passo :: (number) -> ()
            retorno(intervalo or 1 / 60)
        end
        local posicao = raiz.Position
        raiz.AssemblyLinearVelocity = Vector3.new(0, -12, 0)
        controlador.Iniciar(personagem, nil, 0, 0.5)
        avancar(0.01)
        local alinhamento = raiz:FindFirstChild("OrientacaoMiraAtaque") :: AlignOrientation
        assert(alinhamento and not humanoide.AutoRotate and enviados == 0)
        assert(
            alinhamento.CFrame.LookVector:Dot(ambiente.Mundo.CurrentCamera.CFrame.LookVector)
                < 0.999
        )
        controlador.Iniciar(personagem, 7, 0, 0.5)
        avancar(0.06, 0.05)
        assert(enviados == 1 and ultimaDirecao:Dot(-Vector3.xAxis) > 0.999)
        controlador.Iniciar(personagem, 7, 0, 0.5)
        assert(
            raiz:FindFirstChild("OrientacaoMiraAtaque") == alinhamento,
            "Confirmacao repetida nao reinicia controlador"
        )
        ambiente.Mundo.CurrentCamera.CFrame = CFrame.lookAt(Vector3.zero, Vector3.yAxis)
        avancar(0.12, 0.06)
        assert(
            ultimaDirecao.Magnitude > 0.999 and math.abs(ultimaDirecao.Y) < 0.001,
            "Camera vertical conserva direcao horizontal"
        )
        assert(raiz.Position == posicao and raiz.AssemblyLinearVelocity.Y == -12)
        controlador.CederRotacao(personagem)
        assert(not raiz:FindFirstChild("OrientacaoMiraAtaque") and humanoide.AutoRotate)
        personagem:SetAttribute("OrientacaoDashAtiva", true)
        humanoide.AutoRotate = false
        avancar(0.18, 0.06)
        assert(
            not raiz:FindFirstChild("OrientacaoMiraAtaque") and not humanoide.AutoRotate,
            "Dash conserva posse do giro"
        )
        personagem:SetAttribute("OrientacaoDashAtiva", false)
        humanoide.AutoRotate = true
        avancar(0.24, 0.06)
        assert(raiz:FindFirstChild("OrientacaoMiraAtaque"))
        controlador.Parar()
        assert(humanoide.AutoRotate and not personagem:GetAttribute("OrientacaoMiraAtiva"))
        humanoide.AutoRotate = false
        controlador.Iniciar(personagem, nil, 0.24, 0.5)
        avancar(0.25)
        controlador.Parar()
        assert(not humanoide.AutoRotate, "Respeita AutoRotate previamente desativado")
        humanoide.AutoRotate = true
        controlador.Iniciar(personagem, nil, 0.3, 0.5)
        estadoTrava.DefinirPersonagem(personagem)
        avancar(0.31)
        alinhamento = raiz:FindFirstChild("OrientacaoMiraAtaque") :: AlignOrientation
        assert(not alinhamento.Enabled, "Mira cede alinhamento ao shift lock")
        estadoTrava.DefinirPersonagem(nil)
        avancar(0.32)
        assert(alinhamento.Enabled, "Mira retoma alinhamento ao desligar shift lock")
        estadoTrava.DefinirPersonagem(personagem)
        controlador.Parar()
        assert(not humanoide.AutoRotate, "Mira nao restaura AutoRotate enquanto camera controla")
        estadoTrava.DefinirPersonagem(nil)
        humanoide.AutoRotate = true
        for _, motivo in { "Arma", "Morte", "Troca", "Atordoado", "Prazo" } do
            ambiente.Tempo = 1
            controlador.Iniciar(personagem, nil, 1, 0.5)
            avancar(1.01)
            if motivo == "Arma" then
                ferramenta.Parent = pasta
            elseif motivo == "Morte" then
                humanoide.Health = 0
            elseif motivo == "Troca" then
                ambiente.Jogadores.LocalPlayer.Character = nil
            elseif motivo == "Atordoado" then
                atributos.Atordoado = true
            end
            avancar(if motivo == "Prazo" then 1.5 else 1.02)
            assert(
                not raiz:FindFirstChild("OrientacaoMiraAtaque")
                    and not raiz:FindFirstChild("ApoioMiraAtaque")
            )
            ferramenta.Parent = personagem
            humanoide.Health = 100
            humanoide.AutoRotate = true
            ambiente.Jogadores.LocalPlayer.Character = personagem
            atributos.Atordoado = false
        end
    end)
    if controlador then
        controlador.Parar()
    end
    estadoTrava.DefinirPersonagem(nil)
    pasta:Destroy()
    assert(sucesso, erro)
end

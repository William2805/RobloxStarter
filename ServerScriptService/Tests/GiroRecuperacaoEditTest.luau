--!strict

return function()
    local temporario = Instance.new("Folder")
    temporario.Parent = game.ServerStorage
    local controlador: any = nil
    local sucesso, erro = pcall(function()
        local personagem = Instance.new("Model")
        personagem.Parent = temporario
        local humanoide = Instance.new("Humanoid")
        humanoide.Parent = personagem
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Position = Vector3.new(3, 7, 9)
        raiz.Parent = personagem
        raiz.AssemblyLinearVelocity = Vector3.new(0, -12, 0)
        local removido = Instance.new("BindableEvent")
        removido.Parent = temporario
        local atributos: { [string]: any } = {}
        local passo: ((number) -> ())? = nil
        local ambiente: any = {
            Camera = {
                CFrame = CFrame.Angles(0, math.pi / 2, 0),
                CameraType = Enum.CameraType.Custom,
            },
        }
        ambiente.Jogadores = {
            LocalPlayer = {
                Character = personagem,
                CharacterRemoving = removido.Event,
                GetAttribute = function(_eu: any, nome: string)
                    return atributos[nome]
                end,
            },
        }
        local textoFocado = false
        local alternar: any = nil
        ambiente.Entrada = {
            MouseBehavior = Enum.MouseBehavior.Default,
            GetFocusedTextBox = function()
                return if textoFocado then {} else nil
            end,
        }
        ambiente.Acoes = {
            BindActionAtPriority = function(_eu: any, _nome: string, retorno: any)
                alternar = retorno
            end,
            UnbindAction = function()
                alternar = nil
            end,
        }
        local antesCamera: (() -> ())? = nil
        ambiente.Ciclo = {
            BindToRenderStep = function(_eu: any, nome: string, _prioridade: number, retorno: any)
                if nome == "RUM_TravaCameraAntes" then
                    antesCamera = retorno
                else
                    passo = retorno
                end
            end,
            UnbindFromRenderStep = function(_eu: any, nome: string)
                if nome == "RUM_TravaCameraAntes" then
                    antesCamera = nil
                else
                    passo = nil
                end
            end,
        }
        local fonte =
            game:GetService("ReplicatedStorage").Client.Controllers.ControladorTravaCamera.Source
        for _, nome in { "Jogadores", "Entrada", "Acoes", "Ciclo" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        fonte = fonte:gsub("workspace.CurrentCamera", "ambiente.Camera")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        controlador = require(modulo)(ambiente)
        controlador.Iniciar()

        local function avancar(quadros: number?)
            assert(passo)
            local retorno = passo :: (number) -> ()
            for _ = 1, quadros or 1 do
                if antesCamera then
                    antesCamera()
                end
                retorno(1 / 60)
            end
        end
        local posicao = raiz.Position
        atributos.RecuperandoCombo = true
        avancar()
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) < 0.999,
            "Inicio da recuperacao nao salta para outra orientacao"
        )
        avancar(30)
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999,
            "Recuperacao gira mesmo sem Shift Lock"
        )
        assert(not humanoide.AutoRotate and raiz.Position == posicao and not raiz.Anchored)
        assert(raiz.AssemblyLinearVelocity.Y == -12, "Giro preserva queda")
        ambiente.Camera.CFrame = CFrame.Angles(0, -math.pi / 2, 0)
        avancar(30)
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999,
            "Camera continua controlando a recuperacao"
        )
        atributos.RecuperandoCombo = false
        avancar()
        assert(humanoide.AutoRotate, "Fim restaura rotacao automatica")
        atributos.CombatAction = "Dodging"
        personagem:SetAttribute("DashLocal", true)
        atributos.GiroRecuperacaoDash = true
        avancar()
        assert(
            not humanoide.AutoRotate and raiz.Position == posicao,
            "Recuperacao frontal libera apenas giro"
        )
        personagem:SetAttribute("OrientacaoDashAtiva", true)
        assert(personagem:GetAttribute("RotacaoAutomaticaAnteriorCamera") == true)
        local antesDash = raiz.CFrame
        ambiente.Camera.CFrame = CFrame.identity
        avancar()
        assert(raiz.CFrame == antesDash, "Trava de camera nao disputa giro com controlador do dash")
        personagem:SetAttribute("OrientacaoDashAtiva", false)
        humanoide.AutoRotate = true -- Devolucao feita pelo controlador do dash.
        atributos.GiroRecuperacaoDash = false
        avancar()
        assert(humanoide.AutoRotate)
        controlador.DefinirAtivo(true)
        personagem:SetAttribute("DashLocal", false)
        atributos.CombatAction = "Idle"
        personagem:SetAttribute("OrientacaoGolpeAtiva", true)
        local alinhamento = Instance.new("AlignOrientation")
        alinhamento.Name = "OrientacaoGolpe"
        alinhamento.Parent = raiz
        ambiente.Camera.CFrame = CFrame.identity
        avancar()
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999,
            "Shift lock prevalece durante golpe"
        )
        assert(not alinhamento.Enabled and not humanoide.AutoRotate)
        controlador.DefinirAtivo(false)
        assert(
            alinhamento.Enabled and ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.Default,
            "Desativar restaura alinhamento e libera mouse"
        )
        personagem:SetAttribute("OrientacaoGolpeAtiva", false)
        humanoide.AutoRotate = true
        for _ = 1, 3 do
            alternar("RUM_TravaCamera", Enum.UserInputState.Begin)
            avancar(2)
            assert(
                ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.LockCenter
                    and not humanoide.AutoRotate
            )
            alternar("RUM_TravaCamera", Enum.UserInputState.Begin)
            avancar()
            assert(
                ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.Default
                    and humanoide.AutoRotate,
                "Ctrl alterna sem prender mouse"
            )
        end
        controlador.DefinirAtivo(true)
        personagem:SetAttribute("OrientacaoDashAtiva", true)
        personagem:SetAttribute("RotacaoAutomaticaAnteriorDash", true)
        humanoide.AutoRotate = false
        avancar()
        ambiente.Camera.CFrame = CFrame.Angles(0, 0.7, 0)
        avancar()
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999,
            "Dash mantem orientacao da camera mesmo parado"
        )
        personagem:SetAttribute("OrientacaoDashAtiva", false)
        personagem:SetAttribute("RotacaoAutomaticaAnteriorDash", nil)
        textoFocado = true
        avancar()
        assert(
            ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.Default
                and humanoide.CameraOffset == Vector3.zero
        )
        textoFocado = false
        avancar()
        assert(ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.LockCenter)
        ambiente.Camera.CameraType = Enum.CameraType.Scriptable
        avancar()
        assert(
            humanoide.AutoRotate and ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.Default
        )
        ambiente.Camera.CameraType = Enum.CameraType.Custom
        avancar()
        personagem:SetAttribute("OrientacaoGolpeAtiva", false)
        atributos.RecuperandoCombo = true
        avancar(30)
        assert(raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999)
        atributos.Ragdoll = true
        humanoide.PlatformStand = true
        humanoide.AutoRotate = false
        avancar()
        assert(
            not humanoide.AutoRotate,
            "Recuperacao nao sobrescreve a rotacao imposta pelo ragdoll"
        )
        local antesRagdoll = raiz.CFrame
        ambiente.Camera.CFrame = CFrame.Angles(0, -1, 0)
        avancar()
        assert(
            raiz.CFrame == antesRagdoll
                and ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.LockCenter,
            "Ragdoll libera corpo e conserva preferencia"
        )
        atributos.Ragdoll = false
        atributos.RecuperandoCombo = false
        humanoide.PlatformStand = false
        avancar()
        assert(
            raiz.CFrame.LookVector:Dot(ambiente.Camera.CFrame.LookVector) > 0.9999
                and not humanoide.AutoRotate
        )
        humanoide.Health = 0
        avancar()
        assert(
            ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.Default
                and humanoide.CameraOffset == Vector3.zero
        )
        local novo = personagem:Clone()
        novo.Parent = temporario
        local novoHumanoide = novo:FindFirstChildOfClass("Humanoid") :: Humanoid
        novoHumanoide.Health = 100
        novoHumanoide.AutoRotate = true
        ambiente.Jogadores.LocalPlayer.Character = novo
        avancar()
        assert(
            not novoHumanoide.AutoRotate
                and ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.LockCenter,
            "Respawn retoma preferencia"
        )
        controlador.DefinirAtivo(false)
        ambiente.Entrada.MouseBehavior = Enum.MouseBehavior.LockCenter
        controlador.DefinirAtivo(true)
        avancar()
        controlador.DefinirAtivo(false)
        assert(
            ambiente.Entrada.MouseBehavior == Enum.MouseBehavior.LockCenter,
            "Primeira pessoa preserva trava propria da camera padrao"
        )
        controlador.Parar()
        assert(not passo and not antesCamera and not alternar and novoHumanoide.AutoRotate)
    end)
    if controlador then
        controlador.Parar()
    end
    temporario:Destroy()
    assert(sucesso, erro)
end

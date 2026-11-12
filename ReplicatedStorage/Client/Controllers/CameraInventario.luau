--!strict

local Ciclo = game:GetService("RunService")
local Entrada = game:GetService("UserInputService")
local Acoes = game:GetService("ContextActionService")
local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoInventario)

local CameraInventario = {}

function CameraInventario.Criar(jogador: Player): any
    local controlador = { Ativo = false, Categoria = false, Retornando = false }
    local anterior: any
    local conexao: RBXScriptConnection?
    local consulta = RaycastParams.new()
    consulta.FilterType = Enum.RaycastFilterType.Exclude
    consulta.RespectCanCollide = true

    function controlador.Iniciar()
        if controlador.Ativo then
            return
        end
        local camera = workspace.CurrentCamera
        local personagem = jogador.Character
        if not camera or not personagem then
            return
        end
        anterior = {
            Camera = camera,
            Tipo = camera.CameraType,
            Alvo = camera.CameraSubject,
            Quadro = camera.CFrame,
            Foco = camera.Focus,
            Campo = camera.FieldOfView,
            Mouse = Entrada.MouseBehavior,
            Icone = Entrada.MouseIconEnabled,
            Transparencias = {},
        }
        controlador.Ativo = true
        controlador.Categoria = false
        controlador.Retornando = false
        consulta.FilterDescendantsInstances = { personagem }
        camera.CameraType = Enum.CameraType.Scriptable

        Acoes:BindActionAtPriority(
            "BloquearEntradaInventario",
            function()
                return Enum.ContextActionResult.Sink
            end,
            false,
            Enum.ContextActionPriority.High.Value + 100,
            Enum.PlayerActions.CharacterForward,
            Enum.PlayerActions.CharacterBackward,
            Enum.PlayerActions.CharacterLeft,
            Enum.PlayerActions.CharacterRight,
            Enum.PlayerActions.CharacterJump,
            Enum.KeyCode.Q,
            Enum.KeyCode.F,
            Enum.KeyCode.LeftControl,
            Enum.KeyCode.RightControl
        )

        conexao = Ciclo.RenderStepped:Connect(function(intervalo)
            for _, objeto in personagem:GetDescendants() do
                if objeto:IsA("BasePart") then
                    if anterior.Transparencias[objeto] == nil then
                        anterior.Transparencias[objeto] = objeto.LocalTransparencyModifier
                    end
                    objeto.LocalTransparencyModifier = 0
                end
            end
            if controlador.Retornando then
                local fator = 1 - math.exp(-7 * intervalo)
                camera.CFrame = camera.CFrame:Lerp(anterior.Quadro, fator)
                camera.Focus = camera.Focus:Lerp(anterior.Foco, fator)
                camera.FieldOfView += (anterior.Campo - camera.FieldOfView) * fator
                return
            end
            local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
            if not raiz or workspace.CurrentCamera ~= camera then
                return
            end
            local distancia = if controlador.Categoria
                then Configuracao.DistanciaCategoria
                else Configuracao.DistanciaCards
            local proporcaoTela = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
            if not controlador.Categoria then
                distancia *= math.clamp(1.2 / math.max(0.5, proporcaoTela), 1, 1.6)
            end
            local frente = raiz.CFrame.LookVector
            local direitaCamera = -raiz.CFrame.RightVector
            local foco = raiz.Position + Vector3.new(0, -0.65, 0)
            if not controlador.Categoria then
                foco -= direitaCamera * 1.25
            end
            if controlador.Categoria then
                local proporcao = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
                foco -= direitaCamera * (if proporcao < 1 then 0.9 else 2.3)
                if proporcao < 1 then
                    -- Em retrato, o popup ocupa o alto e o corpo inteiro fica abaixo dele.
                    foco += Vector3.new(0, 2.45, 0)
                    distancia += 4.5
                end
            end
            local destino = foco + frente * distancia + Vector3.new(0, 1.1, 0)
            local origem = raiz.Position + Vector3.new(0, 0.5, 0)
            local contato = workspace:Spherecast(origem, 0.3, destino - origem, consulta)
            if contato then
                destino = origem + (destino - origem).Unit * math.max(0.4, contato.Distance - 0.2)
            end
            local quadro = CFrame.lookAt(destino, foco)
            camera.CFrame = camera.CFrame:Lerp(quadro, 1 - math.exp(-7 * intervalo))
            camera.Focus = CFrame.new(foco)
            camera.FieldOfView += (Configuracao.CampoVisao - camera.FieldOfView) * (1 - math.exp(
                -7 * intervalo
            ))
            Entrada.MouseBehavior = Enum.MouseBehavior.Default
            Entrada.MouseIconEnabled = true
        end)
    end

    function controlador.DefinirCategoria(aberta: boolean)
        controlador.Categoria = aberta
    end

    function controlador.PrepararRetorno()
        controlador.Retornando = true
    end

    function controlador.Encerrar()
        if not controlador.Ativo then
            return
        end
        controlador.Ativo = false
        if conexao then
            conexao:Disconnect()
            conexao = nil
        end
        Acoes:UnbindAction("BloquearEntradaInventario")
        if anterior then
            for objeto, transparencia in anterior.Transparencias do
                if objeto.Parent then
                    objeto.LocalTransparencyModifier = transparencia
                end
            end
            local camera = anterior.Camera
            if camera == workspace.CurrentCamera then
                camera.CFrame = anterior.Quadro
                camera.Focus = anterior.Foco
                camera.FieldOfView = anterior.Campo
                local personagemAtual = jogador.Character
                camera.CameraSubject = if anterior.Alvo and anterior.Alvo.Parent
                    then anterior.Alvo
                    else personagemAtual and personagemAtual:FindFirstChildOfClass("Humanoid")
                camera.CameraType = anterior.Tipo
            end
            Entrada.MouseBehavior = anterior.Mouse
            Entrada.MouseIconEnabled = anterior.Icone
            anterior = nil
        end
    end

    return controlador
end

return CameraInventario

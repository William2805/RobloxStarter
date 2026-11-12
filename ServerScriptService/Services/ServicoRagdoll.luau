--!strict

local ServicoRagdoll = {}
local ServicoImpulso = require(script.Parent.ServicoImpulso)
local registros: { [Model]: any } = {}

function ServicoRagdoll.Restaurar(personagem: Model)
    local registro = registros[personagem]
    if not registro then
        return
    end
    registros[personagem] = nil
    ServicoImpulso.Cancelar(personagem)
    for motor, habilitado in registro.Motores do
        if motor.Parent then
            motor.Enabled = habilitado
        end
    end
    for parte, colisao in registro.Colisoes do
        if parte.Parent then
            parte.CanCollide = colisao
        end
    end
    registro.Pasta:Destroy()
    for _, apoio in registro.Apoios do
        apoio:Destroy()
    end
    personagem:SetAttribute("Ragdoll", false)
    local humanoide = registro.Humanoide
    if humanoide.Parent and humanoide.Health > 0 then
        humanoide.RequiresNeck = registro.Pescoco
        humanoide.AutoRotate = registro.Rotacao
        humanoide.PlatformStand = registro.Plataforma
        local raiz = personagem:FindFirstChild("HumanoidRootPart")
        if raiz and raiz:IsA("BasePart") and raiz:IsDescendantOf(workspace) then
            if raiz:CanSetNetworkOwnership() then
                raiz:SetNetworkOwnershipAuto()
            end
            local frente = Vector3.new(raiz.CFrame.LookVector.X, 0, raiz.CFrame.LookVector.Z)
            if frente.Magnitude <= 0.01 then
                frente = Vector3.new(0, 0, -1)
            end
            raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + frente)
            raiz.AssemblyAngularVelocity = Vector3.zero
        end
        humanoide:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
end

function ServicoRagdoll.Ativar(personagem: Model, duracao: number, recuperar: (() -> ())?): boolean
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    if not humanoide or humanoide.Health <= 0 then
        return false
    end
    local registro = registros[personagem]
    if not registro then
        local pasta = Instance.new("Folder")
        pasta.Name = "ArticulacoesRagdoll"
        pasta.Parent = personagem
        registro = {
            Geracao = 0,
            Fim = 0,
            Pasta = pasta,
            Motores = {},
            Colisoes = {},
            Apoios = {},
            Humanoide = humanoide,
            Rotacao = humanoide.AutoRotate,
            Plataforma = humanoide.PlatformStand,
            Pescoco = humanoide.RequiresNeck,
        }
        registros[personagem] = registro
        humanoide.RequiresNeck = false
        local partes = {}
        for _, objeto in personagem:GetChildren() do
            if objeto:IsA("BasePart") then
                registro.Colisoes[objeto] = objeto.CanCollide
                objeto.CanCollide = objeto.Name ~= "HumanoidRootPart"
                table.insert(partes, objeto)
            end
        end
        for _, motor in personagem:GetDescendants() do
            if
                motor:IsA("Motor6D")
                and motor.Part0
                and motor.Part1
                and motor.Name ~= "RootJoint"
                and motor.Part0.Parent == personagem
                and motor.Part1.Parent == personagem
            then
                local primeiro, segundo = Instance.new("Attachment"), Instance.new("Attachment")
                primeiro.Name, segundo.Name = "ApoioRagdoll", "ApoioRagdoll"
                primeiro.CFrame, segundo.CFrame = motor.C0, motor.C1
                primeiro.Parent, segundo.Parent = motor.Part0, motor.Part1
                table.insert(registro.Apoios, primeiro)
                table.insert(registro.Apoios, segundo)
                local vinculo = Instance.new("BallSocketConstraint")
                vinculo.Name = "Articulacao_" .. motor.Name
                vinculo.Attachment0, vinculo.Attachment1 = primeiro, segundo
                vinculo.LimitsEnabled, vinculo.TwistLimitsEnabled = true, true
                vinculo.UpperAngle = if motor.Name == "Neck" then 35 else 65
                vinculo.TwistLowerAngle, vinculo.TwistUpperAngle = -35, 35
                vinculo.MaxFrictionTorque = 8
                vinculo.Parent = pasta
                registro.Motores[motor] = motor.Enabled
                motor.Enabled = false
            end
        end
        for indice, primeira in partes do
            for seguinte = indice + 1, #partes do
                local vinculo = Instance.new("NoCollisionConstraint")
                vinculo.Part0, vinculo.Part1, vinculo.Parent = primeira, partes[seguinte], pasta
            end
        end
        local animador = humanoide:FindFirstChildOfClass("Animator")
        if animador then
            for _, trilha in animador:GetPlayingAnimationTracks() do
                trilha:Stop(0)
            end
        end
        local raiz = personagem:FindFirstChild("HumanoidRootPart")
        if
            raiz
            and raiz:IsA("BasePart")
            and raiz:IsDescendantOf(workspace)
            and raiz:CanSetNetworkOwnership()
        then
            raiz:SetNetworkOwner(nil)
        end
    end
    registro.Geracao += 1
    registro.Fim = math.max(registro.Fim, os.clock() + duracao)
    registro.Recuperar = recuperar
    personagem:SetAttribute("Ragdoll", true)
    humanoide.AutoRotate = false
    humanoide.PlatformStand = true
    humanoide:ChangeState(Enum.HumanoidStateType.Physics)
    local geracao = registro.Geracao
    task.delay(math.max(0, registro.Fim - os.clock()), function()
        if registros[personagem] ~= registro or registro.Geracao ~= geracao then
            return
        end
        local callback = registro.Recuperar
        ServicoRagdoll.Restaurar(personagem)
        if callback then
            callback()
        end
    end)
    return true
end

return ServicoRagdoll

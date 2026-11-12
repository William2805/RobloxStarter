--!strict

local Ciclo = game:GetService("RunService")
local Detritos = game:GetService("Debris")
local Animacoes = game:GetService("TweenService")
local Mundo = game:GetService("Workspace")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Tremor = require(script.Parent.TremorCombate)

local Apresentacao = {}
Apresentacao.__index = Apresentacao

function Apresentacao.Novo(): any
    return setmetatable({ Avisos = {} }, Apresentacao)
end

local function criarPasta(): Folder
    local pasta = Mundo:FindFirstChild("EfeitosEspeciaisElementalLocal")
    if pasta and pasta:IsA("Folder") then
        return pasta
    end
    local nova = Instance.new("Folder")
    nova.Name = "EfeitosEspeciaisElementalLocal"
    nova.Parent = Mundo
    return nova
end

local function criarPosImagem(modelo: Model)
    local malha = modelo:FindFirstChild("Rocha_Elemental", true)
    if not malha or not malha:IsA("MeshPart") then
        return
    end
    local copia = malha:Clone()
    for _, objeto in copia:GetDescendants() do
        if
            objeto:IsA("Script")
            or objeto:IsA("LocalScript")
            or objeto:IsA("ParticleEmitter")
            or objeto:IsA("Trail")
            or objeto:IsA("PointLight")
            or objeto:IsA("SurfaceAppearance")
        then
            objeto:Destroy()
        end
    end
    copia.Name = "PosImagemElemental"
    copia.Anchored = true
    copia.CanCollide = false
    copia.CanTouch = false
    copia.CanQuery = false
    copia.CastShadow = false
    copia.Color = Color3.fromRGB(190, 160, 255)
    copia.Material = Enum.Material.ForceField
    copia.Transparency = 0.25
    copia.CFrame = malha.CFrame
    copia.Parent = criarPasta()
    local contorno = Instance.new("Highlight")
    contorno.Name = "ContornoPosImagem"
    contorno.Adornee = copia
    contorno.FillColor = Color3.fromRGB(190, 160, 255)
    contorno.OutlineColor = Color3.fromRGB(225, 220, 255)
    contorno.FillTransparency = 0.55
    contorno.OutlineTransparency = 0.1
    contorno.DepthMode = Enum.HighlightDepthMode.Occluded
    contorno.Parent = copia
    Animacoes:Create(copia, TweenInfo.new(0.6), { Transparency = 1 }):Play()
    Animacoes:Create(contorno, TweenInfo.new(0.6), {
        FillTransparency = 1,
        OutlineTransparency = 1,
    }):Play()
    Detritos:AddItem(copia, 0.65)
end

function Apresentacao:Cancelar(modelo: Model)
    local aviso = self.Avisos[modelo]
    if aviso then
        aviso:Destroy()
        self.Avisos[modelo] = nil
    end
end

local function criarAviso(posicao: Vector3, duracao: number): BasePart
    local aviso = Instance.new("Part")
    aviso.Name = "AvisoImpactoElemental"
    aviso.Shape = Enum.PartType.Cylinder
    aviso.Size =
        Vector3.new(0.08, Configuracao.SaltoImpacto.Raio * 2, Configuracao.SaltoImpacto.Raio * 2)
    aviso.CFrame = CFrame.new(posicao + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
    aviso.Anchored = true
    aviso.CanCollide = false
    aviso.CanTouch = false
    aviso.CanQuery = false
    aviso.Material = Enum.Material.Neon
    aviso.Color = Color3.fromRGB(255, 90, 65)
    aviso.Transparency = 0.65
    aviso.Parent = criarPasta()
    Animacoes:Create(aviso, TweenInfo.new(duracao), { Transparency = 0.35 }):Play()
    Detritos:AddItem(aviso, duracao + Configuracao.SaltoImpacto.DuracaoQueda + 0.3)
    return aviso
end

local function criarPedras(modelo: Model, posicao: Vector3)
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { modelo, criarPasta() }
    parametros.RespectCanCollide = true
    for indice = 1, 14 do
        local angulo = 2 * math.pi * (indice - 1) / 14
        local raio = 3 + (indice % 3) * 1.4
        local origem = posicao + Vector3.new(math.cos(angulo) * raio, 8, math.sin(angulo) * raio)
        local contato = Mundo:Raycast(origem, Vector3.new(0, -16, 0), parametros)
        if contato and contato.Normal.Y > 0.6 then
            local pedra = Instance.new("Part")
            pedra.Name = "PedraImpactoElemental"
            pedra.Anchored = true
            pedra.CanCollide = false
            pedra.CanTouch = false
            pedra.CanQuery = false
            pedra.Material = contato.Material
            pedra.Color = if contato.Instance:IsA("BasePart")
                then contato.Instance.Color
                else Color3.fromRGB(95, 88, 88)
            pedra.Size = Vector3.new(0.7 + indice % 3 * 0.25, 1.3, 0.8 + indice % 2 * 0.3)
            pedra.CFrame = CFrame.new(contato.Position - Vector3.new(0, 0.5, 0))
                * CFrame.Angles(0.2, angulo, 0.3)
            pedra.Parent = criarPasta()
            local elevado = pedra.CFrame
                + Vector3.new(math.cos(angulo) * 0.6, 1.4, math.sin(angulo) * 0.6)
            Animacoes:Create(
                pedra,
                TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { CFrame = elevado }
            ):Play()
            task.delay(0.45, function()
                if pedra.Parent then
                    Animacoes
                        :Create(
                            pedra,
                            TweenInfo.new(0.45),
                            { Transparency = 1, CFrame = elevado - Vector3.new(0, 1.5, 0) }
                        )
                        :Play()
                end
            end)
            Detritos:AddItem(pedra, 1)
        end
    end
end

function Apresentacao:Apresentar(
    tipo: string,
    modelo: Model,
    instante: any,
    duracao: any,
    identificador: any,
    posicao: any
)
    if
        typeof(instante) ~= "number"
        or typeof(duracao) ~= "number"
        or typeof(identificador) ~= "number"
    then
        return
    end
    if Mundo:GetServerTimeNow() - instante > 0.5 then
        return
    end
    if tipo == "CancelarEspecial" then
        self:Cancelar(modelo)
    elseif tipo == "PosImagem" then
        criarPosImagem(modelo)
        local inicio = os.clock()
        local conexao: RBXScriptConnection?
        local ultimo = inicio
        conexao = Ciclo.RenderStepped:Connect(function()
            local agora = os.clock()
            if not modelo.Parent or agora - inicio >= math.min(duracao, 0.2) then
                if conexao then
                    conexao:Disconnect()
                end
            elseif agora - ultimo >= 0.045 then
                ultimo = agora
                criarPosImagem(modelo)
            end
        end)
    elseif tipo == "AvisoSalto" and typeof(posicao) == "Vector3" then
        self:Cancelar(modelo)
        self.Avisos[modelo] = criarAviso(posicao, math.clamp(duracao, 0.1, 2))
    elseif tipo == "ImpactoSalto" and typeof(posicao) == "Vector3" then
        self:Cancelar(modelo)
        criarPedras(modelo, posicao)
        local camera = Mundo.CurrentCamera
        if camera and (camera.CFrame.Position - posicao).Magnitude <= 100 then
            Tremor.Disparar(true, 0.015, 0.45)
        end
    end
end

return Apresentacao

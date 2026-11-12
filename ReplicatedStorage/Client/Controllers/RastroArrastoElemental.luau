--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Ciclo = game:GetService("RunService")
local Animacoes = game:GetService("TweenService")
local Detritos = game:GetService("Debris")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental).RastroArrasto

local Rastro = {}
Rastro.__index = Rastro

function Rastro.Novo(dependencias: any?): any
    local ambiente = dependencias or {}
    return setmetatable({
        Registros = {},
        Relogio = ambiente.Relogio or function()
            return Mundo:GetServerTimeNow()
        end,
        Atualizacao = ambiente.Atualizacao or Ciclo.RenderStepped,
        Sorteio = Random.new(),
        Pasta = nil,
    }, Rastro)
end

function Rastro:Encerrar(modelo: Model)
    local registro = self.Registros[modelo]
    if registro then
        registro.Conexao:Disconnect()
        self.Registros[modelo] = nil
    end
end

function Rastro:EmitirPedra(modelo: Model, posicao: Vector3)
    if not self.Pasta then
        self.Pasta = Instance.new("Folder")
        self.Pasta.Name = "PedrasArrastoElementalLocal"
        self.Pasta.Parent = Mundo
    end
    if #self.Pasta:GetChildren() >= Configuracao.MaximoGlobal then
        return
    end
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { modelo, self.Pasta }
    parametros.RespectCanCollide = true
    local piso = Mundo:Raycast(posicao + Vector3.yAxis * 2, -Vector3.yAxis * 14, parametros)
    if not piso or piso.Normal.Y < 0.6 then
        return
    end
    local pedra = Instance.new("Part")
    pedra.Name = "PedraArrastada"
    pedra.Anchored = true
    pedra.CanCollide = false
    pedra.CanQuery = false
    pedra.CanTouch = false
    local tamanho = self.Sorteio:NextNumber(0.16, 0.34)
    pedra.Size = Vector3.new(tamanho, tamanho * 0.7, tamanho * 1.2)
    pedra.Material = piso.Material
    pedra.Color = if piso.Instance:IsA("BasePart")
        then piso.Instance.Color
        else Mundo.Terrain:GetMaterialColor(piso.Material)
    pedra.CFrame = CFrame.new(piso.Position + piso.Normal * pedra.Size.Y * 0.35)
        * CFrame.Angles(self.Sorteio:NextNumber(-0.3, 0.3), self.Sorteio:NextNumber(0, math.pi), 0)
    pedra.Parent = self.Pasta
    Animacoes:Create(
        pedra,
        TweenInfo.new(
            Configuracao.Desaparecimento,
            Enum.EasingStyle.Quad,
            Enum.EasingDirection.In,
            0,
            false,
            Configuracao.Permanencia
        ),
        { Transparency = 1, Size = pedra.Size * 0.4 }
    ):Play()
    Detritos:AddItem(pedra, Configuracao.Permanencia + Configuracao.Desaparecimento + 0.1)
end

function Rastro:Atualizar(modelo: Model)
    local registro = self.Registros[modelo]
    if not registro then
        return
    end
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    local agora = self.Relogio()
    if
        not modelo:IsDescendantOf(Mundo)
        or not humanoide
        or humanoide.Health <= 0
        or agora >= registro.Fim
    then
        self:Encerrar(modelo)
        return
    end
    if agora < registro.Inicio then
        return
    end
    local posicao = registro.Raiz.Position
    local movimento = Vector3.new(posicao.X - registro.Posicao.X, 0, posicao.Z - registro.Posicao.Z)
    if movimento.Magnitude > 16 then
        self:Encerrar(modelo)
        return
    end
    if
        agora - registro.UltimaEmissao < Configuracao.Intervalo
        or movimento.Magnitude < Configuracao.DistanciaMinima
    then
        return
    end
    registro.Posicao = posicao
    registro.UltimaEmissao = agora
    local camera = Mundo.CurrentCamera
    if camera and (camera.CFrame.Position - posicao).Magnitude > Configuracao.DistanciaVisual then
        return
    end
    if registro.Pedras >= Configuracao.MaximoPedras then
        return
    end
    for _, lado in { -1, 1 } do
        local lateral = registro.Raiz.CFrame.RightVector * lado * Configuracao.Afastamento
        self:EmitirPedra(modelo, posicao + lateral)
        registro.Pedras += 1
    end
end

function Rastro:Iniciar(modelo: Model, instante: number, duracao: number)
    if
        instante ~= instante
        or duracao ~= duracao
        or math.abs(instante) == math.huge
        or duracao <= 0
    then
        return
    end
    local fim = instante + math.min(duracao, Configuracao.Duracao)
    local anterior = self.Registros[modelo]
    if self.Relogio() >= fim or (anterior and anterior.Inicio >= instante) then
        return
    end
    local raiz = modelo:FindFirstChild("HumanoidRootPart")
    if not raiz or not raiz:IsA("BasePart") then
        return
    end
    self:Encerrar(modelo)
    local registro = {
        Inicio = instante,
        Fim = fim,
        Raiz = raiz,
        Posicao = raiz.Position,
        UltimaEmissao = -math.huge,
        Pedras = 0,
    }
    self.Registros[modelo] = registro
    registro.Conexao = self.Atualizacao:Connect(function()
        self:Atualizar(modelo)
    end)
end

function Rastro:Destruir()
    while next(self.Registros) do
        self:Encerrar(next(self.Registros))
    end
    if self.Pasta then
        self.Pasta:Destroy()
        self.Pasta = nil
    end
end

return Rastro

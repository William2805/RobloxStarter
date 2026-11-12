--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental).ApresentacaoAtaques

local Apresentacao = {}
Apresentacao.__index = Apresentacao

local function numeroValido(valor: any): boolean
    return typeof(valor) == "number" and valor == valor and math.abs(valor) < math.huge
end

local function obterMalha(modelo: Model): BasePart?
    local malha = modelo:FindFirstChild("Rocha_Elemental", true)
    return if malha and malha:IsA("BasePart") then malha else nil
end

local function obterOssos(malha: BasePart, lado: string): { Bone }
    local ossos = {}
    for indice = 1, 4 do
        local osso = malha:FindFirstChild("Deformacao_Hand_" .. lado .. "_" .. indice, true)
        if osso and osso:IsA("Bone") then
            table.insert(ossos, osso)
        end
    end
    return ossos
end

local function posicionarMao(brilho: any): boolean
    local centro = Vector3.zero
    for _, osso in brilho.Ossos do
        if not osso.Parent then
            return false
        end
        centro += osso.TransformedWorldCFrame.Position
    end
    brilho.Ponto.WorldPosition = centro / 4
    return true
end

local function destruirBrilhos(registro: any)
    for _, brilho in registro.Brilhos do
        brilho.Ponto:Destroy()
    end
    table.clear(registro.Brilhos)
end

function Apresentacao.Novo(dependencias: any?): any
    local ambiente = dependencias or {}
    return setmetatable({
        Registros = {},
        Ultimos = setmetatable({}, { __mode = "k" }),
        Relogio = ambiente.Relogio or function()
            return Mundo:GetServerTimeNow()
        end,
        Atualizacao = ambiente.Atualizacao or Ciclo.RenderStepped,
        PastaEfeitos = ambiente.PastaEfeitos,
    }, Apresentacao)
end

function Apresentacao:Encerrar(modelo: Model, identificador: number?)
    local registro = self.Registros[modelo]
    if not registro or (identificador and registro.Identificador ~= identificador) then
        return
    end

    self.Registros[modelo] = nil
    for _, conexao in registro.Conexoes do
        conexao:Disconnect()
    end
    destruirBrilhos(registro)
    registro.Realce:Destroy()
    registro.LuzCorpo:Destroy()
end

function Apresentacao:Atualizar(modelo: Model)
    local registro = self.Registros[modelo]
    if not registro then
        return
    end

    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    if
        not modelo:IsDescendantOf(Mundo)
        or not humanoide
        or humanoide.Health <= 0
        or self.Relogio() >= registro.Fim
    then
        self:Encerrar(modelo)
        return
    end

    if registro.FimBrilho and self.Relogio() >= registro.FimBrilho then
        destruirBrilhos(registro)
        registro.Realce.Enabled = false
        registro.Luz.Enabled = false
        registro.FimBrilho = nil
    end
    local pendente = registro.BrilhoPendente
    if pendente and self.Relogio() >= pendente.Instante then
        registro.BrilhoPendente = nil
        self:DispararBrilho(modelo, registro, pendente.Mao, pendente.Instante, pendente.Duracao)
    end
    for _, brilho in registro.Brilhos do
        if not posicionarMao(brilho) then
            self:Encerrar(modelo)
            return
        end
    end
end

function Apresentacao:Preparar(
    modelo: Model,
    instante: number,
    duracao: number,
    golpe: string,
    identificador: number
)
    if identificador <= (self.Ultimos[modelo] or -math.huge) then
        return
    end
    self:Encerrar(modelo)
    self.Ultimos[modelo] = identificador
    if self.Relogio() >= instante + duracao then
        return
    end

    local raiz = modelo:FindFirstChild("HumanoidRootPart")
    local humanoide = modelo:FindFirstChildOfClass("Humanoid")
    if not raiz or not raiz:IsA("BasePart") or not humanoide or humanoide.Health <= 0 then
        return
    end

    local cor = if golpe == "m4" then Configuracao.CorFinalizador else Configuracao.CorNormal
    local realce = Instance.new("Highlight")
    realce.Name = "AuraAtaqueElemental"
    realce.Adornee = modelo
    realce.FillColor = cor
    realce.FillTransparency = Configuracao.TransparenciaAura
    realce.OutlineColor = cor
    realce.OutlineTransparency = Configuracao.TransparenciaContorno
    realce.Enabled = false
    realce.DepthMode = Enum.HighlightDepthMode.Occluded
    realce.Parent = modelo

    local ponto = Instance.new("Attachment")
    ponto.Name = "LuzCorpoElemental"
    ponto.Parent = raiz
    local luz = Instance.new("PointLight")
    luz.Color = cor
    luz.Brightness = Configuracao.BrilhoCorpo
    luz.Range = Configuracao.AlcanceLuzCorpo
    luz.Enabled = false
    luz.Parent = ponto

    local registro = {
        Identificador = identificador,
        Golpe = golpe,
        Cor = cor,
        Fim = instante + duracao,
        Realce = realce,
        LuzCorpo = ponto,
        Luz = luz,
        Brilhos = {},
        Conexoes = {},
        BrilhoDisparado = false,
    }
    self.Registros[modelo] = registro
    table.insert(
        registro.Conexoes,
        self.Atualizacao:Connect(function()
            self:Atualizar(modelo)
        end)
    )
    table.insert(
        registro.Conexoes,
        humanoide.Died:Connect(function()
            self:Encerrar(modelo, identificador)
        end)
    )
    table.insert(
        registro.Conexoes,
        modelo.AncestryChanged:Connect(function()
            if not modelo:IsDescendantOf(Mundo) then
                self:Encerrar(modelo, identificador)
            end
        end)
    )
end

function Apresentacao:IluminarMao(modelo: Model, registro: any, lado: string, restante: number)
    local malha = obterMalha(modelo)
    local pasta = self.PastaEfeitos or Armazenamento:FindFirstChild(Configuracao.Pasta)
    local efeito = if pasta then pasta:FindFirstChild(Configuracao.Efeito) else nil
    local origem = if efeito then efeito:FindFirstChildWhichIsA("Attachment", true) else nil
    if not malha or not origem then
        return
    end

    local ossos = obterOssos(malha, lado)
    if #ossos ~= 4 then
        return
    end

    local ponto = origem:Clone() :: Attachment
    ponto.Name = "BrilhoMaoElemental_" .. lado
    ponto.Parent = malha
    local brilho = { Ponto = ponto, Ossos = ossos }
    if not posicionarMao(brilho) then
        ponto:Destroy()
        return
    end
    table.insert(registro.Brilhos, brilho)

    local luz = Instance.new("PointLight")
    luz.Color = registro.Cor
    luz.Brightness = Configuracao.BrilhoMao
    luz.Range = Configuracao.AlcanceLuzMao
    luz.Parent = ponto
    for _, objeto in ponto:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            objeto.Enabled = false
            objeto.Color = ColorSequence.new(registro.Cor)
            objeto.LightEmission = 1
            objeto.LightInfluence = 0
            objeto.LockedToPart = true
            objeto.TimeScale = 1
            objeto.Lifetime = NumberRange.new(restante)
            local transparencia = {}
            for _, chave in objeto.Transparency.Keypoints do
                table.insert(
                    transparencia,
                    NumberSequenceKeypoint.new(
                        chave.Time,
                        1 - (1 - chave.Value) * Configuracao.OpacidadeParticulas,
                        chave.Envelope * Configuracao.OpacidadeParticulas
                    )
                )
            end
            objeto.Transparency = NumberSequence.new(transparencia)
            objeto:Emit(1)
        end
    end
end

function Apresentacao:DispararBrilho(
    modelo: Model,
    registro: any,
    mao: string,
    instante: number,
    duracao: number
)
    local restante = math.min(duracao, Configuracao.DuracaoBrilho) - (self.Relogio() - instante)
    if restante <= 0 or registro.BrilhoDisparado then
        return
    end
    registro.BrilhoDisparado = true
    registro.FimBrilho = self.Relogio() + restante
    if mao == "Ambas" then
        self:IluminarMao(modelo, registro, "R", restante)
        self:IluminarMao(modelo, registro, "L", restante)
    elseif mao == "R" or mao == "L" then
        self:IluminarMao(modelo, registro, mao, restante)
    end
    if #registro.Brilhos > 0 then
        registro.Realce.Enabled = true
        registro.Luz.Enabled = true
    end
end

function Apresentacao:Apresentar(
    tipo: string,
    modelo: Model,
    mao: string,
    instante: any,
    duracao: any,
    golpe: any,
    identificador: any
)
    if not numeroValido(identificador) then
        return
    end
    if tipo == "EncerrarAtaque" then
        self:Encerrar(modelo, identificador)
        self.Ultimos[modelo] = math.max(self.Ultimos[modelo] or -math.huge, identificador)
        return
    end
    if not numeroValido(instante) or not numeroValido(duracao) or duracao <= 0 then
        return
    end
    if golpe ~= "m1" and golpe ~= "m2" and golpe ~= "m3" and golpe ~= "m4" then
        return
    end
    if instante > self.Relogio() + 0.1 then
        return
    end
    if tipo == "Preparacao" then
        self:Preparar(modelo, instante, duracao, golpe, identificador)
    elseif tipo == "Brilho" then
        local registro = self.Registros[modelo]
        if
            not registro
            or registro.Identificador ~= identificador
            or registro.Golpe ~= golpe
            or registro.BrilhoDisparado
            or registro.BrilhoPendente
        then
            return
        end
        registro.BrilhoPendente = { Mao = mao, Instante = instante, Duracao = duracao }
        self:Atualizar(modelo)
    end
end

function Apresentacao:Destruir()
    while next(self.Registros) do
        local modelo = next(self.Registros)
        self:Encerrar(modelo)
    end
    table.clear(self.Ultimos)
end

return Apresentacao

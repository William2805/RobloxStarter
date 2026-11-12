--!strict

local Mundo = game:GetService("Workspace")
local Armazenamento = game:GetService("ReplicatedStorage")

local RegrasDash = require(Armazenamento.Shared.Combat.RegrasDash)
local ConfiguracaoDash = require(Armazenamento.Shared.Config.ConfiguracaoDash)

local Movimento = {}
Movimento.__index = Movimento

function Movimento.Novo(modelo: Model, limites: BasePart): any
    local raiz = assert(modelo:FindFirstChild("HumanoidRootPart")) :: BasePart
    local humanoide = assert(modelo:FindFirstChildOfClass("Humanoid"))
    humanoide.AutoRotate = false
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { modelo }
    parametros.RespectCanCollide = true
    local malha = modelo:FindFirstChild("Rocha_Elemental", true)
    local volume = if malha and malha:IsA("BasePart") then malha.Size else raiz.Size
    return setmetatable({
        Modelo = modelo,
        Raiz = raiz,
        Humanoide = humanoide,
        Limites = limites,
        Parametros = parametros,
        Volume = volume * Vector3.new(0.95, 0.94, 0.95),
        AlturaVolume = math.max(0, (volume.Y - raiz.Size.Y) * 0.5),
    }, Movimento)
end

function Movimento:Dentro(posicao: Vector3): boolean
    local localidade = self.Limites.CFrame:PointToObjectSpace(posicao)
    local metade = self.Limites.Size * 0.5
    local margem = math.max(self.Volume.X, self.Volume.Z) * 0.5 + 0.2
    return math.abs(localidade.X) <= metade.X - margem
        and math.abs(localidade.Z) <= metade.Z - margem
end

function Movimento:Permite(deslocamento: Vector3): boolean
    if deslocamento.Magnitude < 0.001 then
        return true
    end
    if not self:Dentro(self.Raiz.Position + deslocamento) then
        return false
    end
    local contato = Mundo:Blockcast(
        self.Raiz.CFrame + Vector3.new(0, self.AlturaVolume + 0.1, 0),
        self.Volume,
        deslocamento,
        self.Parametros
    )
    return contato == nil or contato.Normal.Y > 0.6
end

function Movimento:Orientar(posicao: Vector3, intervalo: number)
    local vetor = Vector3.new(posicao.X - self.Raiz.Position.X, 0, posicao.Z - self.Raiz.Position.Z)
    if vetor.Magnitude < 0.001 then
        return
    end
    local frente = RegrasDash.SuavizarDirecao(self.Raiz.CFrame.LookVector, vetor.Unit, intervalo)
    self.Raiz.CFrame = CFrame.lookAt(self.Raiz.Position, self.Raiz.Position + frente)
end

function Movimento:Andar(direcao: Vector3, velocidade: number): boolean
    self.Humanoide.WalkSpeed = velocidade
    local horizontal = Vector3.new(direcao.X, 0, direcao.Z)
    if horizontal.Magnitude < 0.01 then
        self:Parar()
        return false
    end
    local frente = horizontal.Unit
    local distancia = math.max(0.25, velocidade * 0.1)
    if not self:Permite(frente * distancia) then
        local alternativa = nil
        for _, angulo in { 45, -45, 90, -90 } do
            local direcaoAlternativa = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(angulo))
                :VectorToWorldSpace(frente)
            if self:Permite(direcaoAlternativa * distancia) then
                alternativa = direcaoAlternativa
                break
            end
        end
        if not alternativa then
            self:Parar()
            return false
        end
        frente = alternativa
    end
    self.Humanoide:Move(frente)
    return true
end

function Movimento:Parar()
    self.Humanoide:Move(Vector3.zero)
    local velocidade = self.Raiz.AssemblyLinearVelocity
    self.Raiz.AssemblyLinearVelocity = Vector3.new(0, velocidade.Y, 0)
end

function Movimento:TemVisao(alvo: BasePart): boolean
    local contato =
        Mundo:Raycast(self.Raiz.Position, alvo.Position - self.Raiz.Position, self.Parametros)
    return contato == nil or contato.Instance:IsDescendantOf(alvo.Parent)
end

function Movimento:Avancar(frente: Vector3, distancia: number, intervalo: number)
    local passo = Vector3.new(frente.X, 0, frente.Z) * distancia
    local velocidade = if self:Permite(passo)
        then passo / math.max(intervalo, 0.001)
        else Vector3.zero
    self.Raiz.AssemblyLinearVelocity =
        Vector3.new(velocidade.X, self.Raiz.AssemblyLinearVelocity.Y, velocidade.Z)
end

function Movimento:Impulsionar(direcao: Vector3, velocidade: number, intervalo: number)
    self:Parar()
    local horizontal = Vector3.new(direcao.X, 0, direcao.Z)
    local vetor = Vector3.zero
    if horizontal.Magnitude > 0.001 and velocidade > 0 then
        self.DirecaoImpulso = RegrasDash.SuavizarDirecao(
            self.DirecaoImpulso or horizontal.Unit,
            horizontal.Unit,
            intervalo
        )
        vetor = self.DirecaoImpulso * velocidade
    end
    if
        vetor.Magnitude > 0.001
        and not self:Permite(vetor * math.max(intervalo, 0.03) + vetor.Unit * 0.1)
    then
        vetor = Vector3.zero
    end
    self.Raiz.AssemblyLinearVelocity =
        Vector3.new(vetor.X, self.Raiz.AssemblyLinearVelocity.Y, vetor.Z)
end

-- Move a raiz no servidor em passos curtos, sem depender do motor locomotor do Humanoid.
function Movimento:Recuar(direcao: Vector3, distancia: number): number
    local horizontal = Vector3.new(direcao.X, 0, direcao.Z)
    if horizontal.Magnitude < 0.001 or distancia <= 0 then
        return 0
    end
    local quantidade = math.min(64, math.ceil(distancia / 0.25))
    local passo = horizontal.Unit * math.min(distancia, 16) / quantidade
    local percorrido = 0
    for _ = 1, quantidade do
        if not self:Permite(passo) then
            break
        end
        self.Raiz.CFrame += passo
        percorrido += passo.Magnitude
    end
    return percorrido
end

function Movimento:PlanejarFlanco(alvo: BasePart): any?
    local centro = alvo.Position
    local vetor = Vector3.new(self.Raiz.Position.X - centro.X, 0, self.Raiz.Position.Z - centro.Z)
    local raio = vetor.Magnitude
    if raio < 3 or raio > 21 then
        return nil
    end
    local alcance = ConfiguracaoDash.VelocidadeLateral
        * (ConfiguracaoDash.DuracaoLateral - ConfiguracaoDash.DuracaoDesaceleracaoLateral * 2 / 3)
    local angulo = math.min(math.rad(110), alcance * 0.90 / raio)
    if angulo < math.rad(35) then
        return nil
    end
    local melhor = nil
    local raioFinal = math.min(raio, 10.5)
    local vantagemInicial = vetor.Unit:Dot(-alvo.CFrame.LookVector)
    for _, sinal in { -1, 1 } do
        local pontos = { self.Raiz.Position }
        local valido = true
        local comprimento = 0
        for indice = 1, 8 do
            local ponto = centro
                + CFrame.fromAxisAngle(Vector3.yAxis, sinal * angulo * indice / 8)
                    :VectorToWorldSpace(vetor.Unit * (raio + (raioFinal - raio) * indice / 8))
            ponto = Vector3.new(ponto.X, self.Raiz.Position.Y, ponto.Z)
            local anterior = pontos[#pontos]
            comprimento += (ponto - anterior).Magnitude
            local quadro = CFrame.lookAt(anterior, Vector3.new(centro.X, anterior.Y, centro.Z))
                + Vector3.new(0, self.AlturaVolume + 0.1, 0)
            if
                not self:Dentro(ponto)
                or Mundo:Blockcast(quadro, self.Volume, ponto - anterior, self.Parametros)
            then
                valido = false
                break
            end
            table.insert(pontos, ponto)
        end
        if valido and comprimento <= alcance then
            local final = pontos[#pontos] - centro
            local pontuacao = final.Unit:Dot(-alvo.CFrame.LookVector) - vantagemInicial
            if pontuacao > 0.1 and (not melhor or pontuacao > melhor.Pontuacao) then
                melhor = { Pontos = pontos, Sinal = sinal, Pontuacao = pontuacao }
            end
        end
    end
    return melhor
end

return Movimento

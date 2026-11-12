--!strict

local Ciclo = game:GetService("RunService")
local Configuracao =
    require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoImpactos)

local RegrasDash = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)

local ServicoImpulso = {}
local registros: { [Model]: RBXScriptConnection } = {}

function ServicoImpulso.Cancelar(personagem: Model)
    local conexao = registros[personagem]
    if conexao then
        conexao:Disconnect()
        registros[personagem] = nil
    end
end

-- Cada assembly recebe a mesma velocidade: membros soltos acompanham o corpo.
function ServicoImpulso.Aplicar(personagem: Model, velocidade: Vector3, perfil: string?)
    ServicoImpulso.Cancelar(personagem)
    local raiz = personagem:FindFirstChild("HumanoidRootPart") or personagem.PrimaryPart
    if not raiz or not raiz:IsA("BasePart") then
        return
    end
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Exclude
    parametros.FilterDescendantsInstances = { personagem }
    parametros.RespectCanCollide = true
    local partes: { BasePart } = {}
    local vistas: { [BasePart]: boolean } = {}
    for _, objeto in personagem:GetDescendants() do
        if
            objeto:IsA("BasePart")
            and not objeto.Anchored
            and not objeto:FindFirstAncestorOfClass("Tool")
        then
            local montagem = objeto.AssemblyRootPart or objeto
            if not vistas[montagem] then
                vistas[montagem] = true
                table.insert(partes, montagem)
            end
        end
    end
    local inicio = os.clock()
    local lateral = perfil == "Normal"
    local horizontal = velocidade * Vector3.new(1, 0, 1)
    local direcao = if horizontal.Magnitude > 0.001 then horizontal.Unit else Vector3.zero
    local duracao = if lateral
        then RegrasDash.ObterDuracao("Direita")
        else Configuracao.DuracaoImpulso
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    local posicaoAnterior = raiz.Position

    local function aplicar(tempo: number, inicial: boolean?)
        for _, parte in partes do
            if parte.Parent and not parte.Anchored then
                parte.AssemblyLinearVelocity = if lateral
                    then direcao * RegrasDash.ObterVelocidade("Direita", tempo) + Vector3.new(
                        0,
                        if inicial then 0 else parte.AssemblyLinearVelocity.Y,
                        0
                    )
                    else velocidade
            end
        end
    end
    aplicar(0, true)
    registros[personagem] = Ciclo.PreSimulation:Connect(function(intervalo)
        local tempo = os.clock() - inicio
        if not personagem.Parent or not raiz.Parent or (humanoide and humanoide.Health <= 0) then
            ServicoImpulso.Cancelar(personagem)
            return
        end
        if tempo >= duracao then
            if lateral then
                aplicar(duracao)
            end
            ServicoImpulso.Cancelar(personagem)
            return
        end
        local deslocamento = raiz.Position - posicaoAnterior
        posicaoAnterior = raiz.Position
        local prevista = if lateral
            then direcao * RegrasDash.ObterVelocidade("Direita", tempo)
            else velocidade
        local contato = workspace:Raycast(
            raiz.Position - deslocamento,
            deslocamento + prevista * intervalo,
            parametros
        )
        if
            contato
            and (
                not lateral
                or RegrasDash.ContatoBloqueiaDash(
                    contato.Normal,
                    if humanoide then humanoide.MaxSlopeAngle else 45
                )
            )
        then
            if lateral then
                aplicar(duracao)
            end
            ServicoImpulso.Cancelar(personagem)
            return
        end
        aplicar(tempo)
    end)
end

return ServicoImpulso

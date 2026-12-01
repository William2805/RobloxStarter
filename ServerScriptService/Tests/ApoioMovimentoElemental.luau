--!strict

-- Apoio dos testes de movimento, posse e reação do elemental. O nome não termina em "Test",
-- então o TestRunner não o executa como teste.
-- Não lê `.Source` de scripts: em Play isso exige a capability PluginOrOpenCloud. O executor
-- real é usado diretamente; só as dependências de hitbox e parry são interceptadas, e apenas
-- para o modelo do teste (as demais chamadas seguem para o módulo original).
local Mundo = game:GetService("Workspace")
local ArmazenamentoServidor = game:GetService("ServerStorage")

local Cerebro = require(script.Parent.Parent.Services.Criaturas.CerebroCriatura)
local Movimento = require(script.Parent.Parent.Services.Criaturas.MovimentacaoCriatura)
local Executor = require(script.Parent.Parent.Services.Criaturas.ExecutorAcoesCriatura)
local Hitboxes = require(script.Parent.Parent.Services.ServicoHitboxes)
local Parry = require(script.Parent.Parent.Services.Criaturas.ServicoParry)

local Apoio = {}

function Apoio.PastaMundo(nome: string): Folder
    local pasta = Instance.new("Folder")
    pasta.Name = nome
    pasta.Parent = Mundo
    return pasta
end

function Apoio.PastaTemporaria(nome: string): Folder
    local pasta = Instance.new("Folder")
    pasta.Name = nome
    pasta.Parent = ArmazenamentoServidor
    return pasta
end

-- Criatura com HumanoidRootPart (3 x 6 x 2.4, como o cubo do elemental) e Humanoid.
function Apoio.Criatura(pasta: Instance, posicao: Vector3, ancorada: boolean): (Model, BasePart, Humanoid)
    local modelo = Instance.new("Model")
    modelo.Parent = pasta
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Size = Vector3.new(3, 6, 2.4)
    raiz.Anchored = ancorada
    raiz.CanCollide = false
    raiz.CFrame = CFrame.new(posicao)
    raiz.Parent = modelo
    modelo.PrimaryPart = raiz
    local humanoide = Instance.new("Humanoid")
    humanoide.PlatformStand = true
    humanoide.Parent = modelo
    return modelo, raiz, humanoide
end

function Apoio.Caixa(pasta: Instance, tamanho: Vector3, posicao: Vector3, colide: boolean): Part
    local caixa = Instance.new("Part")
    caixa.Anchored = true
    caixa.CanCollide = colide
    caixa.Size = tamanho
    caixa.CFrame = CFrame.new(posicao)
    caixa.Parent = pasta
    return caixa
end

-- Controle do elemental para o executor real: movimento real sobre a raiz do modelo e registros
-- de chamadas em `registro`. Relógio real (os.clock), como o executor em produção.
function Apoio.Controle(modelo: Model, limites: BasePart): (any, any)
    local registro: any = {
        Clipes = {},
        Sobreposicoes = {},
        Planos = {},
        Imunidades = 0,
        Paradas = 0,
        AlvoValido = true,
        Vivo = true,
        DanoAplicado = nil,
    }
    local controle: any = {
        Modelo = modelo,
        Escala = 1,
        EscalaCombate = 1,
        AtordoadoAte = 0,
        ProximoCombo = 0,
        Trajetorias = {},
        Definicao = { Damage = 15 },
        Relogio = os.clock,
        Movimento = Movimento.Novo(modelo, limites),
        Animador = {
            CancelarClipes = function() end,
            ReproduzirClipe = function(_, nome: string)
                table.insert(registro.Clipes, nome)
                return { TimePosition = 0 }
            end,
            ReproduzirSobreposicao = function(_, nome: string)
                table.insert(registro.Sobreposicoes, nome)
            end,
        },
        Dependencias = {
            ValidarAlvo = function()
                return registro.AlvoValido
            end,
            Resolver = function(_, _, impacto: any)
                registro.DanoAplicado = impacto.Dano
                return { Resultado = "Acerto", Dano = impacto.Dano }
            end,
        },
        EstaVivo = function()
            return registro.Vivo
        end,
        RegistrarResultado = function() end,
        Apresentar = function() end,
        ObterPontoGolpe = function()
            return Vector3.zero
        end,
        ExecutarPlano = function(_, plano: any)
            table.insert(registro.Planos, plano)
        end,
        PararMovimento = function()
            registro.Paradas += 1
        end,
        IniciarImunidadeStunBasico = function()
            registro.Imunidades += 1
        end,
    }
    return controle, registro
end

-- Intercepta a hitbox e o parry apenas para `modelo`. Retorna o registro e a função de restauração.
function Apoio.CapturarHitboxes(modelo: Model): (any, () -> ())
    local registro: any = { Configuracao = nil, AoAcertar = nil, Aberta = false, Encerramentos = 0 }
    local iniciarOriginal = Hitboxes.Iniciar
    local encerrarOriginal = Parry.EncerrarCombo
    Hitboxes.Iniciar = function(alvoModelo: any, configuracao: any, validar: any, aoAcertar: any, ...: any)
        if alvoModelo ~= modelo then
            return iniciarOriginal(alvoModelo, configuracao, validar, aoAcertar, ...)
        end
        registro.Configuracao = configuracao
        registro.AoAcertar = aoAcertar
        registro.Aberta = true
        local capturada: any = {}
        capturada.Consultar = function() end
        capturada.Encerrar = function()
            if registro.Aberta then
                registro.Aberta = false
                registro.Encerramentos += 1
            end
        end
        return capturada
    end
    Parry.EncerrarCombo = function(alvoModelo: any, ...: any)
        if alvoModelo ~= modelo then
            return encerrarOriginal(alvoModelo, ...)
        end
    end
    local function restaurar()
        Hitboxes.Iniciar = iniciarOriginal
        Parry.EncerrarCombo = encerrarOriginal
    end
    return registro, restaurar
end

-- Executor real de ComboM/ReagirGolpe (ExecutorAcoesCriatura).
function Apoio.Executor(): any
    return Executor
end

-- Cerebro real com Executor espião: registra reações e cancelamentos sem executar o combate.
function Apoio.CriarCerebro(pasta: Instance, relogio: () -> number): (any, any, Model)
    local modelo, raiz = Apoio.Criatura(pasta, Vector3.zero, true)
    local limites = Apoio.Caixa(pasta, Vector3.new(200, 200, 200), Vector3.zero, false)
    local estado = {
        Model = modelo,
        Alive = true,
        Definition = { WalkSpeed = 10 },
        Animator = {
            CancelarClipes = function() end,
            ReproduzirClipe = function() end,
            ReproduzirSobreposicao = function() end,
        },
        RoomBounds = limites,
        EnemyAnchor = raiz,
    }
    local cerebro: any = Cerebro.Novo(estado, {
        Relogio = relogio,
        EhStudio = false,
        Sorteio = Random.new(11),
        Agendar = function() end,
    })
    local registro: any = { Sobrepostos = {}, Reacoes = {}, Habilidades = {}, Cancelamentos = 0 }
    cerebro.Executor = {
        Cancelar = function()
            registro.Cancelamentos += 1
        end,
        ReagirGolpeSobreposto = function(_, lado: string?)
            table.insert(registro.Sobrepostos, lado)
        end,
        ReagirGolpeHabilidade = function(_, lado: string?)
            table.insert(registro.Habilidades, lado)
        end,
        ReagirGolpe = function(_, forte: boolean, _direcao: any, lado: string?)
            table.insert(registro.Reacoes, { Forte = forte, Lado = lado })
        end,
    }
    return cerebro, registro, modelo
end

-- Espera até `condicao()` virar verdadeira ou estourar `limite` segundos. Retorna se atendeu.
function Apoio.Esperar(condicao: () -> boolean, limite: number): boolean
    local prazo = os.clock() + limite
    while not condicao() and os.clock() < prazo do
        task.wait(0.01)
    end
    return condicao()
end

return Apoio

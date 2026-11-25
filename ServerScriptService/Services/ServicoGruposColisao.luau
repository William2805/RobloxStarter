--!strict

-- Grupos de colisão: personagens (players, inimigos, bonecos) ficam em "Personagens";
-- durante o avanço do Corte Rápido o atacante muda para um grupo que os atravessa.

local Jogadores = game:GetService("Players")
local Colecao = game:GetService("CollectionService")
local Fisica = game:GetService("PhysicsService")
local Armazenamento = game:GetService("ReplicatedStorage")

local Catalogo = require(Armazenamento.Shared.Config.ConfiguracaoHabilidadesEspadas)

local GRUPO_PERSONAGENS = "Personagens"

local Servico = {}
local rastreados: { [Model]: RBXScriptConnection } = {}
local grupoAtual: { [Model]: string } = {}
local inicializado = false

local function registrarGrupo(nome: string)
    pcall(function()
        Fisica:RegisterCollisionGroup(nome)
    end)
end

local function definirGrupoParte(parte: Instance, grupo: string)
    if parte:IsA("BasePart") and parte.CollisionGroup ~= grupo then
        parte.CollisionGroup = grupo
    end
end

local function aplicarGrupo(modelo: Model, grupo: string)
    for _, descendente in modelo:GetDescendants() do
        definirGrupoParte(descendente, grupo)
    end
end

local function parar(modelo: Model)
    local conexao = rastreados[modelo]
    if conexao then
        conexao:Disconnect()
        rastreados[modelo] = nil
    end
    grupoAtual[modelo] = nil
end

local function rastrear(modelo: Instance)
    if not modelo:IsA("Model") or rastreados[modelo] then
        return
    end
    rastreados[modelo] = modelo.DescendantAdded:Connect(function(descendente)
        definirGrupoParte(descendente, grupoAtual[modelo] or GRUPO_PERSONAGENS)
    end)
    aplicarGrupo(modelo, grupoAtual[modelo] or GRUPO_PERSONAGENS)
end

local function observarTag(tag: string)
    for _, modelo in Colecao:GetTagged(tag) do
        rastrear(modelo)
    end
    Colecao:GetInstanceAddedSignal(tag):Connect(rastrear)
    Colecao:GetInstanceRemovedSignal(tag):Connect(function(modelo)
        if modelo:IsA("Model") and not Colecao:HasTag(modelo, "Enemy") and not Colecao:HasTag(
            modelo,
            "BonecoTreino"
        ) then
            parar(modelo)
        end
    end)
end

local function observarJogador(jogador: Player)
    local function aoAdicionar(personagem: Model)
        grupoAtual[personagem] = nil
        rastrear(personagem)
    end
    jogador.CharacterAdded:Connect(aoAdicionar)
    jogador.CharacterRemoving:Connect(parar)
    if jogador.Character then
        aoAdicionar(jogador.Character)
    end
end

function Servico.Inicializar()
    if inicializado then
        return
    end
    inicializado = true
    local avanco = Catalogo.StarterSword.CorteRapido.GrupoColisaoAvanco
    registrarGrupo(GRUPO_PERSONAGENS)
    registrarGrupo(avanco)
    Fisica:CollisionGroupSetCollidable(avanco, GRUPO_PERSONAGENS, false)
    Jogadores.PlayerAdded:Connect(observarJogador)
    for _, jogador in Jogadores:GetPlayers() do
        observarJogador(jogador)
    end
    observarTag("Enemy")
    observarTag("BonecoTreino")
end

-- Idempotente: repetir o mesmo grupo não faz nada.
function Servico.AplicarAvanco(personagem: Model, grupo: string)
    if grupoAtual[personagem] == grupo then
        return
    end
    grupoAtual[personagem] = grupo
    if not rastreados[personagem] then
        rastrear(personagem)
    end
    aplicarGrupo(personagem, grupo)
end

-- Idempotente: sem avanço ativo, não faz nada.
function Servico.Restaurar(personagem: Model)
    if grupoAtual[personagem] == nil then
        return
    end
    grupoAtual[personagem] = nil
    -- Restaura mesmo fora do Workspace: o modelo pode voltar e não deve seguir atravessando.
    aplicarGrupo(personagem, GRUPO_PERSONAGENS)
end

return Servico

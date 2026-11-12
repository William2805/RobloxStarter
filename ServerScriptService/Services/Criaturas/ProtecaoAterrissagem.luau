--!strict

local Jogadores = game:GetService("Players")
local Ciclo = game:GetService("RunService")
local Mundo = game:GetService("Workspace")

local Protecao = {}

-- O chefe continua colidindo com a arena; somente o contato físico com personagens é suspenso.
-- Ao terminar o golpe, um vínculo só é removido depois que os corpos deixam de se sobrepor.
function Protecao.Iniciar(modelo: Model, personagensTeste: { Model }?): () -> ()
    local pasta = Instance.new("Folder")
    pasta.Name = "ProtecaoAterrissagem"
    pasta.Parent = modelo
    local colidiveis: { BasePart } = {}
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("BasePart") and objeto.CanCollide then
            table.insert(colidiveis, objeto)
        end
    end
    local protegidos: { [Model]: { [BasePart]: { NoCollisionConstraint } } } = {}
    local ativo = true
    local conexao: RBXScriptConnection?
    local destruicao: RBXScriptConnection?

    local function limpar()
        if conexao then
            conexao:Disconnect()
            conexao = nil
        end
        if destruicao then
            destruicao:Disconnect()
            destruicao = nil
        end
        pasta:Destroy()
        table.clear(protegidos)
    end

    local function vincular(personagem: Model)
        if personagem == modelo then
            return
        end
        local partes = protegidos[personagem]
        if not partes then
            partes = {}
            protegidos[personagem] = partes
        end
        for _, parte in personagem:GetDescendants() do
            if
                parte:IsA("BasePart")
                and not parte:FindFirstAncestorOfClass("Tool")
                and not partes[parte]
            then
                local vinculos = {}
                partes[parte] = vinculos
                for _, colisor in colidiveis do
                    local vinculo = Instance.new("NoCollisionConstraint")
                    vinculo.Name = "ContatoPersonagem"
                    vinculo.Part0 = colisor
                    vinculo.Part1 = parte
                    vinculo.Parent = pasta
                    table.insert(vinculos, vinculo)
                end
            end
        end
    end

    local function atualizar()
        if not pasta.Parent or not modelo.Parent then
            limpar()
            return
        end
        if ativo then
            if personagensTeste then
                for _, personagem in personagensTeste do
                    vincular(personagem)
                end
            else
                for _, jogador in Jogadores:GetPlayers() do
                    if jogador.Character then
                        vincular(jogador.Character)
                    end
                end
            end
            return
        end
        for personagem, partes in protegidos do
            local sobreposto = false
            if personagem:IsDescendantOf(Mundo) then
                local parametros = OverlapParams.new()
                parametros.FilterType = Enum.RaycastFilterType.Include
                parametros.FilterDescendantsInstances = { personagem }
                parametros.RespectCanCollide = false
                for _, colisor in colidiveis do
                    if colisor:IsDescendantOf(Mundo) then
                        for _, parte in Mundo:GetPartsInPart(colisor, parametros) do
                            if partes[parte] then
                                sobreposto = true
                                break
                            end
                        end
                    end
                    if sobreposto then
                        break
                    end
                end
            end
            if not sobreposto then
                for _, vinculos in partes do
                    for _, vinculo in vinculos do
                        vinculo:Destroy()
                    end
                end
                protegidos[personagem] = nil
            end
        end
        if next(protegidos) == nil then
            limpar()
        end
    end

    atualizar()
    local acumulado = 0
    conexao = Ciclo.Heartbeat:Connect(function(intervalo)
        acumulado += intervalo
        if acumulado >= 0.1 then
            acumulado = 0
            atualizar()
        end
    end)
    destruicao = modelo.Destroying:Connect(limpar)
    return function()
        ativo = false
        atualizar()
    end
end

return Protecao

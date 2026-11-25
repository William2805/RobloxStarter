--!strict

return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local alvos: { Model } = {}
    local colecao = game:GetService("CollectionService")
    local sucesso, erro = pcall(function()
        local mundo = Instance.new("WorldModel")
        mundo.Parent = pasta

        local function criarPersonagem(posicao: Vector3): Model
            local personagem = Instance.new("Model")
            personagem.Parent = mundo
            Instance.new("Humanoid").Parent = personagem
            local raiz = Instance.new("Part")
            raiz.Name = "HumanoidRootPart"
            raiz.Size = Vector3.new(2, 2, 1)
            raiz.Anchored = true
            raiz.Position = posicao
            raiz.Parent = personagem
            return personagem
        end
        local atacante = criarPersonagem(Vector3.zero)
        local alvo = criarPersonagem(Vector3.new(0, 0, -4))
        table.insert(alvos, alvo)
        colecao:AddTag(alvo, "Enemy")
        local danos = 0
        local ambiente: any = {
            Mundo = {
                Raycast = function(
                    _eu: any,
                    origem: Vector3,
                    direcao: Vector3,
                    parametros: RaycastParams
                )
                    return mundo:Raycast(origem, direcao, parametros)
                end,
                GetServerTimeNow = function()
                    return 0
                end,
            },
        }
        ambiente.Jogadores = {
            GetPlayerFromCharacter = function(_eu: any, personagem: Model)
                return if personagem == atacante then {} else nil
            end,
        }
        ambiente.Inimigos = {
            AplicarDano = function()
                danos += 1
                return true
            end,
        }
        ambiente.Remoto = { FireAllClients = function() end }
        local fonte = game.ServerScriptService.Services.CombatService.Source
        fonte = fonte:gsub("local Workspace = [^\n]+", "local Workspace = ambiente.Mundo")
        fonte = fonte:gsub("local Players = [^\n]+", "local Players = ambiente.Jogadores")
        fonte =
            fonte:gsub("local EnemyService: any = nil", "local EnemyService = ambiente.Inimigos")
        fonte =
            fonte:gsub("local RemotoCombate: RemoteEvent", "local RemotoCombate = ambiente.Remoto")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = game.ServerScriptService.Services
        local combate = require(modulo)(ambiente)
        modulo.Parent = pasta
        local parede = Instance.new("Part")
        parede.Anchored = true
        parede.Size = Vector3.new(8, 8, 0.5)
        parede.Position = Vector3.new(0, 0, -2)
        parede.Parent = mundo
        local impacto = { Dano = 20, Direcao = -Vector3.zAxis, Alcance = 12 }
        assert(
            not combate:ResolverImpacto(atacante, alvo, impacto) and danos == 0,
            "Parede bloqueia candidato encontrado na varredura"
        )
        parede:Destroy()
        assert(combate:ResolverImpacto(atacante, alvo, impacto) and danos == 1)
        alvo.HumanoidRootPart.Position = Vector3.new(0, 0, -13)
        assert(
            not combate:ResolverImpacto(atacante, alvo, impacto) and danos == 1,
            "Varredura nao ignora validacao de alcance"
        )
    end)
    for _, alvo in alvos do
        colecao:RemoveTag(alvo, "Enemy")
    end
    pasta:Destroy()
    assert(sucesso, erro)
end

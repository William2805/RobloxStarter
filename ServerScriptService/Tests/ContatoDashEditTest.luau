--!strict

return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local temporario = Instance.new("Folder")
    temporario.Parent = game.ServerStorage
    local modulo: ModuleScript? = nil
    local sucesso, erro = pcall(function()
        local mundo = Instance.new("WorldModel")
        mundo.Parent = temporario
        local fonte = game.ServerScriptService.Services.CombatService.Source
        fonte = fonte:gsub("local Workspace = [^\n]+", "local Workspace = ambiente.Mundo")
        modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = game.ServerScriptService.Services
        local combate = require(modulo)({ Mundo = mundo })

        local function criarPersonagem(posicao: Vector3): Model
            local modelo = Instance.new("Model")
            local humanoide = Instance.new("Humanoid")
            humanoide.Parent = modelo
            local raiz = Instance.new("Part")
            raiz.Name = "HumanoidRootPart"
            raiz.Anchored = true
            raiz.Size = Vector3.new(2, 2, 1)
            raiz.Position = posicao
            raiz.Parent = modelo
            modelo.Parent = mundo
            return modelo
        end
        local atacante = criarPersonagem(Vector3.zero)
        local alvo = criarPersonagem(Vector3.new(0, 0, -4))
        local jogador: any = { Character = atacante }
        local colecao = game:GetService("CollectionService")
        colecao:AddTag(alvo, "Enemy")
        assert(combate:ConsultarContatoDash(jogador), "Alvo vivo a frente antecipa golpe")
        assert(alvo.Humanoid.Health == 100, "Consulta de contato nao aplica dano")
        alvo:SetAttribute("Ragdoll", true)
        assert(not combate:ConsultarContatoDash(jogador), "Ragdoll nao interrompe avanco")
        alvo:SetAttribute("Ragdoll", false)
        local parede = Instance.new("Part")
        parede.Anchored = true
        parede.Size = Vector3.new(8, 8, 0.5)
        parede.Position = Vector3.new(0, 0, -2)
        parede.Parent = mundo
        assert(not combate:ConsultarContatoDash(jogador), "Contato exige linha de visao")
        parede:Destroy()
        colecao:RemoveTag(alvo, "Enemy")
        assert(
            not combate:ConsultarContatoDash(jogador),
            "Modelo sem registro de combate e ignorado"
        )
    end)
    if modulo then
        modulo:Destroy()
    end
    temporario:Destroy()
    assert(sucesso, erro)
end

--!strict

-- Teste exclusivo de Edit: registra os grupos reais do PhysicsService e usa um Model temporario.
return function()
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local Fisica = game:GetService("PhysicsService")
    local Catalogo =
        require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoHabilidadesEspadas)
    local Grupos = require(script.Parent.Parent.Services.ServicoGruposColisao)
    local PERSONAGENS = "Personagens"
    local avanco: string = Catalogo.StarterSword.CorteRapido.GrupoColisaoAvanco

    Grupos.Inicializar()
    Grupos.Inicializar()

    local temporario = Instance.new("Folder")
    temporario.Name = "TesteGruposColisao"
    temporario.Parent = workspace

    local sucesso, erro = pcall(function()
        assert(Fisica:IsCollisionGroupRegistered(PERSONAGENS), "Grupo Personagens registrado")
        assert(Fisica:IsCollisionGroupRegistered(avanco), "Grupo do avanco registrado")
        assert(avanco ~= PERSONAGENS, "Grupo do avanco deve ser distinto de Personagens")
        assert(
            not Fisica:CollisionGroupsAreCollidable(avanco, PERSONAGENS),
            "Avanco atravessa personagens"
        )
        assert(
            Fisica:CollisionGroupsAreCollidable(PERSONAGENS, PERSONAGENS),
            "Personagens continuam colidindo entre si"
        )
        assert(
            Fisica:CollisionGroupsAreCollidable(avanco, "Default"),
            "Cenario continua bloqueando o avanco"
        )

        local modelo = Instance.new("Model")
        modelo.Name = "AtacanteTeste"
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Anchored = true
        raiz.CanCollide = false
        raiz.Parent = modelo
        local braco = Instance.new("Part")
        braco.Anchored = true
        braco.CanCollide = false
        braco.Parent = modelo
        local pasta = Instance.new("Folder")
        pasta.Parent = modelo
        local aninhada = Instance.new("Part")
        aninhada.Anchored = true
        aninhada.CanCollide = false
        aninhada.Parent = pasta
        Instance.new("Attachment").Parent = modelo
        modelo.Parent = temporario
        local partes = { raiz, braco, aninhada }

        -- Sem avanco ativo, Restaurar nao toca nas partes.
        Grupos.Restaurar(modelo)
        for _, parte in partes do
            assert(parte.CollisionGroup == "Default", "Restaurar sem avanco nao altera grupos")
        end

        Grupos.AplicarAvanco(modelo, avanco)
        for _, parte in partes do
            assert(parte.CollisionGroup == avanco, "Todas as partes entram no grupo do avanco")
        end
        -- Parte adicionada durante o avanco herda o grupo pelo DescendantAdded.
        local nova = Instance.new("Part")
        nova.Parent = modelo
        assert(nova.CollisionGroup == avanco, "Parte nova durante o avanco herda o grupo")

        -- Repetir o mesmo grupo nao reaplica nada.
        raiz.CollisionGroup = PERSONAGENS
        Grupos.AplicarAvanco(modelo, avanco)
        assert(raiz.CollisionGroup == PERSONAGENS, "Repetir o mesmo grupo nao faz nada")
        raiz.CollisionGroup = avanco

        Grupos.Restaurar(modelo)
        for _, parte in partes do
            assert(parte.CollisionGroup == PERSONAGENS, "Restaurar volta as partes a Personagens")
        end
        assert(nova.CollisionGroup == PERSONAGENS, "Parte nova apos Restaurar volta a Personagens")
        Grupos.Restaurar(modelo)
        assert(raiz.CollisionGroup == PERSONAGENS, "Segunda Restaurar e idempotente")

        -- Reaplicar depois de restaurar funciona de novo.
        Grupos.AplicarAvanco(modelo, avanco)
        assert(braco.CollisionGroup == avanco, "Novo avanco reaplica o grupo")
        Grupos.Restaurar(modelo)
        assert(braco.CollisionGroup == PERSONAGENS)

        -- Modelo sem Parent nao gera erro ao restaurar.
        Grupos.AplicarAvanco(modelo, avanco)
        modelo.Parent = nil
        local ok = pcall(Grupos.Restaurar, modelo)
        assert(ok, "Restaurar fora do Workspace nao deve gerar erro")
        modelo:Destroy()
    end)
    temporario:Destroy()
    assert(sucesso, tostring(erro))
end

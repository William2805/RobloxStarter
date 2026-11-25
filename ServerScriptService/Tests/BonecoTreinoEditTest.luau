--!strict

return function()
    if game:GetService("RunService"):IsRunning() then
        return
    end -- Teste isolado exclusivo de Edit.
    local copias = script.Parent.Parent.Services:Clone()
    copias.Name = "ServicosBonecoTreino"
    copias.Parent = game.ServerStorage
    local combate = require(copias.CombatService)
    local boneco = require(copias.ServicoBonecoTreino)
    local recipiente = Instance.new("Folder")
    recipiente.Name = "TesteBonecoTreino"
    recipiente.Parent = game.ServerStorage
    local eventos = Instance.new("BindableEvent")
    eventos.Parent = recipiente
    local efeitos = 0
    local bloqueios = 0
    local remoto = {
        OnServerEvent = eventos.Event,
        FireAllClients = function(_eu: any, acao: string)
            if acao == "EfeitoAcerto" then
                efeitos += 1
            elseif acao == "EfeitoCombate" then
                bloqueios += 1
            end
        end,
        FireClient = function() end,
    } :: any
    local zonaSegura = true
    combate:Inicializar({
        EstaEmZonaSegura = function()
            return zonaSegura
        end,
    }, {}, {
        Soltar = function()
            error("Boneco nao pode soltar carga")
        end,
    }, {}, remoto, remoto, remoto)
    local modeloBase = game.StarterPlayer.StarterCharacter:Clone()
    modeloBase.Parent = recipiente
    for _, objeto in modeloBase:GetDescendants() do
        if objeto:IsA("Animator") then
            objeto:Destroy()
        end
    end
    local pasta = Instance.new("Folder")
    pasta.Parent = recipiente
    local origem = Instance.new("Model")
    origem.Parent = recipiente
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.CFrame = CFrame.new(0, 10000, 4)
    raiz.Parent = origem
    local semRegistro = modeloBase:Clone()
    semRegistro.Parent = recipiente
    semRegistro:PivotTo(CFrame.new(0, 10000, 0))
    semRegistro:SetAttribute("BonecoTreino", true)
    local sucesso, erro = pcall(function()
        assert(
            not combate:ResolverImpacto(origem, semRegistro, { Dano = 10, Alcance = 8 }),
            "Atributo nao autoriza alvo de treino"
        )
        boneco.Inicializar(combate, {
            Pasta = pasta,
            Modelo = modeloBase,
            ObterQuadro = function()
                return CFrame.new(0, 10000, 0)
            end,
        })
        local modelo = assert(boneco.ObterModelo())
        local atacante = assert(boneco.ObterModelo("BonecoCombo"))
        local defensor = assert(boneco.ObterModelo("BonecoBloqueio"))
        assert(atacante ~= modelo and defensor ~= modelo and atacante ~= defensor)
        assert((atacante:GetPivot().Position - modelo:GetPivot().Position).Magnitude == 12)
        assert((defensor:GetPivot().Position - modelo:GetPivot().Position).Magnitude == 24)
        local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
        local animador = humanoide:FindFirstChildOfClass("Animator")
        if animador then
            animador:Destroy()
        end -- Poses sao verificadas em testes separados; nenhuma trilha toca fora do Workspace.
        assert(humanoide.MaxHealth == 1000 and humanoide.Health == 1000)
        assert(not game.CollectionService:HasTag(modelo, "Enemy"))
        assert(game.CollectionService:HasTag(modelo, "BonecoTreino"))
        for _, objeto in modelo:GetDescendants() do
            assert(not objeto:IsA("LuaSourceContainer"), "Sem scripts de regeneracao/controle")
            if objeto:IsA("BasePart") then
                assert(not objeto.Anchored)
            end
        end
        assert(
            combate:ResolverImpacto(origem, modelo, { Dano = 10, Alcance = 8 }),
            "Dummy aceita dano na zona segura"
        )
        assert(humanoide.Health == 990 and modelo:GetAttribute("Atordoado"))
        -- Duracao vem da configuracao real: o 2o golpe chega em 0.3 d e renova o stun ate 1.3 d.
        local duracaoStun: number =
            require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoImpactos).DuracaoStun
        task.wait(duracaoStun * 0.3)
        assert(combate:ResolverImpacto(origem, modelo, { Dano = 10, Alcance = 8 }))
        task.wait(duracaoStun * 0.85)
        assert(modelo:GetAttribute("Atordoado"), "Stun renovado")
        task.wait(duracaoStun * 0.3)
        assert(not modelo:GetAttribute("Atordoado") and humanoide.Health == 980)
        combate:DefinirBloqueio(modelo, false)
        combate:DefinirBloqueio(modelo, true)
        -- Atacante esta atras: inverter o defensor para testar bloqueio frontal.
        local raizAlvo = modelo.HumanoidRootPart :: BasePart
        raizAlvo.CFrame = CFrame.lookAt(raizAlvo.Position, raiz.Position)
        local anterior = efeitos
        assert(not combate:ResolverImpacto(origem, modelo, { Dano = 10, Alcance = 8 }))
        assert(humanoide.Health == 980 and efeitos == anterior and bloqueios > 0)
        assert(combate:ResolverImpacto(origem, modelo, {
            Dano = 20,
            Alcance = 8,
            Finalizador = true,
            Variante = "Downslam",
            ataqueRagdoll = true,
            ignoraBloqueio = true,
        }))
        assert(modelo:GetAttribute("Ragdoll") and not modelo:GetAttribute("Bloqueando"))
        assert(not combate:ResolverImpacto(origem, modelo, { Dano = 10, Alcance = 8 }))
        assert(combate:ResolverImpacto(origem, modelo, {
            Dano = 20,
            Alcance = 8,
            Finalizador = true,
            Variante = "Downslam",
            ataqueRagdoll = true,
            ignoraBloqueio = true,
        }))
        assert(humanoide.Health == 940)
        humanoide.Health = 0
        task.wait(3.15)
        local novo = assert(boneco.ObterModelo())
        assert(novo ~= modelo and #pasta:GetChildren() == 3)
        assert((novo:FindFirstChildOfClass("Humanoid") :: Humanoid).Health == 1000)
        assert(not novo:GetAttribute("Ragdoll") and not novo:GetAttribute("Atordoado"))
        local alvos =
            combate:EncontrarAlvos({ Character = origem } :: any, 8, Vector3.new(0, 0, -1), 0.5)
        assert(#alvos == 1 and alvos[1].Kind == "Treino" and alvos[1].Model == novo)
        assert(
            combate:ObterAlvoContato(
                { Character = origem } :: any,
                raiz.Position,
                Vector3.new(0, 10000, 0)
            ).Model == novo
        )
        local novoHumanoide = novo:FindFirstChildOfClass("Humanoid") :: Humanoid
        novoHumanoide.Health = 0
        boneco.Parar()
        boneco.Inicializar(combate, {
            Pasta = pasta,
            Modelo = modeloBase,
            ObterQuadro = function()
                return CFrame.new(0, 10000, 0)
            end,
        })
        local ultimo = boneco.ObterModelo()
        task.wait(3.15)
        assert(
            boneco.ObterModelo() == ultimo and #pasta:GetChildren() == 3,
            "Callback antigo nao recria outro boneco"
        )
    end)
    boneco.Parar()
    combate:Parar()
    recipiente:Destroy()
    copias:Destroy()
    assert(sucesso, erro)
end

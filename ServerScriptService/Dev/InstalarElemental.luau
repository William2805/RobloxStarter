--!strict

-- Executar em Edit após importar Elemental_Atual_Importacao. Não altera salas nem recompensas.
local Instalador = {}

function Instalador.Aplicar()
    assert(not game:GetService("RunService"):IsRunning(), "Instale em Edit Mode")
    require(script.Parent.PrepararAtaqueElemental).Aplicar()
    local catalogo = require(game.ReplicatedStorage.Shared.Config.CatalogoElemental)
    local modelos = game.ServerStorage.Content.Props.Creatures
    local importado = game.ServerStorage:FindFirstChild("Elemental_Atual_Importacao")
    local atual = modelos:FindFirstChild("CaveGuardian")
    if importado then
        if importado:IsA("Model") and importado:GetAttribute("VersaoElemental") ~= 1 then
            assert(atual and atual:IsA("Model") and atual.PrimaryPart, "Template anterior ausente")
            local malha = importado:FindFirstChild("Rocha_Elemental", true) :: MeshPart
            assert(malha and malha:IsA("MeshPart"), "Malha revisada ausente")
            local altura = atual:GetExtentsSize().Y
            local escala = altura / malha.Size.Y
            importado:ScaleTo(importado:GetScale() * escala)
            local raiz = atual.PrimaryPart:Clone()
            raiz:ClearAllChildren()
            raiz.Name = "HumanoidRootPart"
            raiz.Anchored = false
            raiz.Transparency = 1
            raiz.CFrame = CFrame.new(0, raiz.Size.Y * 0.5, 0)
            raiz.Parent = importado
            importado.PrimaryPart = raiz
            local ossoRaiz = malha:FindFirstChild("Root") :: Bone
            assert(ossoRaiz and ossoRaiz:IsA("Bone"), "Raiz do esqueleto ausente")
            local vinculo = Instance.new("Motor6D")
            vinculo.Name = "VinculoVisual"
            vinculo.Part0 = raiz
            vinculo.Part1 = malha
            vinculo.C0 = CFrame.new(0, -raiz.Size.Y * 0.5, 0) * ossoRaiz.CFrame:Inverse()
            malha.CFrame = raiz.CFrame * vinculo.C0
            malha.Anchored = false
            malha.CanCollide = false
            malha.CanTouch = false
            malha.Massless = true
            vinculo.Parent = raiz
            local humanoide = assert(atual:FindFirstChildOfClass("Humanoid")):Clone()
            humanoide.Parent = importado
            importado:SetAttribute("IAElemental", true)
            importado:SetAttribute("CatalogoAnimacoes", "CaveGuardian")
            importado:SetAttribute("EscalaAutoria", escala * 100)
            importado:SetAttribute("VersaoElemental", 1)
        end
        assert(
            importado:IsA("Model")
                and importado.PrimaryPart
                and importado:FindFirstChildOfClass("Humanoid"),
            "Importação incompleta"
        )
        local ossos = 0
        for _, objeto in importado:GetDescendants() do
            if objeto:IsA("Bone") then
                ossos += 1
            end
        end
        assert(ossos == 145, "Esqueleto divergente")
        if atual then
            for nome, valor in atual:GetAttributes() do
                if importado:GetAttribute(nome) == nil then
                    importado:SetAttribute(nome, valor)
                end
            end
            atual:Destroy()
        end
        importado.Name = "CaveGuardian"
        importado.Parent = modelos
        atual = importado
    end
    assert(
        atual and atual:GetAttribute("VersaoElemental") == 1,
        "Importe o modelo revisado primeiro"
    )
    atual =
        require(script.Parent.Parent.Services.Criaturas.PreparadorModeloElemental).NormalizarEscala(
            atual :: Model
        )
    local controladorDuplicado = atual:FindFirstChildOfClass("AnimationController")
    if controladorDuplicado then
        controladorDuplicado:Destroy()
    end
    local pacote = atual:FindFirstChildOfClass("PackageLink")
    if pacote then
        pacote:Destroy()
    end
    for _, objeto in atual:GetDescendants() do
        if objeto:IsA("MeshPart") then
            objeto.Color = Color3.new(1, 1, 1)
            objeto.TextureID = catalogo.Identificadores.Atlas_Elemental
            objeto:SetAttribute("MaterialCorDireta", true)
            objeto:SetAttribute("TexturaCorOriginal", objeto.TextureID)
        end
    end
    local pasta = game.ReplicatedStorage.Shared.Animations.Monsters.CaveGuardian
    for nome, duracao in catalogo.Duracoes do
        local identificador =
            assert(catalogo.Identificadores[nome], nome .. ": publicação ausente")
        local animacao = pasta:FindFirstChild(nome) :: Animation?
        if not animacao then
            animacao = Instance.new("Animation")
            animacao.Name = nome
            animacao.Parent = pasta
        end
        animacao.AnimationId = identificador
        animacao:SetAttribute("Duracao", duracao)
        animacao:SetAttribute("VersaoElemental", 1)
        animacao:SetAttribute("VersaoEspacoRaiz", 2)
        animacao:SetAttribute(
            "Repetir",
            nome == "Idle"
                or nome == "Bloqueio"
                or nome:find("Walk") ~= nil
                or nome:find("Running") ~= nil
        )
    end
    for apelido, nome in
        {
            Attack = "m1",
            Attack1 = "m1",
            CombatIdle = "Guarda_Combate",
            ReacaoLeve = "Reacao_Golpe_Leve",
            ReacaoForte = "Reacao_Golpe_Forte",
        }
    do
        local animacao = pasta:FindFirstChild(apelido) :: Animation?
        if not animacao then
            animacao = Instance.new("Animation")
            animacao.Name = apelido
            animacao.Parent = pasta
        end
        animacao.AnimationId = catalogo.Identificadores[nome]
        animacao:SetAttribute("VersaoEspacoRaiz", 2)
    end
    atual:SetAttribute("ModeloAsset", catalogo.Identificadores.Elemental_Atual)
    atual:SetAttribute("ModelingSource", "Blender")
    atual:SetAttribute("TextureStrategy", "AtlasElementalAtual")
    atual:SetAttribute("VisualVersion", 5)
    require(game.ReplicatedStorage.Shared.Ambiente.IluminacaoElemental).AplicarModelo(atual)
    atual:SetAttribute("EscalaImportacao", atual:GetAttribute("EscalaAutoria"))
    return {
        Modelo = atual:GetFullName(),
        Clipes = #require(game.ReplicatedStorage.Shared.Config.ConfiguracaoElemental).Clipes,
        Ossos = 145,
    }
end

return Instalador

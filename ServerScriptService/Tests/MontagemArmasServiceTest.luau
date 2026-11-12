--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local MontagemArmasService = require(script.Parent.Parent.Services.MontagemArmasService)
local WeaponDefinitions = require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions)
local Types = require(ReplicatedStorage.Shared.Types)

local function contarPorNome(raiz: Instance, nome: string): number
    local quantidade = 0
    for _, descendente in raiz:GetDescendants() do
        if descendente.Name == nome then
            quantidade += 1
        end
    end
    return quantidade
end

-- Verifica a montagem com modelos sintéticos, sem depender dos assets da partida.

return function()
    local recipiente = Instance.new("Folder")
    local modelo = Instance.new("Model")
    modelo.Parent = recipiente
    local lamina = Instance.new("Part")
    lamina.Name, lamina.Size, lamina.Parent = "Blade", Vector3.new(0.3, 4, 0.6), modelo
    local pivo = Instance.new("Part")
    pivo.Name, pivo.Size = "AssetPivot", Vector3.new(0.1, 0.1, 0.1)
    pivo.CFrame, pivo.Parent = CFrame.new(0, 2, 0), modelo
    modelo.PrimaryPart = pivo
    local quantidadeOriginal = #modelo:GetDescendants()
    local referencialOriginal = modelo:GetPivot()
    local ferramentas: { Tool } = {}

    local function verificar(definicao: Types.WeaponDefinition)
        local ferramenta = MontagemArmasService.MontarArma(definicao, modelo, 12345)
        table.insert(ferramentas, ferramenta)
        assert(ferramenta.Parent == nil, "montagem não deve entregar a ferramenta")
        ferramenta.Parent = recipiente
        local cabo = ferramenta:FindFirstChild("Handle")
        local visual = ferramenta:FindFirstChild("Visual")
        assert(cabo and cabo:IsA("BasePart"), "Handle ausente")
        assert(visual and visual:IsA("Model") and visual ~= modelo, "visual deve ser um clone")
        assert(ferramenta.Name == definicao.DisplayName and ferramenta.ToolTip == definicao.ToolTip)
        assert(not ferramenta.CanBeDropped and ferramenta.RequiresHandle)
        assert(ferramenta:GetAttribute("WeaponId") == definicao.Id)
        assert(ferramenta:GetAttribute("WeaponLevel") == definicao.Level)
        assert(ferramenta:GetAttribute("InventoryOwnerUserId") == 12345)
        assert(
            ferramenta:GetAttribute("ItemType") == "Weapon"
                and CollectionService:HasTag(ferramenta, "WeaponTool")
        )
        assert(ferramenta:GetAttribute("Damage") == nil and ferramenta:GetAttribute("Range") == nil)
        local quantidadeTrilhas = if definicao.Effects.TrailEnabled then 1 else 0
        assert(contarPorNome(visual, "SwordHighlight") == 1)
        assert(
            contarPorNome(visual, "SwordTrail") == quantidadeTrilhas,
            "trilha deve respeitar TrailEnabled"
        )
        assert(contarPorNome(visual, "SwordTrailBase") == quantidadeTrilhas)
        assert(contarPorNome(visual, "SwordTrailTip") == quantidadeTrilhas)
        assert(
            contarPorNome(visual, "SwordParticles")
                == (if definicao.Effects.ParticleRate > 0 then 1 else 0)
        )
        assert(
            contarPorNome(visual, "SwordGlow")
                == (if definicao.Effects.LightBrightness > 0 then 1 else 0)
        )
        if quantidadeTrilhas > 0 then
            local trilha = visual:FindFirstChild("SwordTrail", true)
            assert(trilha and trilha:IsA("Trail") and trilha.Attachment0 and trilha.Attachment1)
            assert(math.abs(trilha.Lifetime - definicao.Effects.TrailLifetime) < 1e-6)
        end
        for _, parte in visual:GetDescendants() do
            if parte:IsA("BasePart") then
                assert(
                    not parte.Anchored
                        and not parte.CanCollide
                        and not parte.CanTouch
                        and not parte.CanQuery
                        and parte.Massless
                )
                local solda = parte:FindFirstChild("SwordWeld")
                assert(
                    solda
                        and solda:IsA("WeldConstraint")
                        and solda.Part0 == cabo
                        and solda.Part1 == parte
                )
            end
        end
        if definicao.GripAtOppositeLongAxisEnd then
            local referencial, tamanho = visual:GetBoundingBox()
            local extremidade = referencial:PointToWorldSpace(Vector3.new(0, -tamanho.Y * 0.5, 0))
            local pontoEsperado =
                extremidade:Lerp(referencial.Position, definicao.GripInset / (tamanho.Y * 0.5))
            assert((pontoEsperado - cabo.Position).Magnitude < 1e-4, "empunhadura deslocada")
        end
        if definicao.FlipGripLongAxis then
            assert(ferramenta.Grip:VectorToWorldSpace(Vector3.yAxis):Dot(Vector3.yAxis) < -0.999)
        end
        assert(
            #modelo:GetDescendants() == quantidadeOriginal
                and modelo:GetPivot() == referencialOriginal
        )
        assert(
            modelo.PrimaryPart == pivo and modelo.Parent == recipiente,
            "modelo original alterado"
        )
        ferramenta:Destroy()
        assert(ferramenta.Parent == nil, "ferramenta deve permitir destruição direta")
    end
    local sucesso, erro = pcall(function()
        for _, definicao in WeaponDefinitions.ObterTodos() do
            verificar(definicao)
        end
        local aprimorada = WeaponDefinitions.ObterPorId("UpgradedSword")
        assert(aprimorada)
        local comTrilha = table.clone(aprimorada)
        comTrilha.Effects = table.clone(aprimorada.Effects)
        comTrilha.Effects.TrailEnabled = true
        verificar(comTrilha)
        assert(not aprimorada.Effects.TrailEnabled, "teste não deve alterar o catálogo")
        -- Exercita o fallback quando o modelo não tem PrimaryPart.
        modelo.PrimaryPart = nil
        local ferramenta = MontagemArmasService.MontarArma(aprimorada, modelo, 12345)
        table.insert(ferramentas, ferramenta)
        local visual = ferramenta:FindFirstChild("Visual")
        assert(visual and visual:IsA("Model") and visual.PrimaryPart)
        assert(modelo.PrimaryPart == nil)
        local vazio = Instance.new("Model")
        vazio.Parent = recipiente
        assert(not pcall(function()
            MontagemArmasService.MontarArma(aprimorada, vazio, 12345)
        end))
        assert(not pcall(function()
            MontagemArmasService.MontarArma(aprimorada, recipiente :: any, 12345)
        end))
    end)
    for _, ferramenta in ferramentas do
        ferramenta:Destroy()
    end
    recipiente:Destroy()
    assert(sucesso, tostring(erro))
end

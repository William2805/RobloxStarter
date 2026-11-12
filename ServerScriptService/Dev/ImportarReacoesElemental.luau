--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Deposito = game:GetService("ServerStorage")
local Ciclo = game:GetService("RunService")
local Provedor = game:GetService("KeyframeSequenceProvider")

local Importador = {}

-- Importa somente os novos clipes; preserva modelo, mapa e animações anteriores.
function Importador.Aplicar(catalogoInformado: any?): { string }
    assert(not Ciclo:IsRunning(), "Importe em modo de edicao")

    local catalogo = catalogoInformado or require(Armazenamento.Shared.Config.CatalogoElemental)
    local animacoes = Armazenamento.Shared.Animations.Monsters.CaveGuardian
    local fontes = Deposito:FindFirstChild("AnimacoesFonte")
    if not fontes then
        fontes = Instance.new("Folder")
        fontes.Name = "AnimacoesFonte"
        fontes.Parent = Deposito
    end
    local pasta = fontes:FindFirstChild("ElementalReacoes")
    if not pasta then
        pasta = Instance.new("Folder")
        pasta.Name = "ElementalReacoes"
        pasta.Parent = fontes
    end

    local importados = {}
    for _, nome in
        { "Reacao_Golpe_Leve", "Reacao_Golpe_Forte", "Guarda_Combate", "Agarrar_Preparacao" }
    do
        local identificador = assert(catalogo.Identificadores[nome])
        local fonte = pasta:FindFirstChild(nome)
        if fonte then
            assert(fonte:GetAttribute("IdFonte") == identificador, "Fonte existente divergente")
        else
            local recebida = Provedor:GetKeyframeSequenceAsync(identificador)
            local sequencia = Instance.new("KeyframeSequence")
            sequencia.Name = nome
            sequencia.Loop = nome == "Guarda_Combate"
            sequencia.Priority = Enum.AnimationPriority.Action2
            sequencia:SetAttribute("IdFonte", identificador)
            sequencia.Parent = pasta
            for indice, quadro in recebida:GetKeyframes() do
                quadro.Parent = sequencia
                if indice % 6 == 0 then
                    task.wait()
                end
            end
            recebida:Destroy()
        end

        local animacao = animacoes:FindFirstChild(nome)
        if not animacao then
            animacao = Instance.new("Animation")
            animacao.Name = nome
            animacao.Parent = animacoes
        end
        assert(animacao:IsA("Animation"))
        animacao.AnimationId = identificador
        animacao:SetAttribute("Duracao", catalogo.Duracoes[nome])
        animacao:SetAttribute("Repetir", nome == "Guarda_Combate")
        animacao:SetAttribute("VersaoElemental", 1)
        animacao:SetAttribute("VersaoEspacoRaiz", 2)
        table.insert(importados, nome)
    end
    for apelido, nome in
        {
            ReacaoLeve = "Reacao_Golpe_Leve",
            ReacaoForte = "Reacao_Golpe_Forte",
            CombatIdle = "Guarda_Combate",
        }
    do
        local animacao = animacoes:FindFirstChild(apelido)
        if animacao and animacao:IsA("Animation") then
            animacao.AnimationId = catalogo.Identificadores[nome]
            animacao:SetAttribute("Duracao", catalogo.Duracoes[nome])
            animacao:SetAttribute("Repetir", nome == "Guarda_Combate")
        end
    end
    return importados
end

return Importador

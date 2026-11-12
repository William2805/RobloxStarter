--!strict

local Deposito = game:GetService("ServerStorage")
local Provedor = game:GetService("KeyframeSequenceProvider")

local Corretor = {}
local identificadores = {
    StoneBrute = {
        Attack1 = { "96272424587115", "76791409960361" },
        Attack2 = { "109179965789299", "73049156898478" },
        Attack3 = { "104454751324922", "100532730403328" },
        Death = { "112074139536920", "111591556044365" },
        Idle = { "78504860721233", "73680820012937" },
        ReacaoForte = { "127102050638559", "76819841635681" },
        ReacaoLeve = { "112742272520141", "83956683260441" },
        Walk = { "136813293903214", "137774749172602" },
    },
    CaveGuardian = {
        Attack1 = { "106326889531808", "72999332543893" },
        Attack2 = { "126872751836995", "135725717417261" },
        Attack3 = { "90278250455056", "102842421396607" },
        Attack4 = { "110753929965069", "111867996734676" },
        bean = { "118513246342326", "84654271422292" },
        CombatIdle = { "86346594526775", "88809358512692" },
        Death = { "88933479044294", "77292844599615" },
        Idle = { "83128344022140", "132819581093070" },
        ReacaoForte = { "111228548250812", "99052061741014" },
        ReacaoLeve = { "102794416676851", "92482495556736" },
        Rise = { "86508268709672", "77325058474763" },
        Walk = { "111548486030324", "121359974194723" },
    },
}

function Corretor.Aplicar(nome: string): number
    assert(not game:GetService("RunService"):IsRunning(), "Correcao somente em edicao")
    local definicoes = (identificadores :: any)[nome]
    assert(definicoes, "Monstro desconhecido")
    local catalogo = game.ReplicatedStorage.Shared.Animations.Monsters[nome]
    local fontes = Deposito.AnimacoesFonte.MonstrosCombate20261021
    local preparadas = {}
    for clipe, ids in definicoes do
        local sequencia = Provedor:GetKeyframeSequenceAsync("rbxassetid://" .. ids[2])
        sequencia.Name = nome .. "_" .. clipe
        local quantidade = 0
        for _, quadro in sequencia:GetKeyframes() do
            for _, pose in quadro:GetDescendants() do
                if pose:IsA("Pose") and pose.Name == "Root" then
                    assert(
                        pose.CFrame.Position.Magnitude < 0.01,
                        "Osso raiz ainda deslocado: " .. sequencia.Name
                    )
                    quantidade += 1
                end
            end
        end
        assert(quantidade > 0, "Animacao sem osso raiz")
        sequencia:SetAttribute("VersaoEspacoRaiz", 2)
        preparadas[clipe] = sequencia
    end
    local arquivo = Instance.new("Folder")
    arquivo.Name = "BackupRaiz_" .. nome .. "_" .. os.time()
    arquivo.Parent = Deposito
    catalogo:Clone().Parent = arquivo
    local quantidade = 0
    for _, animacao in catalogo:GetChildren() do
        if animacao:IsA("Animation") then
            for _, ids in definicoes do
                if animacao.AnimationId == "rbxassetid://" .. ids[1] then
                    animacao.AnimationId = "rbxassetid://" .. ids[2]
                    animacao:SetAttribute("VersaoEspacoRaiz", 2)
                    quantidade += 1
                    break
                end
            end
        end
    end
    for _, sequencia in preparadas do
        local anterior = fontes:FindFirstChild(sequencia.Name)
        if anterior then
            anterior.Parent = arquivo
        end
        sequencia.Parent = fontes
    end
    return quantidade
end

return Corretor

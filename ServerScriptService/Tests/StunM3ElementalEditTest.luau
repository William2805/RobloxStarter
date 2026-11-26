--!strict

-- Isola o caminho de impacto, sem jogadores, fisica ou animacoes em execucao.
return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local fonte = script.Parent.Parent.Services.CombatService.Source
    local inicio = assert(fonte:find("function CombatService:ResolverImpactoBase", 1, true))
    local fim = assert(fonte:find("-- O adaptador booleano", inicio, true))
    local trecho = fonte:sub(inicio, fim - 1)
    local modulo = Instance.new("ModuleScript")
    modulo.Source = [[
return function(ambiente)
    local CombatService = ambiente.Combate
    local Players = ambiente.Jogadores
    local WorldService = { EstaEmZonaSegura = function() return false end }
    local bonecosRegistrados = {}
    local obterRaizModelo = function(modelo) return modelo.HumanoidRootPart end
    local obterEstadoCombate = function() return { ImuneStunBasicoAte = 0 } end
    local possuiLinhaVisao = function() return true end
    local CombatRules = { estaInvulneravel = function() return false end }
    local RegrasImpacto = { PodeAtingir = function() return true end, Bloqueia = function() return true end }
    local AnimadorEstadosCombate = { Reproduzir = function() end }
    local RemotoCombate = { FireAllClients = function() end }
    local Workspace = { GetServerTimeNow = function() return 100 end }
    local ConfiguracaoImpactos = { DuracaoStun = 0.5 }
    local ConfiguracaoElemental = { Combo = { {}, {}, { DuracaoStun = 1.6 } } }
    local ConfiguracaoDash = { ReducaoEvasivoPorDano = 2 }
    local recargasEvasivo = ambiente.RecargasEvasivo
    local RegistroInventario = { RegistrarConfronto = function() end }
    local HabilidadesEspadas = { AoReceberDano = function() end, ResisteInterrupcao = function() return false end }
]] .. trecho .. "\nreturn CombatService\nend"
    modulo.Parent = game.ServerStorage
    local recipiente = Instance.new("Folder")
    local atacante = Instance.new("Model")
    local alvo = Instance.new("Model")
    atacante.Parent = recipiente
    alvo.Parent = recipiente
    for _, modelo in { atacante, alvo } do
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Parent = modelo
        Instance.new("Humanoid").Parent = modelo
    end
    alvo.HumanoidRootPart.Position = Vector3.zAxis * 5
    local bloqueando = false
    local atributos = {}
    local jogador = {
        GetAttribute = function()
            return bloqueando
        end,
        SetAttribute = function(_, nome, valor)
            atributos[nome] = valor
        end,
    }
    local prazos = {}
    local combate = {
        Atordoar = function(_, _, duracao: number)
            table.insert(prazos, duracao)
        end,
    }
    local sucesso, erro = pcall(function()
        local servico = require(modulo)({
            Combate = combate,
            RecargasEvasivo = { [jogador] = 110 },
            Jogadores = {
                GetPlayerFromCharacter = function(_, modelo)
                    return if modelo == alvo then jogador else nil
                end,
            },
        })
        atacante:SetAttribute("IAElemental", true)
        assert(servico:ResolverImpactoBase(atacante, alvo, { Dano = 1, GolpeElemental = "m3" }))
        assert(prazos[1] == 1.6)
        assert(atributos.EvasivoDisponivelEm == 108)
        assert(servico:ResolverImpactoBase(atacante, alvo, { Dano = 1, GolpeElemental = "m2" }))
        assert(prazos[2] == 0.5)
        atacante:SetAttribute("IAElemental", false)
        assert(servico:ResolverImpactoBase(atacante, alvo, { Dano = 1, GolpeElemental = "m3" }))
        assert(prazos[3] == 0.5, "Outra criatura recebeu o stun exclusivo do m3")
        bloqueando = true
        assert(not servico:ResolverImpactoBase(atacante, alvo, { Dano = 1, GolpeElemental = "m3" }))
        assert(#prazos == 3, "Bloqueio aplicou stun")
        assert(atributos.EvasivoDisponivelEm == 104, "Bloqueio nao reduz a recarga")
    end)
    recipiente:Destroy()
    modulo:Destroy()
    assert(sucesso, tostring(erro))
end

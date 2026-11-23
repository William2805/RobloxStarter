--!strict

return function()
    -- Le o Source do CombatService: exclusivo de Edit (em Play, Source e bloqueado).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local fonte = script.Parent.Parent.Services.CombatService.Source
    local inicio = assert(fonte:find("function CombatService:TentarEsquiva", 1, true))
    local fim = assert(fonte:find("function CombatService:TentarImpactoArcano", inicio, true))
    local trecho = fonte:sub(inicio, fim - 1)
    trecho = trecho:gsub("or not raiz:CanSetNetworkOwnership%(%)", "or not ambiente.PodeRede")
    local modulo = Instance.new("ModuleScript")
    modulo.Source = [[
return function(ambiente)
    local CombatService = ambiente.Combate
    local obterEstadoCombate = function() return ambiente.Estado end
    local atualizarAcao = function() end
    local obterPartesPersonagem = function() return ambiente.Personagem, ambiente.Humanoide, ambiente.Raiz end
    local Workspace = { GetServerTimeNow = function() return ambiente.Tempo end }
    local RegrasDash = {
        ObterDirecaoHorizontal = function(direcao) return direcao end,
        PermiteEvasivo = function(modalidade)
            return modalidade == "Tras" or modalidade == "Direita" or modalidade == "Esquerda"
        end,
    }
    local ServicoRagdoll = { Restaurar = function() ambiente.Restauracoes += 1 end }
    local ServicoDash = {
        Tentar = function(_, direcao, modalidade, estado, _, _, evasivo)
            assert(estado.Action == "Idle" and not estado.Ragdoll and evasivo)
            ambiente.Direcao = direcao
            ambiente.Modalidade = modalidade
            return ambiente.Aceitar
        end,
    }
    local ConfiguracaoDash = { RecargaEvasivo = 30 }
    local recargasEvasivo = ambiente.Recargas
    local combatStates = ambiente.Estados
]] .. trecho .. "\nreturn CombatService\nend"
    modulo.Parent = game.ServerStorage
    local modelo = Instance.new("Model")
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = modelo
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Parent = modelo
    local atributos = {}
    local jogador = {
        GetAttribute = function(_, nome)
            return atributos[nome]
        end,
        SetAttribute = function(_, nome, valor)
            atributos[nome] = valor
        end,
    }
    local estado = { Ragdoll = true, RagdollAte = os.clock() + 3, Action = "Ragdoll" }
    local ambiente = {
        Tempo = 100,
        PodeRede = true,
        Aceitar = true,
        Restauracoes = 0,
        Personagem = modelo,
        Humanoide = humanoide,
        Raiz = raiz,
        Estado = estado,
        Recargas = {},
        Estados = { [jogador] = estado },
        Combate = { AtualizarMovimento = function() end },
    }
    local sucesso, erro = pcall(function()
        local combate = require(modulo)(ambiente)
        modelo:SetAttribute("AgarradoElemental", true)
        assert(not combate:TentarEsquiva(jogador, Vector3.xAxis, "Tras", 1))
        assert(ambiente.Restauracoes == 0, "Agarrado nao pode escapar")
        modelo:SetAttribute("AgarradoElemental", false)
        assert(combate:TentarEsquiva(jogador, Vector3.xAxis, "Tras", 2))
        assert(ambiente.Restauracoes == 1 and atributos.EvasivoDisponivelEm == 130)
        estado.Ragdoll = true
        estado.Action = "Ragdoll"
        assert(not combate:TentarEsquiva(jogador, Vector3.xAxis, "Tras", 3))
        assert(ambiente.Restauracoes == 1, "Recarga deve impedir outra restauracao")
        ambiente.Recargas[jogador] = 0
        assert(not combate:TentarEsquiva(jogador, Vector3.zAxis, "Frente", 4))
        assert(ambiente.Restauracoes == 1, "Frontal não pode consumir o evasivo")
        for _, modalidade in { "Direita", "Esquerda", "Tras" } do
            ambiente.Recargas[jogador] = 0
            estado.Ragdoll = true
            estado.Action = "Ragdoll"
            assert(combate:TentarEsquiva(jogador, Vector3.xAxis, modalidade, 5))
            assert(ambiente.Modalidade == modalidade and ambiente.Direcao == Vector3.xAxis)
        end
    end)
    modelo:Destroy()
    modulo:Destroy()
    assert(sucesso, tostring(erro))
end

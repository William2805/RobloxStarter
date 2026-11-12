--!strict

return function()
    if game:GetService("RunService"):IsRunning() then
        return "Verificação de Source exclusiva do modo de edição"
    end
    local original = script.Parent.Parent.Services.CombatService
    local copia = original:Clone()
    copia.Source = copia.Source
        :gsub(
            "local InventoryService: any = nil",
            "local InventoryService: any = { ObterArmaEquipada = function() return true end }"
        )
        :gsub("local Notify: RemoteEvent", "local Notify: any = { FireClient = function() end }")
    copia.Parent = original.Parent
    local atributos: { [string]: any } = {}
    local personagem = Instance.new("Model")
    local jogador: any = {
        Character = personagem,
        SetAttribute = function(_, nome, valor)
            atributos[nome] = valor
        end,
    }
    local sucesso, motivo = pcall(function()
        local combate = require(copia)
        combate.PodeAgir = function()
            return true
        end
        combate.EncontrarAlvos = function()
            return { { Model = personagem } }
        end
        local dano = 0
        combate.ResolverImpacto = function(_, _, _, golpe)
            dano += golpe.Dano
        end
        assert(combate:TentarImpactoArcano(jogador, Vector3.zAxis))
        assert(dano == 35)
        assert(atributos.ImpactoArcanoDisponivelEm > workspace:GetServerTimeNow() + 3)
        assert(not combate:TentarImpactoArcano(jogador, Vector3.zAxis))
        assert(dano == 35, "recarga precisa impedir dano repetido")
    end)
    copia:Destroy()
    personagem:Destroy()
    assert(sucesso, motivo)
    return true
end

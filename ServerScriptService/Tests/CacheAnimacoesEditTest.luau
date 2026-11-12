--!strict

local Cache = require(game:GetService("ReplicatedStorage").Shared.Utils.CacheAnimacoes)

return function()
    local carregamentos, descartes = 0, 0
    local aoDestruir: (() -> ())? = nil
    local animador: any = {
        Destroying = {
            Once = function(_evento: any, retorno: () -> ())
                aoDestruir = retorno
            end,
        },
        LoadAnimation = function(_animador: any, _animacao: Animation)
            carregamentos += 1
            return {
                Destroy = function()
                    descartes += 1
                end,
            }
        end,
    }
    local primeira = Cache.Obter(animador, "rbxassetid://1", "Teste")
    assert(Cache.Obter(animador, "rbxassetid://1", "Teste") == primeira)
    assert(carregamentos == 1, "Reequipar deve reutilizar a trilha")
    Cache.Obter(animador, "rbxassetid://2", "Outra")
    assert(aoDestruir)
    local retorno = aoDestruir :: () -> ()
    retorno()
    assert(descartes == 2, "Destruir o Animator deve liberar todas as trilhas")
    Cache.Liberar(animador)
    assert(descartes == 2, "Limpeza deve ser idempotente")
    assert(Cache.Obter(animador, "rbxassetid://1", "NovoPersonagem") ~= primeira)
    Cache.Liberar(animador)
end

--!strict

local Apoio = require(script.Parent.ApoioTesouros)

return function()
    Apoio.Executar(function(contexto)
        local dados = require(contexto.Servicos.DataService)
        local servico = require(contexto.Servicos.ServicoInventarioEspadas)
        assert(dados:Carregar(contexto.Jogador))
        assert(dados:ObterEspadas(contexto.Jogador).StarterSword)
        assert(not dados:SelecionarEspada(contexto.Jogador, "UpgradedSword"))
        assert(not dados:SelecionarEspada(contexto.Jogador, "Inexistente"))
        assert(dados:DefinirOficinaComprada(contexto.Jogador))
        assert(dados:SelecionarEspada(contexto.Jogador, "StarterSword"))
        assert(dados:ObterEspadas(contexto.Jogador).UpgradedSword)
        local copia = dados:ObterEspadas(contexto.Jogador)
        copia.UpgradedSword = nil
        assert(dados:ObterEspadas(contexto.Jogador).UpgradedSword)
        local podeTrocar = false
        contexto.Jogador.FindFirstChildOfClass = function()
            return nil
        end
        local entregas = 0
        local evento = Instance.new("BindableEvent")
        evento.Parent = contexto.Servicos
        local remoto = {
            OnServerEvent = evento.Event,
            FireClient = function() end,
        }
        servico.Inicializar(dados, {
            GarantirArma = function()
                entregas += 1
            end,
        }, {
            PodeTrocarArma = function()
                return podeTrocar
            end,
        }, remoto :: any)
        assert(not servico.TentarEquipar(contexto.Jogador, "UpgradedSword"))
        assert(entregas == 0)
        podeTrocar = true
        assert(not servico.TentarEquipar(contexto.Jogador, {}))
        assert(not servico.TentarEquipar(contexto.Jogador, "Inexistente"))
        assert(servico.TentarEquipar(contexto.Jogador, "UpgradedSword"))
        assert(entregas == 1 and dados:ObterPerfil(contexto.Jogador).Equipment.WeaponLevel == 2)
        dados:Liberar(contexto.Jogador)
    end)
    return true
end

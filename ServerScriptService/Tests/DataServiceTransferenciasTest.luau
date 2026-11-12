--!strict

local Apoio = require(script.Parent.ApoioTesouros)

return function()
    Apoio.Executar(function(contexto)
        local dados = require(contexto.Servicos.DataService)
        assert(dados:Carregar(contexto.Jogador))
        local perfil = dados:ObterPerfil(contexto.Jogador)
        local carga = {
            InstanceId = "commit",
            Kind = "Treasure",
            RewardId = "CommonRelic",
            Tier = 0,
            Rarity = "Common",
            IncomePerSecond = 100,
            AcquiredAt = 100,
        }
        assert(dados:AdicionarCargaSegura(contexto.Jogador, carga))
        local origem = perfil.SecuredCargo
        assert(
            not dados:DepositarCargaNoPedestal(contexto.Jogador, 1.5, carga.InstanceId)
                and perfil.SecuredCargo == origem
        )
        local replicar = contexto.Jogador.SetAttribute
        contexto.Jogador.SetAttribute = function()
            error("falha de replicação simulada")
        end
        assert(
            dados:DepositarCargaNoPedestal(contexto.Jogador, 1, carga.InstanceId),
            "falha visual desfez commit"
        )
        assert(#perfil.SecuredCargo == 0 and perfil.Pedestals["1"].InstanceId == carga.InstanceId)
        assert(dados:RetirarCargaDoPedestal(contexto.Jogador, 1, carga.InstanceId))
        assert(#perfil.SecuredCargo == 1 and not perfil.Pedestals["1"])
        assert(
            not dados:RetirarCargaDoPedestal(contexto.Jogador, 1, carga.InstanceId),
            "retirada repetida aceita"
        )
        contexto.Jogador.SetAttribute = replicar
        -- Libera somente o perfil de memória desta cópia do serviço.
        dados:Liberar(contexto.Jogador)
    end)
end

--!strict

local CollectionService = game:GetService("CollectionService")

local Apoio = require(script.Parent.ApoioTesouros)
local Transferencias =
    require(game:GetService("ReplicatedStorage").Shared.Data.TransferenciasTesouros)

return function()
    Apoio.Executar(function(contexto)
        local jogador, servico, perfil = contexto.Jogador, contexto.Pedestais, contexto.Perfil
        local base = Instance.new("Model")
        base.Parent = contexto.PastaMundo
        local pedestal = Instance.new("Part")
        pedestal.Anchored, pedestal.CanTouch, pedestal.Parent = true, false, base
        pedestal:SetAttribute("SlotIndex", 1)
        CollectionService:AddTag(pedestal, "PedestalSlot")
        local mundo = {
            ObterBase = function()
                return base
            end,
            ObterProprietario = function()
                return jogador
            end,
            ObterPedestal = function(_self: any, _jogador: Player, indice: number)
                return if indice == 1 then pedestal else nil
            end,
        }
        contexto.Dados.DepositarCargaNoPedestal = function(
            _self: any,
            _jogador: Player,
            indice: number,
            identificador: string
        )
            local colecoes = Transferencias.PrepararDeposito(
                perfil,
                indice,
                identificador,
                contexto.Relogio.Agora()
            )
            if not colecoes then
                return false
            end
            perfil.SecuredCargo, perfil.Pedestals = colecoes.Cargas, colecoes.Pedestais
            return true
        end
        contexto.Dados.RetirarCargaDoPedestal = function(
            _self: any,
            _jogador: Player,
            indice: number,
            identificador: string
        )
            local colecoes = Transferencias.PrepararRetirada(
                perfil,
                indice,
                identificador,
                contexto.Relogio.Agora()
            )
            if not colecoes then
                return false
            end
            perfil.SecuredCargo, perfil.Pedestals = colecoes.Cargas, colecoes.Pedestais
            return true
        end
        servico:Inicializar(
            contexto.Dados,
            mundo,
            contexto.Inventario,
            contexto.Notificacao,
            contexto.Relogio
        )
        servico:Inicializar(
            contexto.Dados,
            mundo,
            contexto.Inventario,
            contexto.Notificacao,
            contexto.Relogio
        )
        perfil.SecuredCargo = {
            {
                InstanceId = "pedestal-teste",
                Kind = "Chest",
                RewardId = "CommonRelic",
                Rarity = "Common",
                Tier = 1,
                IncomePerSecond = 100,
                AcquiredAt = 1000,
            },
        }
        contexto.Equipar("pedestal-teste")
        pedestal:SetAttribute("SlotIndex", 1.5)
        assert(not servico:InteragirComPedestal(jogador, pedestal), "slot fracionário aceito")
        pedestal:SetAttribute("SlotIndex", 1)
        jogador:SetAttribute("Ragdoll", true)
        assert(not servico:InteragirComPedestal(jogador, pedestal), "derrubado interagiu")
        jogador:SetAttribute("Ragdoll", false)
        assert(servico:InteragirComPedestal(jogador, pedestal))
        assert(#perfil.SecuredCargo == 0 and perfil.Pedestals["1"].State == "Opening")
        assert(not servico:InteragirComPedestal(jogador, pedestal), "baú em abertura retirado")
        local pendentes = contexto.ObterPendentes()
        servico:RestaurarPedestais(jogador)
        servico:AgendarAberturaPedestal(jogador, 1, "pedestal-teste")
        assert(contexto.ObterPendentes() == pendentes, "abertura duplicou agendamentos")
        local registro = perfil.Pedestals["1"]
        local prazo = registro.OpenCompleteAt
        -- Renderizar no futuro não conclui nem altera dados do registro.
        contexto.Visualizador:RenderizarPedestal(pedestal, registro, prazo + 100)
        assert(
            registro.State == "Opening"
                and registro.OpenCompleteAt == prazo
                and contexto.Contagem.Conclusoes == 0
        )
        contexto.Avancar(prazo - contexto.Relogio.Agora() + 1)
        assert(
            registro.State == "Displayed" and contexto.Contagem.Conclusoes == 1,
            "abertura não concluiu exatamente uma vez"
        )
        assert(servico:InteragirComPedestal(jogador, pedestal))
        assert(not perfil.Pedestals["1"] and #perfil.SecuredCargo == 1)
        assert(perfil.SecuredCargo[1].IncomePerSecond == 100)
        perfil.Pedestals["1"] = {
            InstanceId = "antigo",
            DefinitionId = "CommonRelic",
            IncomePerSecond = 100,
            State = "Opening",
            OpenCompleteAt = contexto.Relogio.Agora() + 1,
        }
        servico:AgendarAberturaPedestal(jogador, 1, "antigo")
        perfil.Pedestals["1"].InstanceId = "substituido"
        contexto.Avancar(2)
        assert(contexto.Contagem.Conclusoes == 1, "timer concluiu GUID substituído")
        servico:AgendarAberturaPedestal(jogador, 1, "substituido")
        assert(contexto.Contagem.Conclusoes == 2)
        perfil.Pedestals["1"] = {
            InstanceId = "saida",
            DefinitionId = "CommonRelic",
            IncomePerSecond = 100,
            State = "Opening",
            OpenCompleteAt = contexto.Relogio.Agora() + 1,
        }
        servico:AgendarAberturaPedestal(jogador, 1, "saida")
        servico:LiberarJogador(jogador)
        contexto.Avancar(2)
        assert(perfil.Pedestals["1"].State == "Opening", "saída manteve timer ativo")
        servico:AgendarAberturaPedestal(jogador, 1, "saida")
        local concluidas = contexto.Contagem.Conclusoes
        perfil.Pedestals["1"] = {
            InstanceId = "parada",
            DefinitionId = "CommonRelic",
            IncomePerSecond = 100,
            State = "Opening",
            OpenCompleteAt = contexto.Relogio.Agora() + 1,
        }
        servico:AgendarAberturaPedestal(jogador, 1, "parada")
        servico:Parar()
        contexto.Avancar(2)
        assert(contexto.Contagem.Conclusoes == concluidas, "encerramento manteve timer ativo")
    end)
end

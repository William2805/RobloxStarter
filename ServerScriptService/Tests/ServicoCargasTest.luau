--!strict

local CollectionService = game:GetService("CollectionService")

local Apoio = require(script.Parent.ApoioTesouros)
local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)

return function()
    Apoio.Executar(function(contexto)
        local cargas = contexto.Cargas
        local jogador = contexto.Jogador
        local interacoes = 0
        local pedestais = {
            InteragirComPedestal = function()
                interacoes += 1
            end,
        }
        cargas:Inicializar(
            contexto.Dados,
            contexto.Inventario,
            pedestais,
            contexto.Notificacao,
            contexto.Interacao,
            contexto.Relogio
        )
        -- Repetir a inicialização não duplica vínculos ou mantém callbacks antigos.
        cargas:Inicializar(
            contexto.Dados,
            contexto.Inventario,
            pedestais,
            contexto.Notificacao,
            contexto.Interacao,
            contexto.Relogio
        )
        local alvo = Instance.new("Part")
        alvo.Parent = contexto.PastaMundo
        contexto.DispararInteracao(jogador, "Pedestal", alvo)
        task.wait()
        assert(interacoes == 1, "reinicialização duplicou o remote")
        local modelo = cargas:CriarBau("CommonRelic", 1, Vector3.zero, nil)
        local segundo = cargas:CriarBau("CommonRelic", 1, Vector3.zero, nil)
        local identificador = modelo:GetAttribute("CargoInstanceId")
        jogador:SetAttribute("Ragdoll", true)
        assert(not cargas:TentarColetar(jogador, identificador), "derrubado coletou")
        jogador:SetAttribute("Ragdoll", false)
        contexto.Humanoide.Health = 0
        assert(not cargas:TentarColetar(jogador, identificador), "morto coletou")
        contexto.Humanoide.Health = 100
        local entregar = contexto.Inventario.EntregarCargaVulneravel
        contexto.Inventario.EntregarCargaVulneravel = function()
            return nil
        end
        assert(
            not cargas:TentarColetar(jogador, identificador) and modelo.Parent,
            "falha de entrega apagou drop"
        )
        contexto.Inventario.EntregarCargaVulneravel = function()
            assert(
                not cargas:TentarColetar(jogador, identificador),
                "reserva permitiu coleta concorrente"
            )
            assert(
                not cargas:TentarColetar(jogador, segundo:GetAttribute("CargoInstanceId")),
                "reserva do jogador permitiu segunda carga"
            )
            return entregar()
        end
        assert(cargas:TentarColetar(jogador, identificador))
        local copia = assert(cargas:ObterCargaTransportada(jogador))
        copia.InstanceId = "alterado"
        assert(
            cargas:ObterCargaTransportada(jogador).InstanceId == identificador,
            "consulta expôs estado interno"
        )
        local criar = contexto.Visualizador.CriarModeloMundo
        contexto.Visualizador.CriarModeloMundo = function()
            error("falha de modelo simulada")
        end
        -- O serviço resolve o visualizador dinamicamente para permitir falhas isoladas.
        assert(not cargas:Soltar(jogador), "queda deveria falhar sem modelo")
        assert(cargas:ObterCargaTransportada(jogador), "queda falha perdeu posse")
        contexto.Visualizador.CriarModeloMundo = criar
        assert(cargas:Soltar(jogador))
        assert(not cargas:TentarColetar(jogador, identificador), "bloqueio da queda ignorado")
        contexto.Avancar(TreasureConfig.DropPickupLockSeconds + 0.01)
        assert(cargas:TentarColetar(jogador, identificador))
        local zona = Instance.new("Part")
        zona.Anchored, zona.CanTouch, zona.Size, zona.Parent =
            true, false, Vector3.new(20, 20, 20), contexto.PastaMundo
        assert(not cargas:TentarProtegerNaEntrada(jogador, zona), "zona sem tag aceitou extração")
        CollectionService:AddTag(zona, "CaveExtractionZone")
        zona.Position = Vector3.new(100, 0, 0)
        assert(not cargas:TentarProtegerNaEntrada(jogador, zona), "extração fora da zona aceita")
        zona.Position = Vector3.zero
        local adicionar = contexto.Dados.AdicionarCargaSegura
        contexto.Dados.AdicionarCargaSegura = function()
            return false
        end
        assert(
            not cargas:TentarProtegerNaEntrada(jogador, zona)
                and cargas:ObterCargaTransportada(jogador),
            "extração recusada perdeu carga"
        )
        contexto.Dados.AdicionarCargaSegura = adicionar
        contexto.Inventario.ReconciliarCargasSeguras = function()
            error("falha visual simulada")
        end
        assert(cargas:TentarProtegerNaEntrada(jogador, zona))
        assert(#contexto.Perfil.SecuredCargo == 1 and not cargas:ObterCargaTransportada(jogador))
        assert(
            not cargas:TentarProtegerNaEntrada(jogador, zona),
            "extração repetida duplicou carga"
        )
        local prioritario = table.clone(jogador)
        prioritario.UserId = jogador.UserId + 1
        local reservado = cargas:CriarBau("CommonRelic", 1, Vector3.zero, prioritario)
        local reservadoId = reservado:GetAttribute("CargoInstanceId")
        assert(not cargas:TentarColetar(jogador, reservadoId), "prioridade ignorada")
        contexto.Avancar(TreasureConfig.ContributorPrioritySeconds + 0.01)
        assert(cargas:TentarColetar(jogador, reservadoId))
        contexto.Avancar(TreasureConfig.SpawnLifetimeSeconds + 1)
        assert(cargas:ObterCargaTransportada(jogador), "expiração antiga apagou carga carregada")
        assert(cargas:Soltar(jogador))
        contexto.Avancar(TreasureConfig.DropLifetimeSeconds + 1)
        assert(not cargas:TentarColetar(jogador, reservadoId), "drop expirado continua coletável")
        local encerrado = cargas:CriarBau("CommonRelic", 1, Vector3.zero, nil)
        cargas:Parar()
        contexto.Avancar(TreasureConfig.SpawnLifetimeSeconds + 1)
        assert(not encerrado.Parent, "encerramento deixou drop ativo")
    end)
end

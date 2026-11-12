--!strict

local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared

local ProfileSchema = require(Shared.Data.ProfileSchema)
local Types = require(Shared.Types)

local ApoioTesouros = {}

-- Cada teste usa cópias dos módulos: nenhuma dependência injetada substitui
-- serviços da partida e nenhum perfil real é carregado.
function ApoioTesouros.Criar()
    local pasta = Instance.new("Folder")
    pasta.Name, pasta.Parent = "RUM_TesteTesouros", ServerStorage
    local pastaMundo = Instance.new("Folder")
    pastaMundo.Name, pastaMundo.Parent = "RUM_TesteTesouros", workspace
    local pastaCargasAnterior = workspace:FindFirstChild("RUM_DroppedTreasures")
    local servicos = script.Parent.Parent.Services:Clone()
    servicos.Parent = pasta
    local personagem = Instance.new("Model")
    personagem.Parent = pasta
    local raiz = Instance.new("Part")
    raiz.Name, raiz.Anchored, raiz.Parent = "HumanoidRootPart", true, personagem
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = personagem
    local atributos: { [string]: any } = {}
    local jogador = {
        UserId = -1001,
        DisplayName = "Teste",
        Parent = Players,
        Character = personagem,
        GetAttribute = function(_self: any, nome: string): any
            return atributos[nome]
        end,
        SetAttribute = function(_self: any, nome: string, valor: any)
            atributos[nome] = valor
        end,
    }
    local agora = 1000
    local agenda: { { Prazo: number, Executar: () -> () } } = {}
    local relogio = {
        Agora = function(): number
            return agora
        end,
        Monotono = function(): number
            return agora
        end,
        Adiar = function(segundos: number, executar: () -> ())
            table.insert(agenda, { Prazo = agora + segundos, Executar = executar })
        end,
    }
    local perfil = ProfileSchema.criarPadrao(agora)
    local contagem = { Salvos = 0, Entregas = 0, Reconciliacoes = 0, Conclusoes = 0 }
    local vulneravel: Tool? = nil
    local equipada: Tool? = nil
    local inventario = {
        PossuiCargaVulneravel = function(): boolean
            return vulneravel ~= nil
        end,
        EntregarCargaVulneravel = function(): Tool?
            contagem.Entregas += 1
            vulneravel = Instance.new("Tool")
            return vulneravel
        end,
        RemoverCargaVulneravel = function()
            if vulneravel then
                vulneravel:Destroy()
            end
            vulneravel = nil
        end,
        ReconciliarCargasSeguras = function()
            contagem.Reconciliacoes += 1
        end,
        ObterCargaEquipada = function(): Tool?
            return equipada
        end,
    }
    local dados = {
        ObterPerfil = function(): Types.PlayerProfileV4
            return perfil
        end,
        ObterQuantidadeCargasSeguras = function(): number
            return #perfil.SecuredCargo
        end,
        AdicionarCargaSegura = function(
            _self: any,
            _jogador: Player,
            registro: Types.SecuredCargoRecord
        ): boolean
            if not ProfileSchema.podeAdicionarCargaSegura(perfil, registro) then
                return false
            end
            table.insert(perfil.SecuredCargo, table.clone(registro))
            return true
        end,
        Salvar = function()
            contagem.Salvos += 1
        end,
        ConcluirAberturaPedestal = function(
            _self: any,
            _jogador: Player,
            indice: number,
            identificador: string
        ): boolean
            local registro = perfil.Pedestals[tostring(indice)]
            if
                not registro
                or registro.InstanceId ~= identificador
                or registro.State ~= "Opening"
                or registro.OpenCompleteAt > agora
            then
                return false
            end
            registro.State, registro.OpenCompleteAt = "Displayed", 0
            contagem.Conclusoes += 1
            return true
        end,
    }
    local notificacao = { FireClient = function() end, FireAllClients = function() end }
    local eventoInteracao = Instance.new("BindableEvent")
    eventoInteracao.Parent = pasta
    local interacao = { OnServerEvent = eventoInteracao.Event }
    local cargas = require(servicos.ServicoCargas)
    local pedestais = require(servicos.ServicoPedestais)
    local visualizador = require(servicos.VisualizadorTesouros)
    return {
        Pasta = pasta,
        PastaMundo = pastaMundo,
        Servicos = servicos,
        Jogador = jogador,
        Raiz = raiz,
        Humanoide = humanoide,
        Perfil = perfil,
        Inventario = inventario,
        Dados = dados,
        Contagem = contagem,
        Notificacao = notificacao,
        Interacao = interacao,
        Relogio = relogio,
        DispararInteracao = function(jogadorAlvo: any, acao: string, alvo: any)
            eventoInteracao:Fire(jogadorAlvo, acao, alvo)
        end,
        Cargas = cargas,
        Pedestais = pedestais,
        Visualizador = visualizador,
        Avancar = function(segundos: number)
            local destino = agora + segundos
            local executados = 0
            while true do
                table.sort(agenda, function(a, b)
                    return a.Prazo < b.Prazo
                end)
                if not agenda[1] or agenda[1].Prazo > destino then
                    break
                end
                local proximo = table.remove(agenda, 1)
                agora = proximo.Prazo
                proximo.Executar()
                executados += 1
                assert(executados < 10000, "agendamento não convergiu")
            end
            agora = destino
        end,
        ObterPendentes = function(): number
            return #agenda
        end,
        Equipar = function(identificador: string)
            if equipada then
                equipada:Destroy()
            end
            equipada = Instance.new("Tool")
            equipada:SetAttribute("CargoInstanceId", identificador)
        end,
        Limpar = function()
            cargas:Parar()
            pedestais:Parar()
            inventario.RemoverCargaVulneravel()
            if equipada then
                equipada:Destroy()
            end
            pasta:Destroy()
            pastaMundo:Destroy()
            local pastaCargas = workspace:FindFirstChild("RUM_DroppedTreasures")
            if not pastaCargasAnterior and pastaCargas and #pastaCargas:GetChildren() == 0 then
                pastaCargas:Destroy()
            end
        end,
    }
end

function ApoioTesouros.Executar(executar: (any) -> ())
    local contexto = ApoioTesouros.Criar()
    local sucesso, erro = pcall(executar, contexto)
    contexto.Limpar()
    assert(sucesso, tostring(erro))
end

return ApoioTesouros

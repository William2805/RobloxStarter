--!strict

return function()
    local pasta = Instance.new("Folder")
    pasta.Parent = workspace
    local controlador: any = nil
    local sucesso, erro = pcall(function()
        local gui = Instance.new("Folder")
        gui.Parent = pasta
        local removido = Instance.new("BindableEvent")
        removido.Parent = pasta
        local adicionado = Instance.new("BindableEvent")
        adicionado.Parent = pasta
        local porta = Instance.new("Model")
        porta.Parent = pasta
        local camada = Instance.new("Part")
        camada.Anchored = true
        camada:SetAttribute("IndiceNevoa", 1)
        camada.Parent = porta
        local origem = camada.CFrame
        local receber: any = nil
        local renderizar: any = nil
        local enviados = 0
        local falhas = 0
        local antecipadas = 0
        local remoto = {
            OnClientEvent = {
                Connect = function(_eu: any, retorno: any)
                    receber = retorno
                    return {
                        Disconnect = function()
                            receber = nil
                        end,
                    }
                end,
            },
            FireServer = function(_eu: any, acao: string, id: string, versaoSala: number?)
                if acao == "SolicitarSalas" then
                    return
                elseif acao == "SalaPronta" then
                    assert(id == "sala" and versaoSala == 1)
                    antecipadas += 1
                elseif acao == "FalhaCarregamento" then
                    assert(id == "falhou")
                    falhas += 1
                else
                    assert(acao == "Pronto" and id == "primeira")
                    enviados += 1
                end
            end,
        }
        local ambiente: any = { Pasta = pasta, Tempo = 100 }
        local manifesto = { { Tipo = "Imagem", Textura = "rbxassetid://123" } }
        ambiente.Permitir = false
        local carregamentos = 0
        ambiente.PreparadorVisual = {
            Carregar = function(recebido: any, _prazo: number, vigente: () -> boolean)
                assert(recebido == manifesto, "Manifesto visual deve acompanhar a preparacao")
                carregamentos += 1
                while not ambiente.Permitir and vigente() do
                    task.wait(0.01)
                end
                return not ambiente.Falhar and vigente(), "falha simulada"
            end,
        }
        ambiente.Jogadores = {
            LocalPlayer = {
                Character = nil,
                CharacterRemoving = removido.Event,
                WaitForChild = function()
                    return gui
                end,
            },
        }
        ambiente.Armazenamento = {
            Shared = game.ReplicatedStorage.Shared,
            WaitForChild = function()
                return {
                    WaitForChild = function()
                        return remoto
                    end,
                }
            end,
        }
        ambiente.Colecao = {
            GetTagged = function()
                return { porta }
            end,
            GetInstanceAddedSignal = function()
                return adicionado.Event
            end,
            GetInstanceRemovedSignal = function()
                return adicionado.Event
            end,
        }
        ambiente.Ciclo = {
            RenderStepped = {
                Connect = function(_eu: any, retorno: any)
                    renderizar = retorno
                    return {
                        Disconnect = function()
                            renderizar = nil
                        end,
                    }
                end,
            },
        }
        ambiente.Animacoes = {
            Create = function(_eu: any, objeto: any, _tempo: any, valores: any)
                return {
                    Play = function()
                        for nome, valor in valores do
                            objeto[nome] = valor
                        end
                    end,
                }
            end,
        }
        ambiente.Mundo = {
            StreamingEnabled = false,
            GetServerTimeNow = function()
                return ambiente.Tempo
            end,
            Raycast = function()
                return { Normal = Vector3.yAxis }
            end,
        }
        local fonte = game.ReplicatedStorage.Client.Controllers.ControladorSalasChefe.Source
        for _, nome in { "Jogadores", "Armazenamento", "Colecao", "Ciclo", "Animacoes" } do
            fonte = fonte:gsub(
                "local " .. nome .. " = [^\n]+",
                "local " .. nome .. " = ambiente." .. nome
            )
        end
        fonte = fonte:gsub(
            "local PreparadorVisual = [^\n]+",
            "local PreparadorVisual = ambiente.PreparadorVisual"
        )
        fonte = fonte:gsub(
            "camada:IsDescendantOf%(workspace%)",
            "camada:IsDescendantOf(ambiente.Pasta)"
        )
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\nlocal workspace=ambiente.Mundo\n"
            .. fonte
            .. "\nend"
        modulo.Parent = pasta
        controlador = require(modulo)(ambiente)
        controlador.Iniciar()
        assert(receber and renderizar)
        local tardia = Instance.new("Part")
        tardia.Anchored = true
        tardia:SetAttribute("IndiceNevoa", 2)
        tardia.Parent = porta
        local origemTardia = tardia.CFrame
        task.wait(0.05)
        renderizar()
        assert(tardia.CFrame ~= origemTardia, "Camada recebida depois da tag tambem anima")
        local tela = gui:FindFirstChild("SalasChefe") :: ScreenGui
        local texto = tela.PrazoSaida :: TextLabel
        local cortina = tela.TransicaoNevoa :: Frame
        receber("Estado", "sala", "Recompensa", 130)
        renderizar()
        assert(texto.Visible and texto.Text:find("30s") and camada.CFrame ~= origem)
        ambiente.Tempo = 129
        renderizar()
        assert(texto.Text:find("1s"))
        receber("Antecipar", "sala", Vector3.zero, { Versao = 1, Conteudo = manifesto })
        task.wait(0.1)
        assert(
            antecipadas == 0 and cortina.BackgroundTransparency == 1,
            "Pre-carga ocorre em segundo plano, sem transicao"
        )
        ambiente.Permitir = true
        task.wait(0.35)
        assert(antecipadas == 1 and carregamentos == 1)
        local destino = { Sala = "sala", Versao = 1 }
        receber("Preparar", "primeira", Vector3.zero, destino)
        task.wait(0.3)
        assert(carregamentos == 1, "Portal nao pode recarregar os assets")
        assert(
            enviados == 1 and cortina.BackgroundTransparency == 0,
            "So confirma chegada com piso carregado"
        )
        receber("Concluir", "primeira")
        assert(cortina.BackgroundTransparency == 1)
        receber("Preparar", "cancelada", Vector3.zero, destino)
        receber("Cancelar", "cancelada")
        task.wait(0.3)
        assert(enviados == 1, "Transicao cancelada nao confirma token antigo")
        receber("Preparar", "falhou", Vector3.zero, { Sala = "sala", Versao = 2 })
        task.wait(0.1)
        assert(
            enviados == 1 and falhas == 1 and cortina.BackgroundTransparency == 1,
            "Falha visual cancela sem transferir o jogador"
        )
        receber("Estado", "sala", "Encerrando", 130)
        assert(not texto.Visible)
        receber("Retornar", "sala")
        receber("Limpar", "sala")
        assert(cortina.BackgroundTransparency == 1 and not texto.Visible)
        controlador.Parar()
        assert(
            not receber
                and not renderizar
                and not gui:FindFirstChild("SalasChefe")
                and camada.CFrame == origem
        )
    end)
    if controlador then
        controlador.Parar()
    end
    pasta:Destroy()
    assert(sucesso, erro)
end

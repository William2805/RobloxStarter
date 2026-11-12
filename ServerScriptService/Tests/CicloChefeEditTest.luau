--!strict

return function()
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local servico: any = nil
    local sucesso, erro = pcall(function()
        local ambiente: any = { Pasta = pasta, Premios = 0, Conclusoes = 0 }
        ambiente.Animador = {
            novo = function()
                return {
                    ReproduzirParado = function() end,
                    ReproduzirMorte = function() end,
                    Destruir = function() end,
                }
            end,
        }
        ambiente.Posicionador = {
            ObterQuadroNascimento = function(_modelo: Model, origem: BasePart)
                return origem.CFrame + Vector3.new(0, 3, 0)
            end,
        }
        local fonte = script.Parent.Parent.Services.EnemyService.Source
        fonte = fonte:gsub("local Workspace = [^\n]+", "local Workspace = ambiente.Pasta")
        fonte =
            fonte:gsub("local EnemyAnimator = [^\n]+", "local EnemyAnimator = ambiente.Animador")
        fonte =
            fonte:gsub("local Posicionador = [^\n]+", "local Posicionador = ambiente.Posicionador")
        fonte = fonte:gsub("root:SetNetworkOwner%(nil%)", "assert(root ~= nil)")
        fonte =
            fonte:gsub("states%[model%] = state", "states[model] = state; ambiente.Estado=state")
        fonte = fonte:gsub("task.delay%(", "ambiente.Adiar(")
        ambiente.Adiar = function() end
        local servicos = script.Parent.Parent.Services:Clone()
        servicos.Parent = pasta
        local modulo = Instance.new("ModuleScript")
        modulo.Name = "InimigosSobTeste"
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = servicos
        servico = require(modulo)(ambiente)
        servico.ExecutarIA = function() end -- Nenhuma IA ou animacao real e iniciada em Edit.
        local cargas = {
            CriarBau = function()
                ambiente.Premios += 1
                local bau = Instance.new("Model")
                bau:SetAttribute("CargoInstanceId", "bau-chefe")
                bau.Parent = pasta
                return bau
            end,
        }
        servico:Inicializar({}, cargas, { FireClient = function() end })
        local sala = Instance.new("Model")
        sala.Parent = pasta
        local limites = Instance.new("Part")
        limites.Parent = sala
        local ancora = Instance.new("Part")
        ancora.Parent = sala
        local jogador: any = {
            Parent = game:GetService("Players"),
            GetAttribute = function()
                return 0
            end,
        }
        local outro: any = {}
        local contexto = {
            EncounterId = "teste-chefe",
            SocketId = "teste-chefe",
            Room = sala,
            RoomBounds = limites,
            EnemyAnchor = ancora,
            LootAnchor = ancora,
            ReturnPoint = ancora,
            AguardarOcupante = true,
        }

        local function concluir(recarga: number, id: string?)
            assert(recarga > 0 and id == "bau-chefe")
            ambiente.Conclusoes += 1
        end
        local modelo = assert(servico:CriarEncontro(contexto, "CaveGuardian", concluir))
        assert(math.abs(modelo:GetScale() - 1.5) < 0.001)
        assert(modelo:FindFirstChildOfClass("Humanoid").MaxHealth == 1000)
        assert(modelo:FindFirstChildOfClass("Humanoid").Health == 1000)
        assert(
            modelo:GetAttribute("AguardandoOcupante")
                and not servico:AplicarDano(modelo, 10, jogador),
            "Chefe antecipado nao recebe dano antes da entrada"
        )
        -- A pré-carga é simulada: este teste não reproduz nem carrega animações.
        modelo:SetAttribute("AnimacoesElementalProntas", true)
        assert(servico:AtivarEncontro("teste-chefe", jogador))
        assert(
            not servico:AtivarEncontro("teste-chefe", outro),
            "Ativacao nao troca o ocupante de um chefe em combate"
        )
        local vida = modelo:FindFirstChildOfClass("Humanoid").Health
        assert(
            not servico:AplicarDano(modelo, 10, outro),
            "Outro jogador nao interfere na arena individual"
        )
        assert(servico:AplicarDano(modelo, 10, jogador))
        local antigo = ambiente.Estado
        servico:EncerrarEncontro("teste-chefe")
        servico:AoMorrer(antigo)
        assert(
            not modelo.Parent and ambiente.Premios == 0 and ambiente.Conclusoes == 0,
            "Desistencia nao concede recompensa"
        )
        local novo = assert(servico:CriarEncontro(contexto, "CaveGuardian", concluir))
        novo:SetAttribute("AnimacoesElementalProntas", true)
        assert(servico:AtivarEncontro("teste-chefe", jogador))
        assert(
            novo:FindFirstChildOfClass("Humanoid").Health == vida,
            "Nova tentativa restaura vida completa"
        )
        assert(servico:AplicarDano(novo, 10, jogador))
        servico:AoMorrer(ambiente.Estado)
        servico:AoMorrer(ambiente.Estado)
        assert(
            ambiente.Premios == 1 and ambiente.Conclusoes == 1,
            "Vitoria cria um bau e transmite sua identidade uma vez"
        )
    end)
    if servico then
        servico:EncerrarEncontro("teste-chefe")
    end
    pasta:Destroy()
    assert(sucesso, erro)
end

--!strict

return function()
    local temporario = Instance.new("Folder")
    temporario.Parent = game.ServerStorage
    local servico: any = nil
    local personagem = Instance.new("Model")
    personagem.Parent = temporario
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Parent = personagem
    local membro = Instance.new("Part")
    membro.Parent = personagem
    local sucesso, erro = pcall(function()
        local passo: any = nil
        local ambiente: any = { Tempo = 0, Contato = nil }
        ambiente.Ciclo = {
            PreSimulation = {
                Connect = function(_eu: any, retorno: any)
                    passo = retorno
                    return {
                        Disconnect = function()
                            passo = nil
                        end,
                    }
                end,
            },
        }
        ambiente.Mundo = {
            Raycast = function()
                return ambiente.Contato
            end,
        }
        local fonte = game.ServerScriptService.Services.ServicoImpulso.Source
        fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
        fonte = fonte
            :gsub("os%.clock%(%)", "ambiente.Tempo")
            :gsub("workspace:Raycast", "ambiente.Mundo:Raycast")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        servico = require(modulo)(ambiente)

        local function avancar(tempo: number)
            ambiente.Tempo = tempo
            assert(passo)
            passo(1 / 60)
        end
        -- Assemblies fora do Workspace permitem testar velocidades sem simular a partida.
        servico.Aplicar(personagem, Vector3.new(55, 0, 0), "Normal")
        assert(
            (raiz.AssemblyLinearVelocity - Vector3.new(55, 0, 0)).Magnitude < 0.001
                and math.abs(membro.AssemblyLinearVelocity.X - 55) < 0.001
        )
        raiz.AssemblyLinearVelocity = Vector3.new(55, -12, 0)
        membro.AssemblyLinearVelocity = Vector3.new(55, -7, 0)
        avancar(0.3)
        assert(
            raiz.AssemblyLinearVelocity.X > 0 and raiz.AssemblyLinearVelocity.X < 15,
            "Finalizador freia como dash lateral"
        )
        assert(
            raiz.AssemblyLinearVelocity.Y == -12 and membro.AssemblyLinearVelocity.Y == -7,
            "Preserva gravidade de cada membro"
        )
        avancar(0.35)
        assert(
            not passo
                and raiz.AssemblyLinearVelocity == Vector3.new(0, -12, 0)
                and membro.AssemblyLinearVelocity == Vector3.new(0, -7, 0)
        )
        ambiente.Tempo = 1
        servico.Aplicar(personagem, Vector3.new(55, 0, 0), "Normal")
        ambiente.Contato = { Normal = Vector3.xAxis }
        avancar(1.05)
        assert(
            not passo
                and raiz.AssemblyLinearVelocity.X == 0
                and membro.AssemblyLinearVelocity.X == 0,
            "Parede encerra lancamento"
        )
        ambiente.Contato = { Normal = Vector3.yAxis }
        ambiente.Tempo = 2
        servico.Aplicar(personagem, Vector3.new(55, 0, 0), "Normal")
        avancar(2.05)
        assert(
            passo and math.abs(raiz.AssemblyLinearVelocity.X - 55) < 0.001,
            "Piso nao interrompe lancamento horizontal"
        )
        servico.Cancelar(personagem)
        assert(not passo)
        ambiente.Contato = nil
        ambiente.Tempo = 3
        servico.Aplicar(personagem, Vector3.new(0, 68, 0), "Uppercut")
        avancar(3.05)
        assert(
            raiz.AssemblyLinearVelocity == Vector3.new(0, 68, 0),
            "Uppercut preserva perfil vertical"
        )
        avancar(3.11)
        assert(not passo)
        ambiente.Tempo = 4
        servico.Aplicar(personagem, Vector3.new(55, 0, 0), "Normal")
        servico.Aplicar(personagem, Vector3.new(0, -110, 0))
        assert(passo)
        assert(
            raiz.AssemblyLinearVelocity == Vector3.new(0, -110, 0),
            "Novo impulso substitui lancamento anterior"
        )
    end)
    if servico then
        servico.Cancelar(personagem)
    end
    temporario:Destroy()
    assert(sucesso, erro)
end

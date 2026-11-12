--!strict

return function()
    local temporario = Instance.new("Folder")
    temporario.Name = "TesteVisualizadorAcertos"
    temporario.Parent = game.ServerStorage
    local sucesso, erro = pcall(function()
        local fonte = game.ServerScriptService.Services.VisualizadorAcertos.Source
        fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
        fonte = fonte:gsub("local Mundo = [^\n]+", "local Mundo = ambiente.Mundo")
        local modulo = Instance.new("ModuleScript")
        modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
        modulo.Parent = temporario
        local fabricar = require(modulo)
        local cenario = Instance.new("WorldModel")
        cenario.Parent = temporario
        local emStudio = false
        local visualizador = fabricar({
            Mundo = cenario,
            Ciclo = {
                IsStudio = function()
                    return emStudio
                end,
            },
        })
        local jogador: any = { Parent = game:GetService("Players") }
        visualizador.ExibirCone(jogador, Vector3.zero, Vector3.zAxis, 6, -0.05, "Sem alvo")
        assert(#cenario:GetChildren() == 0, "Diagnostico deve permanecer desligado fora do Studio")
        emStudio = true
        visualizador.ExibirCone(jogador, Vector3.zero, -Vector3.yAxis, 6, -0.1, "Downslam sem alvo")
        assert(#cenario:GetChildren() == 1, "Ataque sem alvo deve mostrar a consulta")
        visualizador.ExibirContato(
            jogador,
            Vector3.zero,
            Vector3.zero,
            Vector3.zAxis * 3,
            Vector3.zAxis
        )
        assert(#cenario:GetChildren() == 3, "Contato deve mostrar candidatos e capsula")
        visualizador.ExibirContato(
            jogador,
            Vector3.zero,
            Vector3.zero,
            Vector3.zAxis * 3,
            Vector3.zAxis
        )
        assert(
            #cenario:GetChildren() == 3,
            "Consultas consecutivas devem respeitar o intervalo de diagnostico"
        )
        local partes, legendas = 0, 0
        for _, objeto in cenario:GetDescendants() do
            if objeto:IsA("BasePart") then
                partes += 1
                assert(
                    objeto.Anchored
                        and not objeto.CanCollide
                        and not objeto.CanTouch
                        and not objeto.CanQuery
                )
            elseif objeto:IsA("TextLabel") then
                legendas += 1
            end
        end
        assert(partes > 10 and legendas == 3)
    end)
    temporario:Destroy()
    assert(sucesso, erro)
end

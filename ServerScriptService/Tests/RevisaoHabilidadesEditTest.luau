--!strict

return function(dependencias: any?)
    -- Teste exclusivo de Edit: em Play retorna sem executar (mesmo padrao de BonecoTreinoEditTest).
    if game:GetService("RunService"):IsRunning() then
        return
    end
    local armazenamento = game.ReplicatedStorage
    local Regras = if dependencias
        then dependencias.Regras
        else require(armazenamento.Shared.Combat.RegrasHabilidadesEspadas)
    local Impulso = require(armazenamento.Shared.Utils.ImpulsoHorizontal)
    local Originais = require(armazenamento.Client.Controllers.EfeitosOriginaisEspada)
    local Indicadores = if dependencias
        then dependencias.Indicadores
        else require(armazenamento.Client.UI.IndicadoresHabilidadesEspadas)
    local Hitboxes = require(script.Parent.Parent.Services.ServicoHitboxes)
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteRevisaoHabilidadesTemporario"
    pasta.Parent = workspace
    local tela = Instance.new("ScreenGui")
    tela.Parent = game.StarterGui

    local function criarAlvo(nome: string, posicao: Vector3): Model
        local modelo = Instance.new("Model")
        modelo.Name = nome
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Size = Vector3.new(2, 2, 1)
        raiz.Anchored = true
        raiz.CanCollide = false
        raiz.Position = posicao
        raiz.Parent = modelo
        Instance.new("Humanoid").Parent = modelo
        modelo.Parent = pasta
        return modelo
    end

    local sucesso, erro = pcall(function()
        local origem = Vector3.new(30000, 500, 30000)
        local frente = Vector3.new(0, 0, -1)
        local atacante = criarAlvo("Atacante", origem)
        local raiz = atacante.HumanoidRootPart :: BasePart
        local impulso, apoio = Impulso.Criar(raiz, frente * 102.75, "Teste", 80000)
        assert(impulso.VelocityConstraintMode == Enum.VelocityConstraintMode.Plane)
        assert(impulso.PlaneVelocity == Vector2.new(0, -102.75))
        impulso:Destroy()
        apoio:Destroy()

        local primeiro = criarAlvo("Primeiro", origem + frente * 9)
        local ultimo = criarAlvo("Ultimo", origem + frente * 20.55)
        local atingidos: { [Model]: number } = {}
        local anterior = origem
        local consulta = Hitboxes.Iniciar(atacante, {
            Tamanho = Vector3.new(4.96, 5.5, 3.67),
            Deslocamento = CFrame.new(0, 0, -2),
            Duracao = 1,
            ObterQuadros = function()
                local quadros = Regras.QuadrosAvanco(anterior, raiz.Position, frente)
                anterior = raiz.Position
                return quadros
            end,
        }, function()
            return true
        end, function(alvo)
            atingidos[alvo] = (atingidos[alvo] or 0) + 1
            return true
        end)
        assert(consulta and consulta.Consultar)
        raiz.Position = origem + frente * 20.55
        consulta.Consultar()
        consulta.Consultar()
        consulta.Encerrar()
        assert(
            atingidos[primeiro] == 1 and atingidos[ultimo] == 1,
            "A varredura deve atingir o meio e o ultimo trecho uma unica vez"
        )

        local ferramenta = Instance.new("Tool")
        ferramenta.Parent = pasta
        local visual = game.ServerStorage.Content.Props.Equipment.StarterSword:Clone()
        visual.Parent = ferramenta
        local estados = Originais.Guardar(ferramenta)
        assert(#estados == 5, "Quatro emissores e um beam originais")
        Originais.Intensificar(estados, 0)
        Originais.Intensificar(estados, 0.5)
        Originais.Intensificar(estados, 1)
        Originais.Restaurar(estados)
        for _, estado in estados do
            assert(estado.Objeto.Enabled == estado.Ativado)
            assert(estado.Objeto.LightEmission == estado.Emissao)
            if estado.Objeto:IsA("ParticleEmitter") then
                assert(estado.Objeto.Rate == estado.Taxa)
            else
                assert(estado.Objeto.Attachment0:IsDescendantOf(visual))
                assert(estado.Objeto.Attachment1:IsDescendantOf(visual))
            end
        end

        local visao = Indicadores.Criar(tela)
        assert(visao.Faixa.Size == UDim2.fromOffset(176, 124))
        for _, indicador in visao.Indicadores do
            assert(indicador.Botao.Size.Y.Offset >= 44)
            assert(indicador.Painel.Size == UDim2.fromOffset(176, 36))
            for _, progresso in { 0, 0.25, 0.5, 1 } do
                Indicadores.Atualizar(indicador, progresso)
                assert(indicador.Mascara.Position.X.Scale == progresso)
                assert(indicador.Mascara.Size.X.Scale == 1 - progresso)
                assert(indicador.Sombra.Position.X.Offset == -176 * progresso)
                assert(indicador.Sombra.Image == indicador.Painel.Image)
            end
            Indicadores.Atualizar(indicador, 0.5, 0.5)
            assert(not indicador.Mascara.Visible)
            assert(indicador.Iluminacao.ImageTransparency < 1)
        end
    end)
    tela:Destroy()
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

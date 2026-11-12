--!strict

-- Prévia estática em Edit. Não inicia o jogo nem executa os serviços de inventário.
local Previa = {}
local estado: any

function Previa.Limpar()
    if not estado then
        return
    end
    estado.Apresentacao.Destruir()
    estado.Modulo:Destroy()
    estado.Tela:Destroy()
    estado.Camera.CFrame = estado.QuadroAnterior
    estado = nil
end

function Previa.Criar()
    Previa.Limpar()
    local personagem = workspace:FindFirstChild("PreviaTemporariaInventarioR6") :: Model
    assert(personagem, "Crie um manequim R6 temporário para a prévia")
    local camera = workspace.CurrentCamera :: Camera
    local quadroAnterior = camera.CFrame
    camera.CFrame = CFrame.lookAt(Vector3.new(0.85, 504.1, -5), Vector3.new(0.85, 502.7, 0))
    local tela = Instance.new("ScreenGui")
    tela.Name = "PreviaTemporariaCardsInventario"
    tela.DisplayOrder = 110
    tela.Parent = game.StarterGui
    local quadro = Instance.new("Frame")
    quadro.AnchorPoint = Vector2.new(0.5, 0.5)
    quadro.Parent = tela
    local modulo = game.ReplicatedStorage.Client.UI.ApresentacaoInventario:Clone()
    modulo.Name = "ApresentacaoInventarioPreviaTemporaria"
    modulo.Parent = game.ReplicatedStorage.Client.UI
    local apresentacao = require(modulo).Criar(
        tela,
        { Character = personagem } :: any,
        quadro,
        function() end,
        function() end
    )
    estado = {
        Apresentacao = apresentacao,
        Modulo = modulo,
        Tela = tela,
        Camera = camera,
        QuadroAnterior = quadroAnterior,
    }
    apresentacao.Ativo = true
    apresentacao.MostrarCards()
    return "Prévia estática criada"
end

return Previa

--!strict

local AparenciaPersonagem = require(script.Parent.Parent.Services.AparenciaPersonagem)

return function()
    local descricao = AparenciaPersonagem.CriarDescricaoPadrao()
    assert(
        descricao.HeadColor ~= Color3.new(0, 0, 0),
        "Descrição nova não pode produzir cabeça preta"
    )
    assert(
        descricao.TorsoColor ~= Color3.new(0, 0, 0),
        "Descrição nova não pode produzir torso preto"
    )
    descricao:Destroy()
    local modelo = Instance.new("Model")
    for _, nome in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
        local parte = Instance.new("Part")
        parte.Name = nome
        parte.Color = Color3.new(0, 0, 0)
        parte.Parent = modelo
    end
    assert(AparenciaPersonagem.CorrigirCoresBase(modelo), "Rig vazio precisa receber cores de base")
    local cabeca = modelo:FindFirstChild("Head") :: BasePart
    assert(cabeca.Color ~= Color3.new(0, 0, 0))
    local personalizada = Color3.fromRGB(120, 80, 50)
    cabeca.Color = personalizada
    assert(
        not AparenciaPersonagem.CorrigirCoresBase(modelo),
        "Não sobrescrever cores já personalizadas"
    )
    assert(cabeca.Color == personalizada)
    modelo:Destroy()
end

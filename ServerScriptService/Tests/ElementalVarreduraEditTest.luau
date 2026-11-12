--!strict

return function()
    local hitboxes = require(script.Parent.Parent.Services.ServicoHitboxes)
    local pasta = Instance.new("Folder")
    pasta.Name = "TesteAmostrasElemental"
    pasta.Parent = workspace
    local sucesso, erro = xpcall(function()
        local origem = Vector3.new(60000, 100, 60000)
        local atacante = Instance.new("Model")
        atacante.Parent = pasta
        local raiz = Instance.new("Part")
        raiz.Name = "HumanoidRootPart"
        raiz.Anchored = true
        raiz.Position = origem
        raiz.Parent = atacante
        local alvo = Instance.new("Model")
        alvo.Parent = pasta
        Instance.new("Humanoid").Parent = alvo
        local corpo = Instance.new("Part")
        corpo.Name = "HumanoidRootPart"
        corpo.Anchored = true
        corpo.Position = origem - Vector3.zAxis * 5
        corpo.Parent = alvo
        local liberar = false
        local contatos = 0
        local registro = hitboxes.Iniciar(atacante, {
            Tamanho = Vector3.one,
            Deslocamento = CFrame.identity,
            Duracao = 0.01,
            ObterQuadros = function()
                if not liberar then
                    return {}
                end
                return {
                    CFrame.new(origem - Vector3.zAxis),
                    CFrame.new(origem - Vector3.zAxis * 5),
                    CFrame.new(origem - Vector3.zAxis * 9),
                    CFrame.new(origem - Vector3.zAxis * 5),
                }
            end,
        }, function()
            return true
        end, function(vitima)
            if vitima == alvo then
                contatos += 1
            end
            return false -- Bloqueio/parry também registra contato único.
        end)
        assert(registro and contatos == 0)
        liberar = true
        task.wait(0.04)
        assert(
            contatos == 1,
            "Amostras pendentes devem ser consultadas mesmo no encerramento da janela"
        )
        registro.Encerrar()
        if registro.Consultar then
            registro.Consultar()
        end
        assert(contatos == 1, "Não pode repetir contato nem atingir após cancelamento")
    end, debug.traceback)
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

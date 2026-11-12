--!strict

local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)

return function()
    local mundo = Instance.new("WorldModel")
    mundo.Name = "CenarioIsoladoDash"
    mundo.Parent = game:GetService("ServerStorage")
    local sucesso, erro = pcall(function()
        local quadro, volume = Regras.ObterVolumeColisao(CFrame.new(0, 2, 0))
        local direcao = Vector3.xAxis * Regras.ObterDistancia("Direita")
        assert(mundo:Blockcast(quadro, volume, direcao) == nil)
        local parede = Instance.new("Part")
        parede.Anchored = true
        parede.Size = Vector3.new(1, 8, 8)
        parede.CFrame = CFrame.new(4, 2, 0)
        parede.Parent = mundo
        local contato = mundo:Blockcast(quadro, volume, direcao)
        assert(
            contato and contato.Instance == parede,
            "Dash deve detectar parede antes de completar 30 studs"
        )
        assert(Regras.ContatoBloqueiaDash(contato.Normal, 45))
        local distanciaSegura = math.max(0, contato.Distance - Configuracao.MargemColisao)
        assert(
            distanciaSegura < Regras.ObterDistancia("Direita")
                and distanciaSegura + volume.X / 2 < 3.5
        )
    end)
    mundo:Destroy()
    assert(sucesso, erro)
end

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")

local Regras = require(Armazenamento.Shared.Combat.RegrasElemental)
local Parry = require(script.Parent.Parent.Services.Criaturas.ServicoParry)
local Comportamento = require(script.Parent.Parent.Services.Criaturas.ComportamentoElemental)

return function()
    assert(Regras.ParryValido(10, 10, true, true))
    assert(Regras.ParryValido(10, 10.199, true, true))
    assert(not Regras.ParryValido(10, 10.201, true, true))
    assert(not Regras.ParryValido(10, 9.99, true, true))
    assert(not Regras.ParryValido(10, 10.1, false, true))
    assert(not Regras.ParryValido(10, 10.1, true, false))
    assert(not Regras.ParryValido(nil, 10, true, true))
    for quantidade = 1, 4 do
        assert(math.abs(Regras.ObterBonus(quantidade) - quantidade * 0.1) < 0.00001)
    end
    assert(Regras.ObterBonus(10) == 0.4)
    assert(Regras.AtualizarAgressividade(0, 100, 1) == 0.25)
    assert(Regras.AtualizarAgressividade(0, -100, 1) == -0.25)
    assert(Regras.AtualizarAgressividade(1, 100, 1) == 1)
    assert(Regras.AtualizarAgressividade(0.5, 0, 1) < 0.5)
    assert(Regras.ObterPerfil(0.26) == "Agressiva" and Regras.ObterPerfil(-0.26) == "Defensiva")
    assert(Comportamento.Decidir(0, 30, true, true, 0.5) == "Aproximar")
    assert(
        Regras.EscolherAcao({ Combo = 100, Dash = 1 }, { Combo = false, Dash = true }, 0.5)
            == "Dash"
    )
    local jogador = Instance.new("Folder") :: any -- Substituto de atributos; não cria jogador em Edit.
    local primeira = Instance.new("Model")
    primeira:SetAttribute("EncounterId", "Primeiro")
    local segunda = Instance.new("Model")
    segunda:SetAttribute("EncounterId", "Segundo")
    local agora = os.clock()
    for quantidade = 1, 4 do
        Parry.Registrar(jogador, primeira, 1, agora)
        assert(math.abs(Parry.Obter(jogador, primeira, agora) - quantidade * 0.1) < 0.00001)
    end
    assert(Parry.Obter(jogador, segunda, agora) == 0)
    Parry.EncerrarCombo(primeira, 1, agora)
    assert(Parry.Obter(jogador, primeira, agora + 2.999) == 0.4)
    assert(Parry.Obter(jogador, primeira, agora + 3.001) == 0)
    Parry.Registrar(jogador, primeira, 2, agora)
    Parry.Registrar(jogador, primeira, 3, agora)
    assert(Parry.Obter(jogador, primeira, agora) == 0.1)
    Parry.Consumir(jogador, primeira)
    assert(Parry.Obter(jogador, primeira, agora) == 0)
    Parry.Registrar(jogador, primeira, 4, agora)
    Parry.LiberarCriatura(primeira)
    assert(Parry.Obter(jogador, primeira, agora) == 0)
    Parry.LiberarJogador(jogador)
    primeira:Destroy()
    segunda:Destroy()
    jogador:Destroy()
end

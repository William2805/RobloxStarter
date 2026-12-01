--!strict

-- Validação com um Player real (só faz sentido em Play, com personagem carregado): o ragdoll de
-- jogador dura DuracaoRagdollJogador (2,5 s) e, ao voltar do ragdoll, abre a janela de imunidade
-- a M1 comum (ImunidadeStunBasico, 0,5 s). Sair de stun normal (Atordoar) não abre janela.
-- Tabelas falsas em EstadosCombateEditTest não passam por typeof(jogador) == "Instance",
-- por isso este teste usa o jogador de verdade.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfiguracaoImpactos = require(ReplicatedStorage.Shared.Config.ConfiguracaoImpactos)

return function()
    local combate = require(script.Parent.Parent.Services.CombatService)

    local limite = os.clock() + 20
    local jogador: any = Players:GetPlayers()[1]
    while
        (not jogador or not jogador.Character or not jogador.Character:FindFirstChildOfClass("Humanoid"))
        and os.clock() < limite
    do
        task.wait(0.2)
        jogador = Players:GetPlayers()[1]
    end
    assert(
        jogador and jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid"),
        "Rode em Play com um personagem carregado para validar o ragdoll de jogador"
    )
    local personagem: Model = jogador.Character
    local humanoide = personagem:FindFirstChildOfClass("Humanoid") :: Humanoid

    -- Estado limpo antes da medição.
    local espera = os.clock() + 5
    while
        (personagem:GetAttribute("Ragdoll") == true or personagem:GetAttribute("Atordoado") == true)
        and os.clock() < espera
    do
        task.wait(0.1)
    end
    assert(humanoide.Health > 0, "Personagem de teste precisa estar vivo")

    -- Ragdoll de jogador: duração entre as transições do atributo (sinal, sem polling).
    local marcaLigou: number? = nil
    local marcaDesligou: number? = nil
    local conexao = personagem:GetAttributeChangedSignal("Ragdoll"):Connect(function()
        local valor = personagem:GetAttribute("Ragdoll") == true
        if valor and not marcaLigou then
            marcaLigou = os.clock()
        elseif not valor and marcaLigou and not marcaDesligou then
            marcaDesligou = os.clock()
        end
    end)
    combate:AplicarRagdoll(jogador, Vector3.zero)
    assert(personagem:GetAttribute("Ragdoll") == true, "Ragdoll não iniciou no jogador")
    local limiteMedicao = os.clock() + 6
    while not marcaDesligou and os.clock() < limiteMedicao do
        task.wait(0.05)
    end
    conexao:Disconnect()
    assert(marcaLigou and marcaDesligou, "Ragdoll do jogador não terminou no prazo")
    local duracao = marcaDesligou - marcaLigou
    local esperado = ConfiguracaoImpactos.DuracaoRagdollJogador
    assert(
        math.abs(duracao - esperado) < 0.2,
        string.format(
            "Ragdoll de jogador durou %.2f s; esperado %.2f s. CombatService:AplicarRagdoll deve usar DuracaoRagdollJogador para Player (só Model usa DuracaoRagdoll).",
            duracao,
            esperado
        )
    )

    -- Janela de imunidade após o ragdoll: ~0,5 s restantes logo após o fim.
    local restanteRagdoll = (tonumber(jogador:GetAttribute("ImuneStunBasicoAte")) or 0) - os.clock()
    assert(
        restanteRagdoll > 0.3 and restanteRagdoll <= ConfiguracaoImpactos.ImunidadeStunBasico + 0.05,
        string.format("Janela após ragdoll deveria ter ~0,5 s e tem %.2f s", restanteRagdoll)
    )

    -- Stun normal (Atordoar) NÃO abre janela: espera a janela do ragdoll expirar e confere que o
    -- atributo não muda quando o stun termina (combos de M1 seguem atordoando em sequência).
    local esperaJanela = os.clock() + 2
    while
        (tonumber(jogador:GetAttribute("ImuneStunBasicoAte")) or 0) > os.clock()
        and os.clock() < esperaJanela
    do
        task.wait(0.05)
    end
    local ateAntesStun = tonumber(jogador:GetAttribute("ImuneStunBasicoAte")) or 0
    combate:Atordoar(jogador, 0.1)
    task.wait(0.3)
    assert(personagem:GetAttribute("Atordoado") ~= true, "Stun deveria ter terminado")
    local ateDepoisStun = tonumber(jogador:GetAttribute("ImuneStunBasicoAte")) or 0
    assert(
        ateDepoisStun == ateAntesStun,
        string.format(
            "Sair de stun normal não abre janela de imunidade (antes %.3f, depois %.3f)",
            ateAntesStun,
            ateDepoisStun
        )
    )
    assert(ateDepoisStun <= os.clock(), "Sem janela ativa após o stun normal")
end

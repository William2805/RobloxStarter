--!strict

return function()
    local Regras = require(game.ReplicatedStorage.Shared.Combat.RegrasInventario)
    local estado: { [string]: any } = {
        Vivo = true,
        NoChao = true,
        Acao = "Idle",
        Impedido = false,
        Carregando = false,
        Agora = 100,
        DisponivelEm = 130,
    }

    assert(not Regras.PodeAbrir(estado), "Inventário deve respeitar os 30 segundos")
    assert(Regras.TempoRestante(129.1, 130) == 1, "Contagem deve arredondar para cima")
    estado.Agora = 130
    assert(Regras.PodeAbrir(estado), "Deve liberar exatamente no fim do prazo")
    estado.DisponivelEm = 0
    assert(Regras.PodeAbrir(estado), "Jogador sem combate prévio pode abrir")

    for _, acao in { "Attacking", "Dodging", "Bloqueando", "Ragdoll", "Atordoado" } do
        estado.Acao = acao
        assert(not Regras.PodeAbrir(estado), "Ação impeditiva: " .. acao)
    end
    estado.Acao = "Idle"
    for _, atributo in { "Vivo", "NoChao" } do
        estado[atributo] = false
        assert(not Regras.PodeAbrir(estado), "Pré-condição necessária: " .. atributo)
        estado[atributo] = true
    end
    for _, atributo in { "Impedido", "Carregando" } do
        estado[atributo] = true
        assert(not Regras.PodeAbrir(estado), "Condição deve impedir abertura: " .. atributo)
        estado[atributo] = false
    end
end

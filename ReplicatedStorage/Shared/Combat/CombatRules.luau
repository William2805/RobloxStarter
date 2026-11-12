--!strict

local CombatRules = {}

-- Aceita somente Vector3 com magnitude útil e componentes finitos, protegendo cálculos autoritativos contra entradas inválidas.
function CombatRules.direcaoEhFinita(value: any): boolean
    if typeof(value) ~= "Vector3" or value.Magnitude < 0.1 or value.Magnitude >= 100000 then
        return false
    end
    return value.X == value.X and value.Y == value.Y and value.Z == value.Z
end

-- Avança circularmente o combo dentro da janela ativa ou reinicia no primeiro golpe quando a janela expirou.
function CombatRules.obterProximaEtapaCombo(
    previousStage: number,
    expiresAt: number,
    now: number,
    hitCount: number
): number
    if hitCount <= 0 or now > expiresAt then
        return 1
    end
    return math.clamp(math.floor(previousStage), 0, hitCount) % hitCount + 1
end

-- Informa se o instante atual já alcançou o término da ação que bloqueia novos comandos.
function CombatRules.acaoDisponivel(actionEndsAt: number, now: number): boolean
    return now >= actionEndsAt
end

-- Testa se o instante atual pertence ao intervalo semiaberto de invulnerabilidade definido pelo servidor.
function CombatRules.estaInvulneravel(now: number, startsAt: number, endsAt: number): boolean
    return now >= startsAt and now < endsAt
end

-- Autoriza a esquiva somente para um jogador vivo, em pé, sem carga vulnerável, livre de outra ação e fora do cooldown.
function CombatRules.podeEsquivar(
    alive: boolean,
    downed: boolean,
    carryingVulnerableCargo: boolean,
    actionEndsAt: number,
    cooldownEndsAt: number,
    now: number
): boolean
    return alive
        and not downed
        and not carryingVulnerableCargo
        and CombatRules.acaoDisponivel(actionEndsAt, now)
        and now >= cooldownEndsAt
end

return table.freeze(CombatRules)

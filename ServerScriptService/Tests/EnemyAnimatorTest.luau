--!strict

local EnemyDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.EnemyDefinitions)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local EnemyAnimator = require(script.Parent.Parent.Services.EnemyAnimator)

-- Valida o contrato público e os estados produzidos pelo controlador de animações de inimigos.

return function()
    for _, definition in EnemyDefinitions.ObterTodos() do
        local enemyId = definition.Id
        local animations = definition.Animations
        assert(animations.FolderName == enemyId, `{enemyId}: pasta de animação divergente`)
        assert(
            animations.Idle == "Idle" and animations.Walk == "Walk",
            `{enemyId}: locomoção incompleta`
        )
        assert(
            animations.Attack == "Attack" and animations.Death == "Death",
            `{enemyId}: combate incompleto`
        )
        assert(animations.AttackHitTime >= 0, `{enemyId}: impacto inválido`)
        assert(animations.DeathDuration > 0, `{enemyId}: duração de morte inválida`)
    end

    local model = Instance.new("Model")
    local humanoid = Instance.new("Humanoid")
    humanoid.Parent = model
    local controller = EnemyAnimator.novo(
        model,
        humanoid,
        assert(EnemyDefinitions.ObterPorId("CaveCrawler")).Animations
    )
    controller:ReproduzirParado()
    controller:ReproduzirCaminhada()
    local geracao = controller.AttackGeneration
    local prazo = controller.AttackLockedUntil
    controller:ReagirImpacto(false)
    controller:ReagirImpacto(true)
    assert(controller.AttackLockedUntil == prazo, "Reacao nao imobiliza o monstro")
    assert(controller.AttackGeneration == geracao, "Reacao nao cancela o golpe valido")
    controller:ReproduzirMorte()
    controller:Destruir()
    controller:Destruir()
    assert(controller.Destroyed == true, "Destroy deve ser idempotente")
    assert(next(controller.Tracks) == nil, "Destroy deve limpar tracks")
    model:Destroy()
end

--!strict

local Ajuste = {}

function Ajuste.Aplicar(arenaInformada: any?, exteriorInformado: any?): number
    assert(not game:GetService("RunService"):IsRunning(), "Ajuste apenas em edicao")
    local ambiente = game.ReplicatedStorage.Shared.Ambiente
    local arena = arenaInformada or require(ambiente.IluminacaoElemental)
    local exterior = exteriorInformado or require(ambiente.IluminacaoExterior)
    exterior.AplicarHora(game:GetService("Lighting").ClockTime)
    local salas = { game.ServerStorage.Content.Props.Cave.EncounterRooms.ArenaGuardiao }
    local previa = workspace:FindFirstChild("PreviaArenaGuardiao")
    if previa and previa:IsA("Model") then
        table.insert(salas, previa)
    end
    local masmorra = workspace:FindFirstChild("RUM_RuntimeDungeon")
    if masmorra then
        for _, sala in masmorra:GetChildren() do
            if sala:IsA("Model") and sala:GetAttribute("RoomTemplateId") == "ArenaGuardiao" then
                table.insert(salas, sala)
            end
        end
    end
    for _, sala in salas do
        arena.AplicarSala(sala)
    end
    arena.AplicarModelo(game.ServerStorage.Content.Props.Creatures.CaveGuardian)
    for _, objeto in workspace:GetDescendants() do
        if objeto:IsA("Model") and objeto:GetAttribute("IAElemental") == true then
            arena.AplicarModelo(objeto)
        end
    end
    return #salas
end

return Ajuste

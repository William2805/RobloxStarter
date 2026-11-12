--!strict

local Configuracao = require(game.ReplicatedStorage.Shared.Config.ConfiguracaoInventario)
local Jogadores = game:GetService("Players")
local Registro = {}

function Registro.RegistrarConfronto(atacante: Model, alvo: Model, dano: number)
    local autor = Jogadores:GetPlayerFromCharacter(atacante)
    local vitima = Jogadores:GetPlayerFromCharacter(alvo)
    if not autor or not vitima or autor == vitima or not (dano > 0) then
        return
    end

    local disponivelEm = workspace:GetServerTimeNow() + Configuracao.TempoSemCombate
    for _, jogador in { autor, vitima } do
        jogador:SetAttribute("InventarioDisponivelEm", disponivelEm)
    end
end

return Registro

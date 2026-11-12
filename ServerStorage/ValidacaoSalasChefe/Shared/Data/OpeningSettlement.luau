local exigirOriginal = require
local function exigirModulo(modulo)
 local recipiente = game.ServerStorage:FindFirstChild("ValidacaoSalasChefe")
 if recipiente and typeof(modulo) == "Instance" then
  for _, par in {
   {game.ReplicatedStorage.Shared, recipiente.Shared},
   {game.ReplicatedStorage.Client, recipiente.Client},
   {game.ServerScriptService.Services, recipiente.Services},
  } do
   if modulo:IsDescendantOf(par[1]) then
    local nomes = {}
    local atual = modulo
    while atual ~= par[1] do table.insert(nomes,1,atual.Name); atual=atual.Parent end
    modulo=par[2]
    for _, nome in nomes do modulo=modulo[nome] end
    break
   end
  end
 end
 return exigirOriginal(modulo)
end
local require = exigirModulo
--!strict

local DataConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DataConfig)

local OfflineIncome = require(script.Parent.OfflineIncome)
local OpeningSettlement = {}

-- Converte em exibidos os baús cuja abertura terminou enquanto o jogador estava ausente.
-- Retorna apenas a renda acumulada após cada conclusão, evitando remunerar o período em que o baú ainda estava fechado.
function OpeningSettlement.concluirAberturasExpiradas(profile: any, now: number): number
	local earnedAfterOpening = 0
	for _, record in profile.Pedestals do
		if
			record.State == "Opening"
			and record.OpenCompleteAt > 0
			and record.OpenCompleteAt <= now
		then
			local earningStart = math.max(profile.LastAccruedAt, record.OpenCompleteAt)
			earnedAfterOpening += OfflineIncome.calcular(
				now - earningStart,
				record.IncomePerSecond,
				DataConfig.MaxOfflineSeconds
			)
			record.State = "Displayed"
			record.OpenCompleteAt = 0
		end
	end
	return earnedAfterOpening
end

return table.freeze(OpeningSettlement)

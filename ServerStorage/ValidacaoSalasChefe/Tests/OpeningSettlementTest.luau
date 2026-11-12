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

local OpeningSettlement = require(game:GetService("ReplicatedStorage").Shared.Data.OpeningSettlement)

-- Valida a conclusão de baús expirados e a renda atribuída somente ao período posterior à abertura.
return function()
	local profile = {
		LastAccruedAt = 100,
		Pedestals = {
			["1"] = { State = "Opening", OpenCompleteAt = 130, IncomePerSecond = 50 },
			["2"] = { State = "Opening", OpenCompleteAt = 220, IncomePerSecond = 80 },
			["3"] = { State = "Displayed", OpenCompleteAt = 0, IncomePerSecond = 100 },
		},
	}
	local earned = OpeningSettlement.concluirAberturasExpiradas(profile, 200)
	assert(earned == 3500, "renda offline deve começar somente após a abertura real")
	assert(
		profile.Pedestals["1"].State == "Displayed" and profile.Pedestals["1"].OpenCompleteAt == 0,
		"timer vencido deve concluir"
	)
	assert(profile.Pedestals["2"].State == "Opening", "timer futuro deve permanecer bloqueado")
	assert(profile.Pedestals["3"].State == "Displayed", "pedestal exposto não deve ser alterado")
end

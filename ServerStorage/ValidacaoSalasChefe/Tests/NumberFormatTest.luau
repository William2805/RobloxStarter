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

local NumberFormat = require(game:GetService("ReplicatedStorage").Shared.Utils.NumberFormat)

-- Verifica separadores de milhares, abreviações, arredondamento e tratamento de valores extremos exibidos no HUD.
return function()
	local cases = {
		{ Value = -100, Expected = "0" },
		{ Value = 0, Expected = "0" },
		{ Value = 999, Expected = "999" },
		{ Value = 1000, Expected = "1K" },
		{ Value = 1500, Expected = "1.5K" },
		{ Value = 100000, Expected = "100K" },
		{ Value = 999950, Expected = "1MI" },
		{ Value = 1e6, Expected = "1MI" },
		{ Value = 100e6, Expected = "100MI" },
		{ Value = 1e9, Expected = "1BI" },
		{ Value = 25.8e12, Expected = "25.8T" },
		{ Value = 1e15, Expected = "1QD" },
		{ Value = 1e18, Expected = "1QN" },
		{ Value = 1e21, Expected = "1SX" },
		{ Value = 1e24, Expected = "1SP" },
		{ Value = 1e27, Expected = "1OC" },
		{ Value = 1e30, Expected = "1NO" },
		{ Value = 1e33, Expected = "1DC" },
	}
	for _, case in cases do
		assert(
			NumberFormat.compactar(case.Value) == case.Expected,
			`{case.Value}: esperado {case.Expected}, recebido {NumberFormat.compactar(case.Value)}`
		)
	end
end

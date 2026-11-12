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


local IncomeService = {}

local DataService: any = nil
local running = false

-- Inicia o crédito periódico de renda para todos os jogadores com perfil carregado, usando as taxas calculadas pelo DataService.
function IncomeService:Inicializar(dataService: any)
	DataService = dataService
	running = true
	task.spawn(function()
		while running do
			task.wait(1)
			for _, player in DataService:ObterJogadoresComPerfis() do
				local rate = DataService:ObterTaxaRenda(player)
				if rate > 0 then
					DataService:AdicionarDinheiro(player, rate)
				end
			end
		end
	end)
end

-- Encerra o laço periódico de renda para impedir créditos após a desativação do serviço.
function IncomeService:Parar()
	running = false
end

return IncomeService

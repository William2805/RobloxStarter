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

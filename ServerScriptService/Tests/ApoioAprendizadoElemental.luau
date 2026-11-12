--!strict

local Apoio = {}

function Apoio.Executar(casos: { [string]: () -> () }): any
    local nomes = {}
    for nome in casos do
        table.insert(nomes, nome)
    end
    table.sort(nomes)
    for _, nome in nomes do
        local sucesso, erro = pcall(casos[nome])
        assert(sucesso, nome .. ": " .. tostring(erro))
    end
    return { Total = #nomes, Casos = nomes }
end

function Apoio.Proximo(atual: number, esperado: number)
    assert(
        math.abs(atual - esperado) < 0.000001,
        string.format("Esperado %.9f; recebido %.9f", esperado, atual)
    )
end

function Apoio.CriarSorteio(valores: { number }): any
    local indice = 0
    return {
        NextNumber = function()
            indice += 1
            return valores[(indice - 1) % #valores + 1]
        end,
    }
end

return Apoio

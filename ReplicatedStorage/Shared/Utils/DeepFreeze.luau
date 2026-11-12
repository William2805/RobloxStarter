--!strict

-- Congela tabelas aninhadas sem modificar instâncias, preservando referências e ciclos.
local function congelarProfundamente<T>(valor: T): T
    local visitadas: { [any]: boolean } = {}

    local function visitar(atual: any)
        if type(atual) ~= "table" or visitadas[atual] then
            return
        end
        visitadas[atual] = true
        for chave, filho in atual do
            visitar(chave)
            visitar(filho)
        end
        if not table.isfrozen(atual) then
            table.freeze(atual)
        end
    end
    visitar(valor)
    return valor
end

return congelarProfundamente

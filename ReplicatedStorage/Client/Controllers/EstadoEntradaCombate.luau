--!strict

local EstadoEntradaCombate = {}
local ataqueMantido = false

function EstadoEntradaCombate.DefinirAtaqueMantido(mantido: boolean)
    ataqueMantido = mantido
end

function EstadoEntradaCombate.AtaqueEstaMantido(): boolean
    return ataqueMantido
end

return EstadoEntradaCombate

--!strict

local Efeitos = {}

function Efeitos.Guardar(ferramenta: Tool): { any }
    local estados = {}
    for _, objeto in ferramenta:GetDescendants() do
        if objeto:IsA("ParticleEmitter") then
            table.insert(estados, {
                Objeto = objeto,
                Ativado = objeto.Enabled,
                Taxa = objeto.Rate,
                Emissao = objeto.LightEmission,
            })
        elseif objeto:IsA("Beam") or objeto:IsA("Trail") then
            table.insert(estados, {
                Objeto = objeto,
                Ativado = objeto.Enabled,
                Emissao = objeto.LightEmission,
            })
        end
    end
    return estados
end

function Efeitos.Intensificar(estados: { any }, intensidade: number)
    for _, estado in estados do
        local objeto = estado.Objeto
        if objeto.Parent then
            objeto.Enabled = true
            objeto.LightEmission = math.clamp(estado.Emissao + intensidade * 0.6, 0, 1)
            if objeto:IsA("ParticleEmitter") then
                objeto.Rate = math.max(estado.Taxa, 4) * (0.4 + intensidade * 1.6)
            end
        end
    end
end

function Efeitos.Restaurar(estados: { any })
    for _, estado in estados do
        local objeto = estado.Objeto
        if objeto.Parent then
            objeto.Enabled = estado.Ativado
            objeto.LightEmission = estado.Emissao
            if objeto:IsA("ParticleEmitter") then
                objeto.Rate = estado.Taxa
            end
        end
    end
end

return Efeitos

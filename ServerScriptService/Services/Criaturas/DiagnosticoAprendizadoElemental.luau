--!strict

local Diagnostico = {}
Diagnostico.__index = Diagnostico

function Diagnostico.Novo(
    habilitado: boolean,
    relogio: () -> number,
    agendar: (number, () -> ()) -> (),
    intervalo: number
): any
    return setmetatable({
        Habilitado = habilitado,
        Relogio = relogio,
        Agendar = agendar,
        Intervalo = intervalo,
        ProximoEnvio = 0,
    }, Diagnostico)
end

function Diagnostico.Enviar(self: any, jogador: any, remoto: any, resumo: any): boolean
    if not self.Habilitado or not jogador or not jogador.Parent then
        return false
    end
    local agora = self.Relogio()
    if not resumo.Encerrado and agora < self.ProximoEnvio then
        return false
    end
    local atraso = math.max(0, self.ProximoEnvio - agora)
    self.ProximoEnvio = math.max(agora, self.ProximoEnvio) + self.Intervalo
    local function enviar()
        if jogador.Parent then
            remoto:FireClient(jogador, "DiagnosticoAprendizadoElemental", resumo)
        end
    end
    if atraso > 0 then
        self.Agendar(atraso, enviar)
    else
        enviar()
    end
    return true
end

return Diagnostico

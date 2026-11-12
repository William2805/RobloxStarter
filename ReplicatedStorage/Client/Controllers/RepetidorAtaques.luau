--!strict

-- O agendador injetável permite conferir soltura e cancelamento sem iniciar Play.
export type Dependencias = {
    EstaValido: (Tool) -> boolean,
    TentarGolpe: (Tool, boolean?) -> boolean,
    AoMudar: (boolean) -> (),
    Agendar: ((() -> ()) -> ())?,
    Aguardar: ((number) -> ())?,
}

local RepetidorAtaques = {}
RepetidorAtaques.__index = RepetidorAtaques

export type Repetidor = typeof(setmetatable({
    Ferramenta = nil :: Tool?,
    Geracao = 0,
    Dependencias = nil :: any,
}, RepetidorAtaques))

function RepetidorAtaques.novo(dependencias: Dependencias): Repetidor
    return setmetatable(
        { Ferramenta = nil, Geracao = 0, Dependencias = dependencias },
        RepetidorAtaques
    )
end

function RepetidorAtaques.ObterFerramenta(self: Repetidor): Tool?
    return self.Ferramenta
end

function RepetidorAtaques.Parar(self: Repetidor)
    self.Geracao += 1
    if not self.Ferramenta then
        return
    end
    self.Ferramenta = nil
    self.Dependencias.AoMudar(false)
end

function RepetidorAtaques.Iniciar(self: Repetidor, ferramenta: Tool)
    local dependencias = self.Dependencias
    if self.Ferramenta == ferramenta or not dependencias.EstaValido(ferramenta) then
        return
    end
    self:Parar()
    self.Ferramenta = ferramenta
    local geracao = self.Geracao
    dependencias.AoMudar(true)
    dependencias.TentarGolpe(ferramenta, true)

    local function repetir()
        while self.Geracao == geracao and self.Ferramenta == ferramenta do
            if dependencias.Aguardar then
                dependencias.Aguardar(0.03)
            else
                task.wait(0.03)
            end
            if self.Geracao ~= geracao then
                return
            end
            if not dependencias.EstaValido(ferramenta) then
                self:Parar()
                return
            end
            dependencias.TentarGolpe(ferramenta, false)
        end
    end
    if dependencias.Agendar then
        dependencias.Agendar(repetir)
    else
        task.spawn(repetir)
    end
end

return RepetidorAtaques

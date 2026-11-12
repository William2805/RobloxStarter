--!strict

local Estrategias = {}
Estrategias.__index = Estrategias

export type Contexto = {
    Estado: string,
    Acoes: { [string]: boolean },
}

function Estrategias.Novo(aprendiz: any, configuracao: any, relogio: () -> number): any
    return setmetatable({
        Aprendiz = aprendiz,
        Configuracao = configuracao,
        Relogio = relogio,
        ProximoIdentificador = 0,
        Ativa = nil :: any,
        UltimaAtualizacao = nil :: any,
    }, Estrategias)
end

function Estrategias.ObterDisponiveis(self: any, contexto: Contexto): { [string]: boolean }
    local disponiveis = {}
    for nome, passos in self.Configuracao.Estrategias do
        disponiveis[nome] = contexto.Acoes[passos[1]] == true
    end
    return disponiveis
end

function Estrategias.Recompensar(self: any, valor: number, identificador: number?): boolean
    local ativa = self.Ativa
    if not ativa or (identificador and identificador ~= ativa.Identificador) then
        return false
    end
    local decorrido = math.max(0, self.Relogio() - ativa.Inicio)
    ativa.Recompensa += valor * self.Configuracao.Desconto ^ (decorrido / self.Configuracao.IntervaloBase)
    return true
end

function Estrategias.Finalizar(
    self: any,
    contexto: Contexto,
    terminal: boolean,
    motivo: string
): any
    local ativa = self.Ativa
    if not ativa then
        return nil
    end
    self.Ativa = nil
    local duracao = math.max(0, self.Relogio() - ativa.Inicio)
    local configuracao = self.Configuracao
    local custoTempo = configuracao.Recompensas.Tempo * duracao
    if configuracao.Desconto ~= 1 then
        custoTempo = configuracao.Recompensas.Tempo
            * configuracao.IntervaloBase
            * (configuracao.Desconto ^ (duracao / configuracao.IntervaloBase) - 1)
            / math.log(configuracao.Desconto)
    end
    self.UltimaAtualizacao = self.Aprendiz:Atualizar({
        EstadoInicial = ativa.EstadoInicial,
        Estrategia = ativa.Decisao.Estrategia,
        Recompensa = ativa.Recompensa + custoTempo,
        Duracao = duracao,
        EstadoFinal = contexto.Estado,
        DisponiveisFinais = self:ObterDisponiveis(contexto),
        Terminal = terminal,
        Motivo = motivo,
    })
    return self.UltimaAtualizacao
end

function Estrategias.NotificarExecucao(self: any, identificador: number, motivo: string)
    local ativa = self.Ativa
    if ativa and ativa.Identificador == identificador and ativa.AguardandoExecutor then
        ativa.ResultadoExecutor = motivo
    end
end

function Estrategias.ObterPasso(self: any, contexto: Contexto): any
    local agora = self.Relogio()
    local ativa = self.Ativa
    if ativa then
        if agora - ativa.Inicio >= self.Configuracao.DuracaoMaxima then
            self:Finalizar(contexto, false, "LimiteTempo")
            return { Acao = "Cancelar" }
        end
        if ativa.AguardandoExecutor then
            if not ativa.ResultadoExecutor then
                return nil
            end
            if ativa.ResultadoExecutor ~= "Concluida" then
                self:Finalizar(contexto, false, ativa.ResultadoExecutor)
                return { Acao = "Cancelar" }
            end
            ativa.Etapa += 1
            ativa.Iniciada = false
            ativa.AguardandoExecutor = false
            ativa.ResultadoExecutor = nil
        elseif ativa.Iniciada and agora - ativa.InicioEtapa >= self.Configuracao.DuracaoEtapa then
            ativa.Etapa += 1
            ativa.Iniciada = false
        end
        if not self.Configuracao.Estrategias[ativa.Decisao.Estrategia][ativa.Etapa] then
            self:Finalizar(contexto, false, "Concluida")
            return { Acao = "Cancelar" }
        end
    else
        local decisao = self.Aprendiz:Escolher(contexto.Estado, self:ObterDisponiveis(contexto))
        if not decisao then
            return nil
        end
        self.ProximoIdentificador += 1
        ativa = {
            Identificador = self.ProximoIdentificador,
            EstadoInicial = contexto.Estado,
            Decisao = decisao,
            Inicio = agora,
            InicioEtapa = agora,
            Etapa = 1,
            Iniciada = false,
            AguardandoExecutor = false,
            Recompensa = 0,
        }
        self.Ativa = ativa
    end
    local acao = self.Configuracao.Estrategias[ativa.Decisao.Estrategia][ativa.Etapa]
    if not contexto.Acoes[acao] then
        self:Finalizar(contexto, false, "EtapaInviavel")
        return { Acao = "Cancelar" }
    end
    local iniciar = not ativa.Iniciada
    if iniciar then
        ativa.Iniciada = true
        ativa.InicioEtapa = agora
        ativa.AguardandoExecutor = acao == "Combo"
            or acao == "DashCombo"
            or acao == "PosImagens"
            or acao == "SaltoImpacto"
            or acao == "Agarrar"
    end
    return {
        Acao = acao,
        Iniciar = iniciar,
        Identificador = ativa.Identificador,
        Etapa = ativa.Etapa,
    }
end

function Estrategias.Limpar(self: any)
    self.Ativa = nil
    self.UltimaAtualizacao = nil
    self.Aprendiz:Limpar()
end

return Estrategias

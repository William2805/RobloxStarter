--!strict

export type Disponibilidade = { [string]: boolean }
export type Decisao = {
    Estrategia: string,
    Explorando: boolean,
    Valor: number,
}
export type Experiencia = {
    EstadoInicial: string,
    Estrategia: string,
    Recompensa: number,
    Duracao: number,
    EstadoFinal: string,
    DisponiveisFinais: Disponibilidade,
    Terminal: boolean,
    Motivo: string?,
}

local Aprendizado = {}
Aprendizado.__index = Aprendizado

function Aprendizado.Novo(configuracao: any, sorteio: any): any
    return setmetatable({
        Configuracao = configuracao,
        Sorteio = sorteio,
        Valores = {} :: { [string]: { [string]: number } },
        Atualizacoes = 0,
        Historico = {} :: { any },
    }, Aprendizado)
end

function Aprendizado.ObterExploracao(self: any): number
    local configuracao = self.Configuracao
    return math.max(
        configuracao.ExploracaoMinima,
        configuracao.ExploracaoInicial - self.Atualizacoes * configuracao.ReducaoExploracao
    )
end

function Aprendizado.ObterValor(self: any, estado: string, estrategia: string): number
    local valores = self.Valores[estado]
    return if valores then valores[estrategia] or 0 else 0
end

function Aprendizado.ObterPolitica(self: any, estado: string, disponiveis: Disponibilidade): { any }
    local nomes = {}
    local melhores = {}
    local maior = -math.huge
    for nome in self.Configuracao.Estrategias do
        table.insert(nomes, nome)
        if disponiveis[nome] then
            local valor = self:ObterValor(estado, nome)
            if valor > maior then
                maior = valor
                melhores = { nome }
            elseif valor == maior then
                table.insert(melhores, nome)
            end
        end
    end
    table.sort(nomes)
    local quantidade = 0
    for _, nome in nomes do
        if disponiveis[nome] then
            quantidade += 1
        end
    end
    local exploracao = self:ObterExploracao()
    local politica = {}
    for _, nome in nomes do
        local probabilidade = 0
        if disponiveis[nome] and quantidade > 0 then
            probabilidade = exploracao / quantidade
            if table.find(melhores, nome) then
                probabilidade += (1 - exploracao) / #melhores
            end
        end
        table.insert(politica, {
            Estrategia = nome,
            Valor = self:ObterValor(estado, nome),
            Disponivel = disponiveis[nome] == true,
            Probabilidade = probabilidade,
        })
    end
    return politica
end

function Aprendizado.Escolher(self: any, estado: string, disponiveis: Disponibilidade): Decisao?
    local candidatos = {}
    local melhores = {}
    local maior = -math.huge
    for _, opcao in self:ObterPolitica(estado, disponiveis) do
        if opcao.Disponivel then
            table.insert(candidatos, opcao.Estrategia)
            if opcao.Valor > maior then
                maior = opcao.Valor
                melhores = { opcao.Estrategia }
            elseif opcao.Valor == maior then
                table.insert(melhores, opcao.Estrategia)
            end
        end
    end
    if #candidatos == 0 then
        return nil
    end
    local explorando = self.Sorteio:NextNumber() < self:ObterExploracao()
    local opcoes = if explorando then candidatos else melhores
    local indice = math.min(#opcoes, math.floor(self.Sorteio:NextNumber() * #opcoes) + 1)
    local estrategia = opcoes[indice]
    return {
        Estrategia = estrategia,
        Explorando = explorando,
        Valor = self:ObterValor(estado, estrategia),
    }
end

function Aprendizado.Atualizar(self: any, experiencia: Experiencia): any
    assert(self.Configuracao.Estrategias[experiencia.Estrategia], "Estratégia desconhecida")
    assert(experiencia.Duracao >= 0, "Duração negativa")
    assert(
        experiencia.Recompensa == experiencia.Recompensa
            and math.abs(experiencia.Recompensa) < math.huge,
        "Recompensa inválida"
    )
    local futuro = 0
    if not experiencia.Terminal then
        local maior = -math.huge
        for nome, disponivel in experiencia.DisponiveisFinais do
            if disponivel and self.Configuracao.Estrategias[nome] then
                maior = math.max(maior, self:ObterValor(experiencia.EstadoFinal, nome))
            end
        end
        if maior > -math.huge then
            futuro = maior
        end
    end
    local anterior = self:ObterValor(experiencia.EstadoInicial, experiencia.Estrategia)
    local desconto = self.Configuracao.Desconto
        ^ (experiencia.Duracao / self.Configuracao.IntervaloBase)
    local novo = anterior
        + self.Configuracao.TaxaAprendizado
            * (experiencia.Recompensa + desconto * futuro - anterior)
    self.Valores[experiencia.EstadoInicial] = self.Valores[experiencia.EstadoInicial] or {}
    self.Valores[experiencia.EstadoInicial][experiencia.Estrategia] = novo
    self.Atualizacoes += 1
    local registro = {
        Numero = self.Atualizacoes,
        Estado = experiencia.EstadoInicial,
        Estrategia = experiencia.Estrategia,
        Recompensa = experiencia.Recompensa,
        Duracao = experiencia.Duracao,
        Anterior = anterior,
        Novo = novo,
        Terminal = experiencia.Terminal,
        Motivo = experiencia.Motivo,
    }
    table.insert(self.Historico, registro)
    if #self.Historico > self.Configuracao.LimiteHistorico then
        table.remove(self.Historico, 1)
    end
    return table.clone(registro)
end

function Aprendizado.ObterResumo(self: any, estado: string, disponiveis: Disponibilidade): any
    local historico = {}
    for _, registro in self.Historico do
        table.insert(historico, table.clone(registro))
    end
    return {
        Estado = estado,
        Exploracao = self:ObterExploracao(),
        Atualizacoes = self.Atualizacoes,
        Politica = self:ObterPolitica(estado, disponiveis),
        Historico = historico,
    }
end

function Aprendizado.Limpar(self: any)
    table.clear(self.Valores)
    table.clear(self.Historico)
    self.Atualizacoes = 0
end

return Aprendizado

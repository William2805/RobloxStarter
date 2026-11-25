--!strict

local RunService = game:GetService("RunService")

local DataConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DataConfig)
local DataService = require(script.Parent.Parent.Services.DataService)

-- Cobre a política de retry do Salvar: UpdateAsync falho N vezes, espera exponencial entre tentativas,
-- limite de SaveAttempts e perfil mantido em memória quando o Liberar falha.
-- O DataStore é um store falso injetado por Inicializar; nenhum DataStore real é tocado.

type StoreFalso = {
    dados: { [string]: any },
    chamadas: number,
    falhasRestantes: number,
    UpdateAsync: (self: StoreFalso, key: string, transform: (any) -> any?) -> any?,
}

type Cenario = {
    Sucesso: boolean,
    Esperas: { number },
    Chamadas: number,
    Jogador: any,
    Store: StoreFalso,
}

local function criarStore(): StoreFalso
    return {
        dados = {},
        chamadas = 0,
        falhasRestantes = 0,
        UpdateAsync = function(self: StoreFalso, key: string, transform: (any) -> any?): any?
            self.chamadas += 1
            if self.falhasRestantes > 0 then
                self.falhasRestantes -= 1
                error("falha simulada de UpdateAsync")
            end
            local novo = transform(self.dados[key])
            if novo ~= nil then
                self.dados[key] = novo
            end
            return novo
        end,
    }
end

-- Jogador mínimo: o DataService só usa UserId e SetAttribute/GetAttribute.
local function criarJogador(userId: number): any
    local atributos: { [string]: any } = {}
    return {
        UserId = userId,
        SetAttribute = function(_self: any, nome: string, valor: any)
            atributos[nome] = valor
        end,
        GetAttribute = function(_self: any, nome: string): any
            return atributos[nome]
        end,
    }
end

-- Esperas esperadas entre tentativas falhas: base * 2^(tentativa-1).
local function conferirEsperas(recebidas: { number }, quantidade: number)
    assert(#recebidas == quantidade, `esperas: esperado {quantidade}, recebido {#recebidas}`)
    for tentativa = 1, quantidade do
        local esperado = DataConfig.SaveRetryBaseSeconds * 2 ^ (tentativa - 1)
        assert(
            recebidas[tentativa] == esperado,
            `espera {tentativa}: esperado {esperado}, recebido {recebidas[tentativa]}`
        )
    end
end

-- Carregar usa o store sem falhas; as N falhas só começam depois, para atingir apenas o Salvar.
local function executarSalvar(userId: number, falhas: number): Cenario
    local store = criarStore()
    local esperas: { number } = {}
    DataService:Inicializar({
        Store = store,
        UsarDataStore = true,
        Esperar = function(segundos: number)
            table.insert(esperas, segundos)
        end,
    })
    local jogador = criarJogador(userId)
    local carregado, motivo = DataService:Carregar(jogador)
    assert(carregado, `Carregar deveria concluir sem falhas: {tostring(motivo)}`)
    store.falhasRestantes = falhas
    store.chamadas = 0
    local sucesso = DataService:Salvar(jogador)
    return {
        Sucesso = sucesso,
        Esperas = table.clone(esperas),
        Chamadas = store.chamadas,
        Jogador = jogador,
        Store = store,
    }
end

-- Confere que o último estado gravado foi liberado pela sessão (Liberar zera o lease).
local function conferirLiberado(store: StoreFalso, userId: number)
    local gravado = store.dados[`Player_{userId}`]
    assert(gravado ~= nil, "perfil ausente no store")
    assert(gravado.Session.JobId == "" and gravado.Session.LeaseUntil == 0, "sessão não liberada")
end

local function casoSemFalhas()
    local r = executarSalvar(9101, 0)
    assert(r.Sucesso, "save sem falhas deveria concluir")
    assert(r.Chamadas == 1, `save sem falhas: esperado 1 UpdateAsync, veio {r.Chamadas}`)
    assert(#r.Esperas == 0, "save sem falhas não deveria esperar")
    DataService:Liberar(r.Jogador)
    conferirLiberado(r.Store, 9101)
    assert(DataService:ObterPerfil(r.Jogador) == nil, "Liberar com sucesso deveria tirar o perfil da memória")
end

-- N = SaveAttempts - 1: o último retry ainda grava. Chamadas = min(N + 1, SaveAttempts).
local function casoUltimoRetryComSucesso()
    local falhas = DataConfig.SaveAttempts - 1
    assert(falhas >= 1, "SaveAttempts precisa permitir ao menos um retry")
    local r = executarSalvar(9102, falhas)
    assert(r.Sucesso, "último retry deveria concluir o save")
    assert(
        r.Chamadas == DataConfig.SaveAttempts,
        `último retry: esperado {DataConfig.SaveAttempts} UpdateAsync, veio {r.Chamadas}`
    )
    conferirEsperas(r.Esperas, falhas)
    r.Store.falhasRestantes = 0
    DataService:Liberar(r.Jogador)
    conferirLiberado(r.Store, 9102)
    assert(DataService:ObterPerfil(r.Jogador) == nil, "perfil deveria sair da memória após Liberar")
end

-- N = SaveAttempts: todas as tentativas falham. UpdateAsync nunca passa de SaveAttempts.
local function casoFalhaFinal()
    local r = executarSalvar(9103, DataConfig.SaveAttempts)
    assert(not r.Sucesso, "save deveria falhar quando N >= SaveAttempts")
    assert(
        r.Chamadas == DataConfig.SaveAttempts,
        `falha final: esperado {DataConfig.SaveAttempts} UpdateAsync, veio {r.Chamadas}`
    )
    conferirEsperas(r.Esperas, DataConfig.SaveAttempts - 1)
    assert(DataService:ObterPerfil(r.Jogador) ~= nil, "perfil deve continuar em memória após falha de save")

    -- Liberar com o store ainda falhando: o perfil não pode sair da memória.
    r.Store.falhasRestantes = DataConfig.SaveAttempts
    DataService:Liberar(r.Jogador)
    assert(DataService:ObterPerfil(r.Jogador) ~= nil, "Liberar com falha removeu o perfil da memória")

    -- Nova tentativa (como no BindToClose) com o store recuperado.
    r.Store.falhasRestantes = 0
    DataService:Liberar(r.Jogador)
    conferirLiberado(r.Store, 9103)
    assert(DataService:ObterPerfil(r.Jogador) == nil, "Liberar após recuperação deveria tirar o perfil")
end

return function()
    -- Estado do módulo é compartilhado: guarda o modo original para restaurar ao final.
    local atributoOriginal = game:GetAttribute("RUM_DataMode")
    local usavaDataStore = if atributoOriginal
        then atributoOriginal == "DataStore"
        else not RunService:IsStudio()

    local sucesso, erro = pcall(function()
        casoSemFalhas()
        casoUltimoRetryComSucesso()
        casoFalhaFinal()
    end)

    DataService:Inicializar({ UsarDataStore = usavaDataStore, Esperar = task.wait })
    game:SetAttribute("RUM_DataMode", atributoOriginal)
    assert(sucesso, tostring(erro))
end

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Jogadores = game:GetService("Players")

local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoElemental)
local Regras = require(Armazenamento.Shared.Combat.RegrasElemental)

local Servico = {}
local bonus: { [Player]: { [Model]: any } } = {}

local function atualizarIndicacao(jogador: Player)
    local valor = 0
    local identificador = nil
    for criatura, registro in bonus[jogador] or {} do
        if Regras.BonusVigente(os.clock(), registro.Expira) then
            local atual = Regras.ObterBonus(registro.Quantidade)
            if atual > valor then
                valor = atual
                identificador = criatura:GetAttribute("EncounterId")
            end
        end
    end
    jogador:SetAttribute("BonusParry", valor)
    jogador:SetAttribute("AlvoBonusParry", identificador)
end

function Servico.Registrar(jogador: Player, criatura: Model, combo: number, agora: number)
    local registros = bonus[jogador]
    if not registros then
        registros = {}
        bonus[jogador] = registros
    end
    local registro = registros[criatura]
    if
        not registro
        or registro.Combo ~= combo
        or not Regras.BonusVigente(agora, registro.Expira)
    then
        registro = { Combo = combo, Quantidade = 0, Expira = math.huge }
        registros[criatura] = registro
    end
    registro.Quantidade = math.min(4, registro.Quantidade + 1)
    jogador:SetAttribute("BonusParry", Regras.ObterBonus(registro.Quantidade))
    jogador:SetAttribute("AlvoBonusParry", criatura:GetAttribute("EncounterId"))
end

function Servico.Obter(jogador: Player, criatura: Model, agora: number): number
    local registro = bonus[jogador] and bonus[jogador][criatura]
    if not registro then
        return 0
    end
    if not Regras.BonusVigente(agora, registro.Expira) then
        Servico.Consumir(jogador, criatura)
        return 0
    end
    return Regras.ObterBonus(registro.Quantidade)
end

function Servico.Consumir(jogador: Player, criatura: Model)
    if bonus[jogador] then
        bonus[jogador][criatura] = nil
    end
    atualizarIndicacao(jogador)
end

function Servico.EncerrarCombo(criatura: Model, combo: number, agora: number)
    for jogador, registros in bonus do
        local registro = registros[criatura]
        if registro and registro.Combo == combo then
            registro.Expira = agora + Configuracao.PrazoBonus
            task.delay(Configuracao.PrazoBonus, function()
                if registros[criatura] == registro and os.clock() >= registro.Expira then
                    Servico.Consumir(jogador, criatura)
                end
            end)
        end
    end
end

function Servico.LiberarCriatura(criatura: Model)
    for jogador, registros in bonus do
        if registros[criatura] then
            Servico.Consumir(jogador, criatura)
        end
    end
end

function Servico.LiberarJogador(jogador: Player)
    bonus[jogador] = nil
    jogador:SetAttribute("BonusParry", 0)
    jogador:SetAttribute("AlvoBonusParry", nil)
end
Jogadores.PlayerRemoving:Connect(Servico.LiberarJogador)

return Servico

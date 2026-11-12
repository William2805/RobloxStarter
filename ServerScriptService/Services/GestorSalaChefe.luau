--!strict

local Configuracao =
    require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoSalasChefe)

local Gestor = {}
Gestor.__index = Gestor

-- Dependencias de mundo e relogio sao injetadas para testar sem iniciar Play.
function Gestor.novo(dependencias: any): any
    return setmetatable({
        Dependencias = dependencias,
        Fase = "Disponivel",
        Geracao = 0,
        Ocupante = nil,
        Personagem = nil,
        Arena = nil,
        Bau = nil,
        Recarga = 0,
        Prazo = 0,
        Interacoes = {},
        Processando = false,
        Encerrado = false,
    }, Gestor)
end

function Gestor:AtualizarEstado()
    self.Dependencias.AtualizarEstado(self.Fase, self.Ocupante, self.Prazo)
end

function Gestor:IniciarInteracao(jogador: any, saida: boolean): boolean
    if self.Encerrado or not self.Dependencias.ValidarInteracao(jogador, saida) then
        return false
    end
    if saida then
        if self.Ocupante ~= jogador or (self.Fase ~= "Combate" and self.Fase ~= "Recompensa") then
            return false
        end
    elseif self.Fase ~= "Disponivel" or not self.Dependencias.PodeEntrar(jogador) then
        return false
    end
    -- Repetir Begin nao antecipa nem renova uma interacao em andamento.
    if not self.Interacoes[jogador] then
        self.Interacoes[jogador] =
            { Inicio = self.Dependencias.Agora(), Saida = saida, Personagem = jogador.Character }
    end
    return true
end

function Gestor:CancelarInteracao(jogador: any)
    self.Interacoes[jogador] = nil
end

function Gestor:FinalizarInteracao(jogador: any)
    local interacao = self.Interacoes[jogador]
    if not interacao then
        return
    end
    local agora = self.Dependencias.Agora()
    if
        agora - interacao.Inicio
        < Configuracao.DuracaoInteracao - Configuracao.AntecipacaoConclusaoInteracao
    then
        self:CancelarInteracao(jogador)
    else
        interacao.Fim = agora
    end
end

function Gestor:ConcluirInteracao(jogador: any, saida: boolean): boolean
    local interacao = self.Interacoes[jogador]
    if
        not interacao
        or interacao.Saida ~= saida
        or interacao.Personagem ~= jogador.Character
        or (interacao.Fim and self.Dependencias.Agora() - interacao.Fim > Configuracao.JanelaConclusaoInteracao)
        or not self.Dependencias.ValidarInteracao(jogador, saida)
    then
        self.Interacoes[jogador] = nil
        return false
    end
    local decorrido = self.Dependencias.Agora() - interacao.Inicio
    if decorrido < Configuracao.DuracaoInteracao then
        if
            decorrido
            < Configuracao.DuracaoInteracao - Configuracao.AntecipacaoConclusaoInteracao
        then
            self.Interacoes[jogador] = nil
            return false
        end
        -- Triggered/End podem chegar antes dos 2 s observados pelo servidor.
        -- Atualizar completa o tempo restante sem confiar no relogio do cliente.
        interacao.ConclusaoPendente = true
        return true
    end
    self.Interacoes[jogador] = nil
    if saida then
        if self.Ocupante ~= jogador or (self.Fase ~= "Combate" and self.Fase ~= "Recompensa") then
            return false
        end
        self:Encerrar(
            if self.Fase == "Recompensa" and self.Dependencias.Agora() >= self.Prazo
                then "Prazo"
                else "Saida"
        )
        return true
    end
    return self:Entrar(jogador)
end

function Gestor:Entrar(jogador: any): boolean
    if self.Encerrado or self.Fase ~= "Disponivel" or not self.Dependencias.PodeEntrar(jogador) then
        return false
    end
    -- Reserva e vinculo acontecem antes de qualquer operacao que possa ceder execucao.
    self.Fase = "Preparando"
    self.Ocupante = jogador
    self.Personagem = jogador.Character
    self.Retornou = false
    self.Expulso = false
    self.SaqueTransferido = false
    self.Geracao += 1
    local geracao = self.Geracao
    self.Dependencias.Vincular(jogador, self)
    table.clear(self.Interacoes)
    self:AtualizarEstado()
    local sucesso, falha = pcall(function()
        self.Arena = self.Dependencias.Preparar(jogador, geracao)
        assert(self.Arena, "Arena nao preparada")
        assert(
            self.Dependencias.Transferir(jogador, self.Personagem, self.Arena),
            "Regiao da arena indisponivel"
        )
    end)
    if self.Geracao ~= geracao or self.Fase ~= "Preparando" then
        return false
    end
    if not sucesso then
        self.Dependencias.InformarFalha(tostring(falha))
        self:Encerrar("Falha")
        return false
    end
    self.Fase = "Combate"
    self:AtualizarEstado()
    return true
end

function Gestor:Vencer(geracao: number, recarga: number, identificadorBau: string?)
    if self.Geracao ~= geracao or self.Fase ~= "Combate" then
        return
    end
    self.Bau = identificadorBau
    self.Recarga = recarga
    self.Prazo = self.Dependencias.Agora() + Configuracao.PrazoRecompensa
    self.Fase = "Recompensa"
    self:AtualizarEstado()
end

function Gestor:Encerrar(motivo: string)
    if not self.Ocupante then
        return
    end
    if self.Fase ~= "Encerrando" then
        self.Vitoria = self.Fase == "Recompensa"
        self.Motivo = motivo
        self.Fase = "Encerrando"
        table.clear(self.Interacoes)
        self:AtualizarEstado()
    end
    self:ProcessarEncerramento()
end

function Gestor:ProcessarEncerramento()
    if self.Processando or self.Fase ~= "Encerrando" then
        return
    end
    self.Processando = true
    local sucesso, finalizado = pcall(function()
        local jogador = self.Ocupante
        local preservar = if self.Motivo == "Saida" then jogador else nil
        if self.Bau and not self.SaqueTransferido then
            local movido, carregado = self.Dependencias.MoverBau(self.Bau, preservar)
            if not movido then
                return false
            end
            self.SaqueTransferido = not carregado
        end
        if not self.Retornou then
            if not self.Dependencias.Retornar(jogador, self.Personagem, self.Motivo) then
                return false
            end
            self.Retornou = true
        end
        -- Morte/reset durante a transicao pode soltar o bau ainda dentro da arena.
        -- Revalidar somente o bau preservado no portador; um drop ja movido nao e retomado.
        if self.Bau and not self.SaqueTransferido then
            local movido, carregado = self.Dependencias.MoverBau(self.Bau, preservar)
            if not movido then
                return false
            end
            self.SaqueTransferido = not carregado
        end
        if self.Motivo == "Prazo" and not self.Expulso then
            self.Dependencias.Expulsar(jogador, self.Personagem)
            self.Expulso = true
        end
        self.Dependencias.Limpar(self.Arena)
        self.Arena = nil
        self.Dependencias.Desvincular(jogador, self)
        self.Ocupante = nil
        self.Personagem = nil
        self.Bau = nil
        self.Geracao += 1
        self.Prazo = if self.Vitoria then self.Dependencias.Agora() + self.Recarga else 0
        self.Fase = if self.Vitoria and self.Recarga > 0 then "Recarga" else "Disponivel"
        self:AtualizarEstado()
        return true
    end)
    self.Processando = false
    if not sucesso then
        self.Dependencias.InformarFalha(tostring(finalizado))
    end
    -- Se coleta/transferencia ainda estiver em andamento, Atualizar tenta novamente.
end

function Gestor:Atualizar()
    for jogador, interacao in self.Interacoes do
        if
            jogador.Character ~= interacao.Personagem
            or not self.Dependencias.ValidarInteracao(jogador, interacao.Saida)
            or (
                interacao.Fim
                and self.Dependencias.Agora() - interacao.Fim
                    > Configuracao.JanelaConclusaoInteracao
            )
        then
            self.Interacoes[jogador] = nil
        elseif
            interacao.ConclusaoPendente
            and self.Dependencias.Agora() - interacao.Inicio >= Configuracao.DuracaoInteracao
        then
            self:ConcluirInteracao(jogador, interacao.Saida)
        end
    end
    if self.Fase == "Recompensa" and self.Dependencias.Agora() >= self.Prazo then
        self:Encerrar("Prazo")
    elseif self.Fase == "Encerrando" then
        self:ProcessarEncerramento()
    elseif self.Fase == "Recarga" and self.Dependencias.Agora() >= self.Prazo then
        self.Fase = "Disponivel"
        self.Prazo = 0
        self:AtualizarEstado()
    end
end

function Gestor:Parar(): boolean
    self.Encerrado = true
    table.clear(self.Interacoes)
    self:Encerrar("Parada")
    return self.Ocupante == nil
end

return Gestor

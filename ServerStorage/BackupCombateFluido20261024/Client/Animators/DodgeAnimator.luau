--!strict

local Jogadores = game:GetService("Players")
local Mundo = game:GetService("Workspace")
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
local AnimadorEsquiva = {}
local ocupadosAte: { [Model]: number } = {}
local modalidades: { [Model]: string } = {}

-- A animacao e reproduzida pelo servidor em AnimadorDash e replicada pelo Animator.
-- Este adaptador preserva o bloqueio local de ataques durante o dash autorizado.
function AnimadorEsquiva.Registrar(personagem: Model?, modalidade: string, inicio: number)
	if not personagem then return end
	local duracao = if modalidade == "Frente"
		then Configuracao.DuracaoFrontal + Configuracao.DuracaoAtaque else Configuracao.DuracaoCurta
	local fim = inicio + duracao
	ocupadosAte[personagem] = fim
	modalidades[personagem] = modalidade
	task.delay(math.max(0, fim - Mundo:GetServerTimeNow()) + 0.1, function()
		if ocupadosAte[personagem] == fim then
			ocupadosAte[personagem] = nil
			modalidades[personagem] = nil
		end
	end)
end

function AnimadorEsquiva.Parar(personagem: Model?)
	local alvo = personagem or Jogadores.LocalPlayer.Character
	if alvo then
		ocupadosAte[alvo] = nil
		modalidades[alvo] = nil
	end
end

function AnimadorEsquiva.PararTodos()
	table.clear(ocupadosAte)
	table.clear(modalidades)
end

function AnimadorEsquiva.PermiteAtaque(): boolean
	local personagem = Jogadores.LocalPlayer.Character
	return personagem ~= nil and AnimadorEsquiva.EstaOcupado() and Regras.PermiteAtaque(modalidades[personagem])
end

function AnimadorEsquiva.EstaOcupado(): boolean
	local personagem = Jogadores.LocalPlayer.Character
	local fim = if personagem then ocupadosAte[personagem] else nil
	return fim ~= nil and Mundo:GetServerTimeNow() < fim
end

return AnimadorEsquiva

local exigirOriginal = require
local function exigirModulo(modulo)
 local recipiente = game.ServerStorage:FindFirstChild("ValidacaoSalasChefe")
 if recipiente and typeof(modulo) == "Instance" then
  for _, par in {
   {game.ReplicatedStorage.Shared, recipiente.Shared},
   {game.ReplicatedStorage.Client, recipiente.Client},
   {game.ServerScriptService.Services, recipiente.Services},
  } do
   if modulo:IsDescendantOf(par[1]) then
    local nomes = {}
    local atual = modulo
    while atual ~= par[1] do table.insert(nomes,1,atual.Name); atual=atual.Parent end
    modulo=par[2]
    for _, nome in nomes do modulo=modulo[nome] end
    break
   end
  end
 end
 return exigirOriginal(modulo)
end
local require = exigirModulo
--!strict

-- A animacao e iniciada pelo servidor e replicada pelo Animator, como no kit.
-- Este modulo preserva a interface de entrada e acompanha somente os prazos confirmados.
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Configuracao = require(Armazenamento.Shared.Config.AnimacoesJogador)
local Preparador = require(script.Parent.Parent.Controllers.PreparadorAnimacoes)
local MiraAtaque = require(Armazenamento.Client.Controllers.ControladorMiraAtaque)
local ConfiguracaoAtaques = require(Armazenamento.Shared.Config.ConfiguracaoAtaques)
local AnimadorAtaques = {}
AnimadorAtaques.AoAcertar = Instance.new("BindableEvent")
local ocupadoAte = -math.huge
local solicitacaoAtual: number? = nil
local personagemAtual: Model? = nil
local geracaoAtual = 0

function AnimadorAtaques.Parar()
 MiraAtaque.Parar()
 ocupadoAte = -math.huge
 solicitacaoAtual = nil
 personagemAtual = nil
end

function AnimadorAtaques.Reproduzir(personagem: Model?, _definicaoArma: any, solicitacao: number?): boolean
 if not personagem or not personagem.Parent or not Preparador.EstaPronto(personagem) or AnimadorAtaques.EstaOcupado() then return false end
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 if not humanoide or humanoide.Health <= 0 then return false end
 solicitacaoAtual = solicitacao
 personagemAtual = personagem
 ocupadoAte = os.clock() + 2
 MiraAtaque.Iniciar(personagem, nil, Mundo:GetServerTimeNow(), ConfiguracaoAtaques.TempoPreparacao + ConfiguracaoAtaques.JanelaAcerto)
 return true
end

function AnimadorAtaques.Confirmar(etapa: number, _variante: string, inicio: number, _direcao: Vector3?, solicitacao: number?, personagem: Model?, geracao: number?)
 if solicitacao and solicitacao ~= solicitacaoAtual then return end
 if personagem and personagem ~= personagemAtual then return end
 if geracao then geracaoAtual = geracao end
 local perfil = Configuracao.Ataques[etapa]
 if not perfil then return end
 if personagemAtual and geracao then
  MiraAtaque.Iniciar(personagemAtual, geracao, inicio, perfil.TempoAcerto + ConfiguracaoAtaques.JanelaAcerto)
 end
 ocupadoAte = os.clock() + math.max(0, perfil.Recuperacao - math.max(0, Mundo:GetServerTimeNow() - inicio))
end

function AnimadorAtaques.Recuperar(geracao: number, personagem: Model, prazo: number, solicitacao: number?)
 if personagem ~= personagemAtual or geracao ~= geracaoAtual or solicitacao ~= solicitacaoAtual then return end
 MiraAtaque.Parar()
 ocupadoAte = os.clock() + math.max(0, prazo - Mundo:GetServerTimeNow())
end

function AnimadorAtaques.Interromper(personagem: Model, geracao: number)
 if personagem ~= personagemAtual or geracao < geracaoAtual then return end
 geracaoAtual = geracao
 AnimadorAtaques.Parar()
end

function AnimadorAtaques.EstaOcupado(): boolean
 return os.clock() < ocupadoAte
end

function AnimadorAtaques.ObterTempoRestante(): number
 return math.max(0, ocupadoAte - os.clock())
end

function AnimadorAtaques.ReiniciarCombo()
 -- O combo e propriedade exclusiva do servidor.
end

function AnimadorAtaques.Rejeitar(solicitacao: number)
 if solicitacao == solicitacaoAtual then AnimadorAtaques.Parar() end
end

return AnimadorAtaques

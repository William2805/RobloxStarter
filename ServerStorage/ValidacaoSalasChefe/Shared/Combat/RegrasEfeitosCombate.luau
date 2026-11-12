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
local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoEfeitosCombate)
local Regras = {}

function Regras.EventoAtual(inicio: any, agora: number): boolean
 return typeof(inicio)=="number" and inicio==inicio and math.abs(agora-inicio)<=Configuracao.ValidadeEvento
end

function Regras.ObterSomAcerto(forte: boolean): string
 return if forte then Configuracao.Sons.AcertoForte else Configuracao.Sons.Acerto
end

function Regras.PodeEmitirCorrida(correndo: boolean, acao: any, noChao: boolean, velocidade: number, impedido: boolean): boolean
 return correndo and acao=="Idle" and noChao and velocidade>1 and not impedido
end

function Regras.ObterQuantidade(valor: any): number
 return if typeof(valor)=="number" and valor==valor then math.clamp(math.floor(valor),0,100) else 1
end

return Regras

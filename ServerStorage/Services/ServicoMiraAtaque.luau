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
local Armazenamento = game:GetService("ReplicatedStorage")
local Regras = require(Armazenamento.Shared.Combat.RegrasDash)
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Servico = {}
type Registro = {
 Geracao: number, Personagem: Model, Frente: Vector3, Desejada: Vector3,
 Prazo: number, AtualizadoEm: number, UltimoEnvio: number, EstaValido: () -> boolean,
}
local registros: {[Player]: Registro} = {}

local function atualizar(registro: Registro)
 local agora = math.min(os.clock(), registro.Prazo)
 registro.Frente = Regras.SuavizarDirecao(registro.Frente, registro.Desejada, math.max(0, agora - registro.AtualizadoEm))
 registro.AtualizadoEm = agora
end

function Servico.Parar(jogador: Player, geracao: number?)
 local registro = registros[jogador]
 if registro and (geracao == nil or registro.Geracao == geracao) then registros[jogador] = nil end
end

function Servico.PararTodos()
 table.clear(registros)
end

function Servico.Iniciar(jogador: Player, personagem: Model, geracao: number, direcao: Vector3, duracao: number, estaValido: () -> boolean): () -> Vector3
 local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
 local desejada = Regras.ObterFrenteCamera(direcao, raiz.CFrame.LookVector)
 local agora = os.clock()
 local registro: Registro = {
  Geracao=geracao, Personagem=personagem, Frente=Regras.ObterFrenteCamera(raiz.CFrame.LookVector, desejada),
  Desejada=desejada, Prazo=agora+duracao, AtualizadoEm=agora, UltimoEnvio=-math.huge, EstaValido=estaValido,
 }
 registros[jogador] = registro
 return function(): Vector3
  if registros[jogador] == registro and estaValido() then atualizar(registro) end
  return registro.Frente
 end
end

function Servico.AjustarDirecao(jogador: Player, valor: any, geracao: any)
 local registro = registros[jogador]
 local direcao = Regras.ObterDirecaoHorizontal(valor)
 if not registro or not direcao or not Regras.IdentificadorCorresponde(geracao, registro.Geracao) then return end
 local agora = os.clock()
 if jogador.Character ~= registro.Personagem or not registro.EstaValido() or agora >= registro.Prazo then
  Servico.Parar(jogador, registro.Geracao); return
 end
 if agora - registro.UltimoEnvio < Configuracao.IntervaloDirecao then return end
 atualizar(registro)
 registro.Desejada = direcao
 registro.UltimoEnvio = agora
end

return Servico

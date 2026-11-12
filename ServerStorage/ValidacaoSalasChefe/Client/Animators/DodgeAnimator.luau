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
local Jogadores = game:GetService("Players")
local Mundo = game:GetService("Workspace")
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)
local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
local Cache = require(game:GetService("ReplicatedStorage").Shared.Utils.CacheAnimacoes)
local Animador = {}
type Registro = {Fim: number, Modalidade: string, Inicio: number, Trilha: AnimationTrack?, Fase: string, Personagem: Model}
local registros: {[Model]: Registro} = {}

local function reproduzir(registro: Registro, identificador: string)
 local humanoide = registro.Personagem:FindFirstChildOfClass("Humanoid")
 local controlador = humanoide and humanoide:FindFirstChildOfClass("Animator")
 if not controlador then return end
 local sucesso, trilha = pcall(function() return Cache.Obter(controlador, identificador, "RUM_Dash") end)
 if not sucesso then warn("[Dash] Falha de animação: "..tostring(trilha)); return end
 if registro.Trilha then registro.Trilha:Stop(.035) end
 registro.Trilha = trilha
 trilha.Looped = false
 trilha.Priority = if registro.Modalidade == "Frente" then Enum.AnimationPriority.Action2 else Enum.AnimationPriority.Action
 trilha:Play(.035)
end

function Animador.Parar(personagem: Model?)
 local alvo = personagem or Jogadores.LocalPlayer.Character
 local registro = if alvo then registros[alvo] else nil
 if not alvo or not registro then return end
 registros[alvo] = nil
 if registro.Trilha then registro.Trilha:Stop(.05) end
 alvo:SetAttribute("DashLocal",false)
end

function Animador.Contato(personagem: Model, inicio: number)
 local registro = registros[personagem]
 if not registro or registro.Fase == "Golpe" then return end
 registro.Fase = "Golpe"
 registro.Fim = inicio + math.max(Configuracao.DuracaoAtaque, Configuracao.DuracaoAnimacaoGolpeFrontal)
 if registro.Trilha then registro.Trilha:Stop(Configuracao.MisturaGolpeFrontal) end
 -- O golpe e reproduzido pelo servidor; nao crie uma segunda trilha local.
end

function Animador.Recuperar(personagem: Model, fim: number)
 local registro = registros[personagem]
 if registro then registro.Fase="Recuperacao"; registro.Fim=fim end
end

function Animador.Registrar(personagem: Model?, modalidade: string, inicio: number)
 if not personagem then return end
 Animador.Parar(personagem)
 local registro: Registro = {Fim=inicio+Regras.ObterDuracaoTotal(modalidade), Modalidade=modalidade,
  Inicio=inicio, Trilha=nil, Fase="Avanco", Personagem=personagem}
 registros[personagem] = registro
 personagem:SetAttribute("DashLocal",true)
 reproduzir(registro,(Configuracao.Animacoes :: {[string]:string})[modalidade])
 if registro.Trilha then
  registro.Trilha:AdjustSpeed((if modalidade=="Frente" then Configuracao.DuracaoAnimacaoFrontal else Configuracao.DuracaoAnimacaoCurta) / (if modalidade=="Tras" then Configuracao.DuracaoCurta else Regras.ObterDuracao(modalidade)))
 end
 if modalidade ~= "Frente" then
  task.delay(math.max(0,registro.Fim-Mundo:GetServerTimeNow()),function()
   if registros[personagem] == registro then Animador.Parar(personagem) end
  end)
 end
end

function Animador.ReiniciarCombo()
 local personagem = Jogadores.LocalPlayer.Character
 local registro = if personagem then registros[personagem] else nil
 if registro and registro.Modalidade == "Frente" and registro.Fase == "Golpe" then Animador.Parar(personagem) end
end

function Animador.PararTodos()
 for personagem in registros do Animador.Parar(personagem) end
end
function Animador.EstaOcupado(): boolean
 local personagem = Jogadores.LocalPlayer.Character
 local registro = if personagem then registros[personagem] else nil
 return registro ~= nil and Mundo:GetServerTimeNow() < registro.Fim
end
function Animador.PermiteAtaque(): boolean
 local personagem = Jogadores.LocalPlayer.Character
 local registro = if personagem then registros[personagem] else nil
 return registro ~= nil and Regras.PermiteAtaque(registro.Modalidade)
end
function Animador.ObterTempoRestante(): number
 local personagem = Jogadores.LocalPlayer.Character
 local registro = if personagem then registros[personagem] else nil
 return if registro then math.max(0,registro.Fim-Mundo:GetServerTimeNow()) else 0
end
return Animador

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
local Configuracao = require(Armazenamento.Shared.Config.AnimacoesJogador)
local Cache = require(Armazenamento.Shared.Utils.CacheAnimacoes)
local Animador = {}
local geracoes: {[Model]: number} = setmetatable({}, {__mode = "k"}) :: any
local atuais: {[Model]: AnimationTrack} = setmetatable({}, {__mode = "k"}) :: any
local duracoes: {[Model]: number} = setmetatable({}, {__mode = "k"}) :: any

function Animador.Preparar(personagem: Model)
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	local controlador = humanoide and humanoide:FindFirstChildOfClass("Animator")
	if not controlador then return end
	for _, grupo in {Configuracao.Ataques, Configuracao.Finalizadores} do
		for nome, definicao in grupo do
			local sucesso, erro = pcall(function() Cache.Obter(controlador, definicao.Id, tostring(nome)) end)
			if not sucesso then warn("[RUM] Falha ao preparar ataque: " .. tostring(erro)) end
		end
	end
end

function Animador.Parar(personagem: Model)
 geracoes[personagem] = (geracoes[personagem] or 0) + 1
	local trilha = atuais[personagem]
	atuais[personagem] = nil
 duracoes[personagem] = nil
	if trilha then trilha:Stop(0.05) end
end

-- A penalidade de acao nao deve transformar o fim do clipe numa pose congelada.
function Animador.Recuperar(personagem: Model, duracao: number)
 local trilha = atuais[personagem]
 if not trilha then return end
 local geracao = geracoes[personagem]
 local comprimento = if trilha.Length > 0 then trilha.Length else duracoes[personagem] or 0
 local restante = comprimento - trilha.TimePosition
 if duracao <= 0 or restante <= 0 then Animador.Parar(personagem); return end
 trilha:AdjustSpeed(math.max(0.8, restante / duracao))
 task.delay(duracao, function()
  if atuais[personagem] == trilha and geracoes[personagem] == geracao then Animador.Parar(personagem) end
 end)
end

function Animador.Reproduzir(personagem: Model, etapa: number, variante: string): boolean
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	local controlador = humanoide and humanoide:FindFirstChildOfClass("Animator")
	local definicao = if variante ~= "Normal" then Configuracao.Finalizadores[variante] else Configuracao.Ataques[etapa]
	if not controlador or not definicao then return false end
	local sucesso, resultado = pcall(function()
		local trilha = Cache.Obter(controlador, definicao.Id, "Ataque_" .. tostring(etapa))
		Animador.Parar(personagem)
		atuais[personagem] = trilha
  duracoes[personagem] = definicao.Duracao
		trilha.Priority = Enum.AnimationPriority.Action2
		trilha.Looped = false
		trilha:Play(0.035, 1, 1)
	end)
	if not sucesso then warn("[RUM] Falha ao iniciar ataque: " .. tostring(resultado)) end
	return sucesso
end

return Animador

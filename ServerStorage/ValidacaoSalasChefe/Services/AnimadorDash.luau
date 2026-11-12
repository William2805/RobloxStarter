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

local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)
local Cache = require(game:GetService("ReplicatedStorage").Shared.Utils.CacheAnimacoes)
local AnimadorDash = {}

-- O servidor inicia uma unica trilha e o Animator a replica para todos os clientes.
-- Nao existe fallback procedural: as poses sao os clipes exportados do Blender.
function AnimadorDash.Iniciar(personagem: Model, modalidade: string): AnimationTrack?
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	local animador = if humanoide then humanoide:FindFirstChildOfClass("Animator") else nil
	if not humanoide or humanoide.RigType ~= Enum.HumanoidRigType.R6 or not animador then
		return nil
	end
	local identificador = (Configuracao.Animacoes :: { [string]: string })[modalidade]
	if not identificador then return nil end
	local animacao = Instance.new("Animation")
	animacao.Name = "Dash_" .. modalidade
	animacao.AnimationId = identificador
	local sucesso, resultado = pcall(function()
		return animador:LoadAnimation(animacao)
	end)
	animacao:Destroy()
	if not sucesso then
		warn("[Dash] Falha ao carregar animacao: " .. tostring(resultado))
		return nil
	end
	local trilha = resultado :: AnimationTrack
	trilha.Priority = if modalidade == "Frente" then Enum.AnimationPriority.Action4 else Enum.AnimationPriority.Action
	trilha.Looped = false
	local iniciou, erro = pcall(function()
		trilha:Play(0.03, 1, 1)
	end)
	if not iniciou then
		trilha:Destroy()
		warn("[Dash] Falha ao iniciar animacao: " .. tostring(erro))
		return nil
	end
	return trilha
end

function AnimadorDash.IniciarGolpe(personagem: Model): AnimationTrack?
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 local animador = humanoide and humanoide:FindFirstChildOfClass("Animator")
 if not animador then return nil end
 local sucesso, resultado = pcall(function()
  local trilha = Cache.Obter(animador, Configuracao.AnimacaoGolpeFrontal, "GolpeDash")
  trilha.Priority = Enum.AnimationPriority.Action3
  trilha.Looped = false
  trilha:Play(Configuracao.MisturaGolpeFrontal)
  return trilha
 end)
 if not sucesso then warn("[RUM] Golpe do dash nao carregado: " .. tostring(resultado)); return nil end
 return resultado
end

function AnimadorDash.Parar(trilha: AnimationTrack)
	trilha:Stop(0.06)

end

function AnimadorDash.Recuperar(trilha: AnimationTrack, duracao: number)
 local comprimento=if trilha.Length>0 then trilha.Length else Configuracao.DuracaoAnimacaoGolpeFrontal
 local restante=comprimento-trilha.TimePosition
 if duracao>0 and restante>0 then trilha:AdjustSpeed(math.max(0.8,restante/duracao)) end
end

return AnimadorDash

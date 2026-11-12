--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Configuracao = require(ReplicatedStorage.Shared.Config.AnimacoesJogador)
local RegrasCombate = require(ReplicatedStorage.Shared.Combat.CombatRules)

local OrientacaoGolpe=require(ReplicatedStorage.Shared.Combat.OrientacaoGolpe)
local AnimadorAtaques = {}
AnimadorAtaques.AoAcertar = Instance.new("BindableEvent")

local personagemAtual: Model? = nil
local trilhas: { AnimationTrack } = {}
local finalizadores: { [string]: AnimationTrack } = {}
local conexaoAcerto: RBXScriptConnection? = nil
local trilhaAtual: AnimationTrack? = nil
local ocupadoAte = -math.huge
local comboExpiraEm = -math.huge
local indiceCombo = 0
local geracao = 0

local function encerrarAcerto()
	if conexaoAcerto then
		conexaoAcerto:Disconnect()
		conexaoAcerto = nil
	end
end

function AnimadorAtaques.Parar()
 if personagemAtual then OrientacaoGolpe.Parar(personagemAtual) end
	geracao += 1
	encerrarAcerto()
	for _, trilha in trilhas do
		trilha:Stop(0.05)
		trilha:Destroy()
	end
	for _, trilha in finalizadores do trilha:Stop(0.05); trilha:Destroy() end
 table.clear(finalizadores)
 table.clear(trilhas)
	personagemAtual = nil
	trilhaAtual = nil
	indiceCombo = 0
	ocupadoAte = -math.huge
	comboExpiraEm = -math.huge
end

local function prepararPersonagem(personagem: Model, humanoide: Humanoid): boolean
	if personagemAtual == personagem and #trilhas == #Configuracao.Ataques then
		return true
	end
	AnimadorAtaques.Parar()
	local animador = humanoide:FindFirstChildOfClass("Animator")
	if not animador then
		return false
	end
	for _, definicao in Configuracao.Ataques do
		local animacao = Instance.new("Animation")
		animacao.Name = definicao.Nome
		animacao.AnimationId = definicao.Id
		local sucesso, trilha = pcall(function()
			return animador:LoadAnimation(animacao)
		end)
		animacao:Destroy()
		if not sucesso then
			warn("[RUM] Não foi possível carregar " .. definicao.Nome)
			AnimadorAtaques.Parar()
			return false
		end
		-- Sobrepoe tronco e bracos do dash curto; os quadris continuam no salto.
		trilha.Priority = Enum.AnimationPriority.Action2
		trilha.Looped = false
		table.insert(trilhas, trilha)
	end
	for nome, definicao in Configuracao.Finalizadores do
  local animacao = Instance.new("Animation")
  animacao.AnimationId = definicao.Id
  animacao.Name = nome
  local trilha = animador:LoadAnimation(animacao)
  animacao:Destroy()
  trilha.Priority = Enum.AnimationPriority.Action2
  trilha.Looped = false
  finalizadores[nome] = trilha
 end
 personagemAtual = personagem
 return true
end

-- As trilhas publicadas não têm poses de pernas. O Animator mistura por
-- articulação: o golpe substitui a parte superior e o walk segue nos quadris.
function AnimadorAtaques.Reproduzir(personagem: Model?, definicaoArma: any): boolean
	if not personagem or not personagem.Parent then
		return false
	end
	local humanoide = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoide or humanoide.Health <= 0 or humanoide.RigType ~= Configuracao.TipoRig then
		return false
	end
	if os.clock() < ocupadoAte or not prepararPersonagem(personagem, humanoide) then
		return false
	end
	local agora = os.clock()
	indiceCombo = RegrasCombate.obterProximaEtapaCombo(indiceCombo, comboExpiraEm, agora, #Configuracao.Ataques)
	local indice = indiceCombo
	local perfil = Configuracao.Ataques[indice]
	local combo = if definicaoArma then definicaoArma.Combo else nil
	local golpe = if combo then combo.Hits[indice] else nil
	local duracao = if golpe then golpe.Duration else perfil.Duracao
	local velocidade = perfil.Duracao / duracao
	ocupadoAte = agora + duracao
	comboExpiraEm = ocupadoAte + (if combo then combo.ResetSeconds else Configuracao.TempoReinicioCombo)
	geracao += 1
	local geracaoAtual = geracao
	encerrarAcerto()
	if trilhaAtual then
		trilhaAtual:Stop(0.035)
	end
	local trilha = trilhas[indice]
	trilhaAtual = trilha
	local acertou = false
	conexaoAcerto = trilha:GetMarkerReachedSignal(Configuracao.MarcadorAcerto):Connect(function(valor: string)
		if geracaoAtual ~= geracao or acertou or not personagem.Parent or humanoide.Health <= 0 then
			return
		end
		acertou = true
		-- Evento exclusivamente visual. Nenhum remoto de dano aceita este marcador.
		AnimadorAtaques.AoAcertar:Fire(personagem, indice, valor)
	end)
	-- A guarda compacta e compartilhada pelos clipes; a entrada curta suaviza
	-- a troca do torso durante o dash sem atrasar o marcador de acerto.
	trilha:Play(0.035, 1, velocidade)
	task.delay(duracao + 0.02, function()
		if geracaoAtual == geracao then
			encerrarAcerto()
			trilha:Stop(0.05)
			trilhaAtual = nil
		end
	end)
	return true
end

function AnimadorAtaques.EstaOcupado(): boolean
	return os.clock() < ocupadoAte
end

function AnimadorAtaques.Confirmar(etapa: number, variante: string, inicio: number, direcao: Vector3?)
 if typeof(etapa) ~= "number" or typeof(inicio) ~= "number" then return end
 local perfil = Configuracao.Ataques[etapa]
 if not perfil or not personagemAtual then return end
 indiceCombo = etapa
 local trilha = if etapa == 4 and variante ~= "Normal" then finalizadores[variante] else trilhas[etapa]
 if not trilha then return end
 geracao += 1
 local atual = geracao
 local tempo = math.clamp(workspace:GetServerTimeNow() - inicio, 0, perfil.Duracao)
 if variante=="Uppercut" and typeof(direcao)=="Vector3" then OrientacaoGolpe.Iniciar(personagemAtual,direcao,perfil.Duracao-tempo) end
 ocupadoAte = os.clock() + perfil.Duracao - tempo
 comboExpiraEm = ocupadoAte + Configuracao.TempoReinicioCombo
 encerrarAcerto()
 if trilhaAtual and trilhaAtual ~= trilha then trilhaAtual:Stop(0.04) end
 trilhaAtual = trilha
 if not trilha.IsPlaying then trilha:Play(0.04) end
 if math.abs(trilha.TimePosition-tempo)>.08 then trilha.TimePosition = tempo end
 local acertou = false
 conexaoAcerto = trilha:GetMarkerReachedSignal(Configuracao.MarcadorAcerto):Connect(function(valor)
  if geracao ~= atual or acertou then return end
  acertou = true
  AnimadorAtaques.AoAcertar:Fire(personagemAtual, etapa, valor)
 end)
 task.delay(math.max(0, perfil.Duracao - tempo), function()
  if geracao == atual then encerrarAcerto(); trilha:Stop(0.05); trilhaAtual = nil end
 end)
end

return AnimadorAtaques

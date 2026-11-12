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
local Fontes = game:GetService("ServerStorage"):WaitForChild("AnimacoesFonte")

local function obterQuadros(nome: string): { Keyframe }
	local sequencia = Fontes.CombateR6:FindFirstChild(nome)
	assert(sequencia and sequencia:IsA("KeyframeSequence"), "Fonte ausente: " .. nome)
	local quadros = sequencia:GetKeyframes()
	table.sort(quadros, function(anterior: Keyframe, proximo: Keyframe): boolean
		return anterior.Time < proximo.Time
	end)
	return quadros
end

local function obterPose(quadro: Keyframe, nome: string): Pose
	local pose = quadro:FindFirstChild(nome, true)
	assert(pose and pose:IsA("Pose"), "Canal ausente: " .. nome)
	return pose
end

local function conferirGuarda(pose: Pose, guarda: CFrame)
	local diferenca = guarda:ToObjectSpace(pose.CFrame)
	local _, angulo = diferenca:ToAxisAngle()
	assert(diferenca.Position.Magnitude < 0.00001 and math.abs(angulo) < 0.0001,
		"Inicio e fim devem usar a mesma guarda compacta")
end

return function()
	local catalogo = Armazenamento.Shared.Animations.Player.CombateR6
	assert(catalogo.idle_espada.AnimationId == Configuracao.Movimento.idle_espada.Id)
	assert(catalogo.guarda_espada.AnimationId == Configuracao.Movimento.guarda_espada.Id)
	local repouso = obterQuadros("idle_espada")
	local guarda = obterPose(repouso[1], "Right Arm").CFrame
	conferirGuarda(obterPose(repouso[#repouso], "Right Arm"), guarda)
	local caminhada = obterQuadros("guarda_espada")
	assert(obterPose(caminhada[1], "Torso").Weight == 0, "Guarda da caminhada deve controlar apenas o braco direito")
	conferirGuarda(obterPose(caminhada[1], "Right Arm"), guarda)
	for _, ataque in Configuracao.Ataques do
		assert(catalogo[ataque.Nome].AnimationId == ataque.Id)
		local quadros = obterQuadros(ataque.Nome)
		assert(math.abs(quadros[#quadros].Time - ataque.Duracao) < 0.00001)
		-- Os cortes do R6 possuem antecipação própria; a continuação precede o retorno visual.
		assert(ataque.TempoContinuacaoAnimacao < ataque.Duracao and ataque.Recuperacao > ataque.TempoAcerto)
  conferirGuarda(obterPose(quadros[#quadros],"Right Arm"),guarda)
  for indice=2,#quadros do
   if quadros[indice-1].Time>=.30 then
    local anterior=obterPose(quadros[indice-1],"Right Arm")
    local atual=obterPose(quadros[indice],"Right Arm")
    local _,angulo=anterior.CFrame:ToObjectSpace(atual.CFrame):ToAxisAngle()
    assert(math.abs(angulo)<math.rad(12),"Retorno do braco nao pode ter flick entre quadros")
   end
  end
		local acertos = 0
  local continuacoes = 0
		for _, quadro in quadros do
			assert(not quadro:FindFirstChild("Left Leg", true) and not quadro:FindFirstChild("Right Leg", true),
				"Ataques devem preservar as pernas da caminhada e do dash")
			for _, marcador in quadro:GetMarkers() do
    if marcador.Name == "continuar" then
     continuacoes += 1
     assert(math.abs(quadro.Time-ataque.TempoContinuacaoAnimacao)<.00001)
    end
				if marcador.Name == "hit" then
					acertos += 1
					assert(math.abs(quadro.Time - ataque.TempoMarcador) < 0.00001)
				end
			end
		end
		assert(acertos == 1, "Cada golpe precisa de um unico marcador de acerto")
  assert(continuacoes == 1,"Cada corte precisa de uma janela de continuacao")
	end
end

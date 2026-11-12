--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Configuracao = require(Armazenamento.Shared.Config.AnimacoesJogador)

return function()
	local personagem = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
	assert(personagem and personagem:IsA("Model"))
	local torso = personagem:FindFirstChild("Torso")
	assert(torso)
	local catalogo = Armazenamento.Shared.Animations.Player.CorridaR6
	local fontes = game:GetService("ServerStorage").AnimacoesFonte.CorridaR6
	for nome, publicado in { Corrida_Livre = "corrida_livre", Corrida_Espada = "corrida_espada", Corrida_Bau = "corrida_bau" } do
		local definicao = Configuracao.Movimento[publicado]
		assert(definicao and definicao.Duracao == 0.75)
		assert(catalogo[publicado].AnimationId == definicao.Id)
		local sequencia = fontes[nome]
		local prioridade = if nome == "Corrida_Bau" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
		assert(sequencia.Loop and sequencia.Priority == prioridade)
		local quadros = sequencia:GetKeyframes()
		table.sort(quadros, function(a,b) return a.Time < b.Time end)
		assert(#quadros == 19 and math.abs(quadros[19].Time - 0.75) < 0.00001)
		local referencias: { [string]: CFrame } = {}
		for indice, quadro in quadros do
			local raiz = quadro:FindFirstChild("HumanoidRootPart")
			assert(raiz and raiz:IsA("Pose") and raiz.Weight == 0)
			assert(not quadro:FindFirstChild("Handle", true), "Corrida não deve animar a ferramenta")
			local tronco = quadro:FindFirstChild("Torso", true) :: Pose
			assert(tronco.Weight == 1, "O corpo inteiro deve reagir à corrida")
			for _, lado in { "Left", "Right" } do
				local perna = quadro:FindFirstChild(lado .. " Leg", true) :: Pose
				assert(perna and perna.Weight == 1)
				local braco = quadro:FindFirstChild(lado .. " Arm", true) :: Pose?
				assert(braco and braco.Weight == 1)
				if nome == "Corrida_Bau" then
					assert(braco and braco.Weight == 1)
					local junta = torso:FindFirstChild(lado .. " Shoulder") :: Motor6D
					local relativa = junta.C0 * braco.CFrame * junta.C1:Inverse()
					local mao = relativa * Vector3.new(0,-1,0)
					assert(mao.Z < -1.4 and math.abs(math.abs(mao.X) - 1.3) < 0.06)
					if indice == 1 then referencias[lado] = relativa end
					assert((relativa.Position - referencias[lado].Position).Magnitude < 0.00001)
					assert((mao - referencias[lado] * Vector3.new(0,-1,0)).Magnitude < 0.00001)
				end
			end
		end
		for _, inicial in quadros[1]:GetDescendants() do
			if inicial:IsA("Pose") then
				local final = quadros[19]:FindFirstChild(inicial.Name, true) :: Pose
				for indice, valor in { inicial.CFrame:GetComponents() } do
					assert(math.abs(valor - ({ final.CFrame:GetComponents() })[indice]) < 0.00001)
				end
			end
		end
		local inicioPerna = quadros[1]:FindFirstChild("Right Leg", true) :: Pose
		local opostoPerna = quadros[10]:FindFirstChild("Right Leg", true) :: Pose
		local _, amplitudePerna = inicioPerna.CFrame:ToObjectSpace(opostoPerna.CFrame):ToAxisAngle()
		assert(math.abs(amplitudePerna) > math.rad(95), "Corrida precisa de passada ampla")
		local maiorElevacao, menorAltura, maiorAltura = 0, math.huge, -math.huge
		local raizPersonagem = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
		local juntaRaiz = raizPersonagem:FindFirstChild("RootJoint") :: Motor6D
		for _, quadro in quadros do
			local perna = quadro:FindFirstChild("Right Leg", true) :: Pose
			maiorElevacao = math.max(maiorElevacao, perna.CFrame.Position.Magnitude)
			local poseTorso = quadro:FindFirstChild("Torso", true) :: Pose
			local altura = (juntaRaiz.C0 * poseTorso.CFrame * juntaRaiz.C1:Inverse()).Y
			menorAltura = math.min(menorAltura, altura)
			maiorAltura = math.max(maiorAltura, altura)
		end
		assert(maiorElevacao > 0.25, "A perna deve subir durante a recuperação da passada")
		assert(maiorAltura - menorAltura > (if nome == "Corrida_Bau" then 0.15 else 0.22))
		if nome ~= "Corrida_Bau" then
			local inicioBraco = quadros[1]:FindFirstChild("Left Arm", true) :: Pose
			local opostoBraco = quadros[10]:FindFirstChild("Left Arm", true) :: Pose
			local _, amplitudeBraco = inicioBraco.CFrame:ToObjectSpace(opostoBraco.CFrame):ToAxisAngle()
			assert(math.abs(amplitudeBraco) > math.rad(95), "O braço livre deve balançar com energia")
		end
	end
end
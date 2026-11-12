--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoDash)

return function()
	local catalogo = Armazenamento.Shared.Animations.Player:FindFirstChild("DashesR6")
	local fontes = game:GetService("ServerStorage"):FindFirstChild("AnimacoesFonte")
	local sequencias = if fontes then fontes:FindFirstChild("DashesR6") else nil
	assert(catalogo and sequencias, "Catalogo e fontes do Blender devem estar importados")
	for modalidade, identificador in Configuracao.Animacoes do
		local nome = "Dash_" .. modalidade
		local animacao = catalogo:FindFirstChild(nome)
		local sequencia = sequencias:FindFirstChild(nome)
		assert(animacao and animacao:IsA("Animation") and animacao.AnimationId == identificador,
			"ID publicado diverge da configuracao: " .. nome)
		assert(sequencia and sequencia:IsA("KeyframeSequence"), "Sequencia ausente: " .. nome)
		local prioridade = if modalidade == "Frente" then Enum.AnimationPriority.Action4 else Enum.AnimationPriority.Action
		assert(not sequencia.Loop and sequencia.Priority == prioridade,
			"Dash curto deve permitir sobreposicao do ataque; frontal permanece exclusivo")
		local fim = 0
		local acerto: number? = nil
		local inicioAtaque: number? = nil
		for _, quadro in sequencia:GetKeyframes() do
			fim = math.max(fim, quadro.Time)
			local raiz = quadro:FindFirstChild("HumanoidRootPart")
			assert(raiz and raiz:IsA("Pose") and raiz.Weight == 0,
				"Deslocamento do personagem pertence ao servidor")
			for _, marcador in quadro:GetMarkers() do
				if marcador.Name == "hit" then acerto = quadro.Time end
				if marcador.Name == "Inicio_Ataque" then inicioAtaque = quadro.Time end
			end
		end
		if modalidade == "Frente" then
			assert(math.abs(fim - Configuracao.DuracaoFrontal - Configuracao.DuracaoAtaque) < 0.00001)
			assert(inicioAtaque and math.abs(inicioAtaque - Configuracao.DuracaoFrontal) < 0.00001)
			assert(acerto and math.abs(acerto - Configuracao.DuracaoFrontal - Configuracao.TempoAcerto) < 0.00001,
				"Dano deve coincidir com o corte do Blender")
		else
			assert(math.abs(fim - Configuracao.DuracaoCurta) < 0.00001)
			assert(acerto == nil, "Dash curto nao deve causar ataque")
		end
	end
end

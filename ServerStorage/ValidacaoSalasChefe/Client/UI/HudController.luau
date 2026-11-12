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

local MaterialDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.MaterialDefinitions)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NumberFormat = require(ReplicatedStorage.Shared.Utils.NumberFormat)

local HudController = {}

local MONEY_GREEN = Color3.fromRGB(80, 255, 84)
local connections: { RBXScriptConnection } = {}
local healthConnections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local notification: TextLabel? = nil
local notificationStroke: UIStroke? = nil
local notificationVersion = 0

local notificationColors: { [string]: Color3 } = {
	Error = Color3.fromRGB(255, 101, 101),
	Damage = Color3.fromRGB(255, 120, 120),
	Priority = Color3.fromRGB(255, 219, 82),
	Treasure = Color3.fromRGB(102, 255, 157),
	Upgrade = Color3.fromRGB(101, 190, 255),
	Offline = Color3.fromRGB(101, 190, 255),
	Salvage = Color3.fromRGB(116, 255, 188),
}

local rarityColors: { [string]: Color3 } = {
	Common = Color3.fromRGB(220, 220, 225),
	Uncommon = Color3.fromRGB(93, 236, 130),
	Rare = Color3.fromRGB(80, 147, 255),
	Epic = Color3.fromRGB(181, 93, 255),
	Mythic = Color3.fromRGB(255, 91, 177),
	Legendary = Color3.fromRGB(255, 176, 54),
	Secret = Color3.fromRGB(255, 77, 77),
}

-- Cria um UIStroke padronizado para manter textos legíveis sobre diferentes fundos do mundo.
local function adicionarContorno(label: TextLabel | TextButton, thickness: number): UIStroke
	local outline = Instance.new("UIStroke")
	outline.Name = "TextOutline"
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Color = Color3.new(0, 0, 0)
	outline.Thickness = thickness
	outline.Transparency = 0
	outline.Parent = label
	return outline
end

-- Aplica ao elemento visual um UICorner com raio em pixels definido pelo chamador.
local function adicionarCantoArredondado(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

-- Cria um TextLabel transparente com posicionamento, tipografia, cor e alinhamento comuns ao HUD.
local function criarRotulo(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	textSize: number,
	alignment: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextSize = textSize
	label.TextXAlignment = alignment
	label.Font = Enum.Font.GothamBold
	label.Parent = parent
	return label
end

-- Monta uma linha de status com nome, trilho, preenchimento e valor, retornando os elementos que recebem atualizações.
local function criarBarra(
	parent: Instance,
	name: string,
	y: number,
	color: Color3,
	height: number
): (Frame, TextLabel, Frame)
	local row = Instance.new("Frame")
	row.Name = name
	row.Position = UDim2.fromOffset(0, y)
	row.Size = UDim2.fromOffset(235, 18)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local nameLabel = criarRotulo(
		row,
		"Name",
		UDim2.fromOffset(0, 0),
		UDim2.fromOffset(45, 18),
		Color3.new(1, 1, 1),
		11,
		Enum.TextXAlignment.Left
	)
	nameLabel.Text = string.upper(name)
	adicionarContorno(nameLabel, 1)

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(48, math.floor((18 - height) / 2))
	track.Size = UDim2.fromOffset(116, height)
	track.BackgroundColor3 = Color3.new(1, 1, 1)
	track.BackgroundTransparency = 0.76
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.Parent = row
	adicionarCantoArredondado(track, height)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = track
	adicionarCantoArredondado(fill, height)

	local value = criarRotulo(
		row,
		"Value",
		UDim2.fromOffset(169, 0),
		UDim2.fromOffset(66, 18),
		Color3.new(1, 1, 1),
		12,
		Enum.TextXAlignment.Right
	)
	adicionarContorno(value, 1.5)
	return fill, value, row
end

-- Desconecta todas as conexões de uma coleção e esvazia a tabela para permitir reinicialização segura da interface.
local function desconectarTodos(list: { RBXScriptConnection })
	for _, connection in list do
		connection:Disconnect()
	end
	table.clear(list)
end

-- Exibe uma notificação validada com a cor de sua categoria e agenda seu desaparecimento após três segundos.
-- Um contador de versão impede que o temporizador de uma mensagem antiga esconda uma notificação mais recente.
function HudController.ExibirNotificacao(payload: any)
	local label = notification
	local outline = notificationStroke
	if not label or not outline or type(payload) ~= "table" or type(payload.Text) ~= "string" then
		return
	end
	notificationVersion += 1
	local version = notificationVersion
	label.Text = payload.Text
	label.TextColor3 = notificationColors[payload.Kind] or Color3.new(1, 1, 1)
	TweenService:Create(label, TweenInfo.new(0.15), { TextTransparency = 0 }):Play()
	TweenService:Create(outline, TweenInfo.new(0.15), { Transparency = 0 }):Play()
	task.delay(3, function()
		if notificationVersion == version and label.Parent then
			TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			TweenService:Create(outline, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
	end)
end

-- Constrói o HUD local e conecta seus rótulos e barras aos atributos replicados do jogador e do Humanoid atual.
-- Chamadas repetidas são ignoradas enquanto a ScreenGui já estiver ativa.
function HudController.Iniciar(player: Player)
	if gui then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("RUM_HUD")
	if existing then
		existing:Destroy()
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "RUM_HUD"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false
	screen.DisplayOrder = 10
	screen.Parent = playerGui
	gui = screen

	local status = Instance.new("Frame")
	status.Name = "Status"
	status.AnchorPoint = Vector2.new(0, 1)
	status.Position = UDim2.new(0, 20, 1, if UserInputService.TouchEnabled then -112 else -82)
	status.Size = UDim2.fromOffset(235, 118)
	status.BackgroundTransparency = 1
	status.Parent = screen

	local cashLabel = criarRotulo(
		status,
		"Cash",
		UDim2.fromOffset(0, 0),
		UDim2.fromOffset(142, 30),
		MONEY_GREEN,
		25,
		Enum.TextXAlignment.Left
	)
	cashLabel.Font = Enum.Font.GothamBlack
	adicionarContorno(cashLabel, 2)
	local weaponLabel = criarRotulo(
		status,
		"Weapon",
		UDim2.fromOffset(142, 5),
		UDim2.fromOffset(93, 20),
		Color3.fromRGB(145, 210, 255),
		13,
		Enum.TextXAlignment.Right
	)
	adicionarContorno(weaponLabel, 1.5)
	local cargoLabel = criarRotulo(
		status,
		"Cargo",
		UDim2.fromOffset(0, 29),
		UDim2.fromOffset(235, 20),
		Color3.new(1, 1, 1),
		12,
		Enum.TextXAlignment.Left
	)
	cargoLabel.TextTruncate = Enum.TextTruncate.AtEnd
	adicionarContorno(cargoLabel, 1.5)

	local healthFill, healthValue = criarBarra(status, "Vida", 52, Color3.fromRGB(235, 75, 85), 6)
	local manaFill, manaValue = criarBarra(status, "Mana", 74, Color3.fromRGB(70, 145, 255), 6)

	local materialsButton = Instance.new("TextButton")
	materialsButton.Name = "MaterialsButton"
	materialsButton.AnchorPoint = Vector2.new(1, 0)
	materialsButton.Position = UDim2.new(1, -18, 0, 18)
	materialsButton.Size = UDim2.fromOffset(155, 30)
	materialsButton.BackgroundTransparency = 1
	materialsButton.Text = if UserInputService.TouchEnabled then "MATERIAIS" else "MATERIAIS  [I]"
	materialsButton.TextColor3 = Color3.fromRGB(130, 220, 255)
	materialsButton.TextSize = 14
	materialsButton.TextXAlignment = Enum.TextXAlignment.Right
	materialsButton.Font = Enum.Font.GothamBold
	materialsButton.AutoButtonColor = false
	materialsButton.Parent = screen
	adicionarContorno(materialsButton, 1.5)

	local materialsPanel = Instance.new("Frame")
	materialsPanel.Name = "Materials"
	materialsPanel.AnchorPoint = Vector2.new(1, 0)
	materialsPanel.Position = UDim2.new(1, -18, 0, 54)
	materialsPanel.Size = UDim2.fromOffset(330, 225)
	materialsPanel.BackgroundTransparency = 1
	materialsPanel.Visible = false
	materialsPanel.Parent = screen

	local materialDescriptions: { [string]: string } = {
		DungeonIron = "Metal básico de desmontagem",
		ArcaneCrystal = "Cristal de progressão arcana",
		ArcaneCore = "Núcleo de tesouros épicos",
		MythicCore = "Componente de origem mítica",
		LegendaryMaterial = "Material dos achados lendários",
	}
	local materialLabels: { [string]: TextLabel } = {}
	for index, materialId in
		{ "DungeonIron", "ArcaneCrystal", "ArcaneCore", "MythicCore", "LegendaryMaterial" }
	do
		local y = (index - 1) * 42
		local nameLabel = criarRotulo(
			materialsPanel,
			materialId,
			UDim2.fromOffset(0, y),
			UDim2.fromOffset(250, 20),
			Color3.new(1, 1, 1),
			13,
			Enum.TextXAlignment.Right
		)
		nameLabel.Text = (MaterialDefinitions.ObterPorId(materialId) :: Types.MaterialDefinition).DisplayName
		adicionarContorno(nameLabel, 1)
		local description = criarRotulo(
			materialsPanel,
			"Description",
			UDim2.fromOffset(0, y + 19),
			UDim2.fromOffset(250, 17),
			Color3.fromRGB(205, 210, 222),
			10,
			Enum.TextXAlignment.Right
		)
		description.Text = materialDescriptions[materialId]
		adicionarContorno(description, 1)
		local amount = criarRotulo(
			materialsPanel,
			"Amount",
			UDim2.fromOffset(258, y + 4),
			UDim2.fromOffset(72, 25),
			MONEY_GREEN,
			17,
			Enum.TextXAlignment.Right
		)
		amount.Font = Enum.Font.GothamBlack
		adicionarContorno(amount, 1.5)
		materialLabels[materialId] = amount
	end

	local notice = criarRotulo(
		screen,
		"Notification",
		UDim2.new(0.5, 0, 0, 26),
		UDim2.new(1, -40, 0, 48),
		Color3.new(1, 1, 1),
		18,
		Enum.TextXAlignment.Center
	)
	notice.AnchorPoint = Vector2.new(0.5, 0)
	notice.TextWrapped = true
	notice.TextTransparency = 1
	notice.Font = Enum.Font.GothamBlack
	notification = notice
	local noticeOutline = adicionarContorno(notice, 2)
	noticeOutline.Transparency = 1
	notificationStroke = noticeOutline
	local noticeSize = Instance.new("UISizeConstraint")
	noticeSize.MaxSize = Vector2.new(520, 48)
	noticeSize.Parent = notice

	-- Ajusta o preenchimento proporcional e o texto numérico de uma barra, tratando máximos inválidos como vazios.
	local function atualizarBarra(
		fill: Frame,
		valueLabel: TextLabel,
		value: number,
		maximum: number
	)
		fill.Size = UDim2.fromScale(if maximum > 0 then math.clamp(value / maximum, 0, 1) else 0, 1)
		valueLabel.Text = string.format("%d/%d", math.floor(value + 0.5), math.floor(maximum + 0.5))
	end

	-- Lê os saldos replicados de materiais e atualiza seus rótulos com separadores de milhares.
	local function atualizarMateriais()
		for materialId, label in materialLabels do
			label.Text = NumberFormat.formatarInteiro(
				tonumber(player:GetAttribute(`Material_{materialId}`)) or 0
			)
		end
	end

	-- Sincroniza recursos, dinheiro, arma e carga exibidos no HUD com os atributos atuais do Player.
	local function atualizarAtributos()
		local mana = tonumber(player:GetAttribute("Mana")) or 0
		local maxMana = tonumber(player:GetAttribute("MaxMana")) or 100
		atualizarBarra(manaFill, manaValue, mana, maxMana)
		cashLabel.Text = `${NumberFormat.compactar(tonumber(player:GetAttribute("Cash")) or 0)}`
		weaponLabel.Text = `ARMA N{math.floor(tonumber(player:GetAttribute("WeaponLevel")) or 1)}`
		if player:GetAttribute("CarryingVulnerableCargo") then
			local rarity = tostring(player:GetAttribute("TreasureRarity") or "")
			cargoLabel.Text = tostring(player:GetAttribute("TreasureName") or "CARGA")
			cargoLabel.TextColor3 = rarityColors[rarity] or Color3.new(1, 1, 1)
		else
			local secured = math.floor(tonumber(player:GetAttribute("SecuredCargoCount")) or 0)
			local maximum = math.floor(tonumber(player:GetAttribute("MaxSecuredCargo")) or 100)
			cargoLabel.Text = `SEGUROS {secured}/{maximum}`
			cargoLabel.TextColor3 = Color3.new(1, 1, 1)
		end
	end

	-- Troca as conexões de vida para o Humanoid do personagem recém-criado, evitando observar rigs anteriores.
	local function vincularPersonagem(character: Model)
		desconectarTodos(healthConnections)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		-- Reflete imediatamente Health e MaxHealth do Humanoid na barra de vida.
		local function atualizarVida()
			atualizarBarra(healthFill, healthValue, humanoid.Health, humanoid.MaxHealth)
		end
		table.insert(healthConnections, humanoid.HealthChanged:Connect(atualizarVida))
		table.insert(
			healthConnections,
			humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(atualizarVida)
		)
		atualizarVida()
	end

	-- Abre ou fecha o painel de materiais e atualiza seus valores sempre que ele se torna visível.
	local function alternarMateriais()
		materialsPanel.Visible = not materialsPanel.Visible
		if materialsPanel.Visible then
			atualizarMateriais()
		end
	end

	table.insert(connections, materialsButton.Activated:Connect(alternarMateriais))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.KeyCode == Enum.KeyCode.I then
				alternarMateriais()
			end
		end)
	)
	for _, material in MaterialDefinitions.ObterTodos() do
		local materialId = material.Id
		table.insert(
			connections,
			player:GetAttributeChangedSignal(`Material_{materialId}`):Connect(atualizarMateriais)
		)
	end
	for _, attribute in
		{
			"Mana",
			"MaxMana",
			"Cash",
			"WeaponLevel",
			"CarryingVulnerableCargo",
			"TreasureName",
			"TreasureRarity",
			"SecuredCargoCount",
			"MaxSecuredCargo",
		}
	do
		table.insert(
			connections,
			player:GetAttributeChangedSignal(attribute):Connect(atualizarAtributos)
		)
	end
	table.insert(connections, player.CharacterAdded:Connect(vincularPersonagem))
	if player.Character then
		task.spawn(vincularPersonagem, player.Character)
	end
	atualizarMateriais()
	atualizarAtributos()
end

-- Desconecta todos os sinais, destrói a ScreenGui e limpa referências para permitir uma inicialização futura.
function HudController.Parar()
	desconectarTodos(connections)
	desconectarTodos(healthConnections)
	if gui then
		gui:Destroy()
	end
	gui = nil
	notification = nil
	notificationStroke = nil
end

return HudController

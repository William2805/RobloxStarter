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

local CollectionService = game:GetService("CollectionService")
local WorldService = {}

local assignedByPlayer: { [Player]: Model } = {}
local assignedBySlot: { [Model]: Player } = {}

-- Reúne as dez bases marcadas no mundo e as ordena pelo BaseSlotId para tornar a atribuição determinística.
local function obterEspacosBases(): { Model }
	local slots = {}
	for _, instance in CollectionService:GetTagged("BaseSlot") do
		if instance:IsA("Model") then
			table.insert(slots, instance)
		end
	end
	table.sort(slots, function(a, b)
		return (a:GetAttribute("BaseSlotId") or 0) < (b:GetAttribute("BaseSlotId") or 0)
	end)
	return slots
end

-- Testa a inclusão de um ponto na caixa orientada da peça após convertê-lo para coordenadas locais.
local function pontoEstaDentroParte(part: BasePart, point: Vector3): boolean
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size * 0.5
	return math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Y) <= half.Y
		and math.abs(localPoint.Z) <= half.Z
end

-- Atualiza o texto de identificação exibido na base para refletir seu proprietário atual ou disponibilidade.
local function atualizarRotuloProprietario(base: Model, text: string)
	local label = base:FindFirstChild("OwnerText", true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- Alterna transparência, colisão e interação dos componentes da oficina conforme seu estado de compra.
local function definirVisibilidadeOficina(base: Model, purchased: boolean)
	local visual = base:FindFirstChild("WorkshopVisual", true)
	if not visual then
		return
	end
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = if purchased then 0 else 0.8
			descendant.CanCollide = purchased
		end
	end
	local pad = base:FindFirstChild("WorkshopPad", true)
	local purchasePrompt = if pad
		then pad:FindFirstChild("WorkshopPurchasePrompt") or pad:FindFirstChildOfClass(
			"ProximityPrompt"
		)
		else nil
	if purchasePrompt and purchasePrompt:IsA("ProximityPrompt") then
		purchasePrompt.Name = "WorkshopPurchasePrompt"
		purchasePrompt.Enabled = not purchased
	end
	local salvagePrompt = if pad then pad:FindFirstChild("SalvagePrompt") else nil
	if salvagePrompt and salvagePrompt:IsA("ProximityPrompt") then
		salvagePrompt.Enabled = purchased
	end
end

-- Descobre as bases existentes e limpa associações de proprietário deixadas pela cena de edição.
function WorldService:Inicializar()
	assert(#obterEspacosBases() >= 10, "RUM: o mundo precisa de 10 modelos com a tag BaseSlot")
end

-- Reserva para o jogador a primeira base livre, registra a posse e atualiza a identificação visual correspondente.
function WorldService:AtribuirBase(player: Player): Model?
	if assignedByPlayer[player] then
		return assignedByPlayer[player]
	end
	for _, base in obterEspacosBases() do
		if not assignedBySlot[base] then
			assignedByPlayer[player] = base
			assignedBySlot[base] = player
			base:SetAttribute("OwnerUserId", player.UserId)
			base:SetAttribute("OwnerName", player.DisplayName)
			player:SetAttribute("BaseSlotId", base:GetAttribute("BaseSlotId"))
			local ownerSpawn = base:FindFirstChild("OwnerSpawn", true)
			if ownerSpawn and ownerSpawn:IsA("SpawnLocation") then
				player.RespawnLocation = ownerSpawn
			end
			atualizarRotuloProprietario(
				base,
				`{player.DisplayName}\nBase {base:GetAttribute("BaseSlotId")}`
			)
			return base
		end
	end
	return nil
end

-- Retorna a base atualmente reservada para o jogador, ou nil quando ele ainda não recebeu um slot.
function WorldService:ObterBase(player: Player): Model?
	return assignedByPlayer[player]
end

-- Resolve o Player associado ao identificador de proprietário armazenado na base.
function WorldService:ObterProprietario(base: Model): Player?
	return assignedBySlot[base]
end

-- Move o personagem para o ponto de spawn de sua base, respeitando a orientação definida no modelo.
function WorldService:TeletransportarParaBase(player: Player, character: Model)
	local base = assignedByPlayer[player]
	local spawnPart = if base then base:FindFirstChild("OwnerSpawn", true) else nil
	if spawnPart and spawnPart:IsA("BasePart") then
		character:PivotTo(spawnPart.CFrame + Vector3.new(0, 3, 0))
	end
end

-- Verifica se a raiz do personagem está contida em qualquer peça marcada como zona segura.
function WorldService:EstaEmZonaSegura(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, instance in CollectionService:GetTagged("SafeZone") do
		if instance:IsA("BasePart") and pontoEstaDentroParte(instance, root.Position) then
			return true
		end
	end
	return false
end

-- Localiza na base do jogador o pedestal correspondente ao índice persistido solicitado.
function WorldService:ObterPedestal(player: Player, slotIndex: number): BasePart?
	local base = assignedByPlayer[player]
	if not base then
		return nil
	end
	for _, instance in CollectionService:GetTagged("PedestalSlot") do
		if
			instance:IsA("BasePart")
			and instance:IsDescendantOf(base)
			and instance:GetAttribute("SlotIndex") == slotIndex
		then
			return instance
		end
	end
	return nil
end

-- Aplica à oficina da base do jogador a aparência e interatividade correspondentes ao estado de compra.
function WorldService:AtualizarVisualOficina(player: Player, purchased: boolean)
	local base = assignedByPlayer[player]
	if base then
		definirVisibilidadeOficina(base, purchased)
	end
end

-- Remove a associação entre jogador e base, restaura o rótulo e devolve o slot ao conjunto disponível.
function WorldService:LiberarBase(player: Player)
	local base = assignedByPlayer[player]
	if not base then
		return
	end
	assignedByPlayer[player] = nil
	assignedBySlot[base] = nil
	base:SetAttribute("OwnerUserId", 0)
	base:SetAttribute("OwnerName", "Livre")
	atualizarRotuloProprietario(base, `Base {base:GetAttribute("BaseSlotId")}\nLivre`)
	definirVisibilidadeOficina(base, false)
	player:SetAttribute("BaseSlotId", nil)
	player.RespawnLocation = nil
end

return WorldService

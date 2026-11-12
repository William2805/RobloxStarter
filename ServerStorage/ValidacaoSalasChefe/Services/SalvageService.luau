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

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TreasureEconomy = require(ReplicatedStorage.Shared.Loot.TreasureEconomy)

local SalvageService = {}
local DataService: any = nil
local WorldService: any = nil
local InventoryService: any = nil
local Notify: RemoteEvent
local salvaging: { [Player]: boolean } = {}

-- Confirma que o personagem vivo está dentro da distância permitida do ponto de reciclagem.
local function estaProximo(player: Player, part: BasePart, distance: number): boolean
	local root = if player.Character
		then player.Character:FindFirstChild("HumanoidRootPart")
		else nil
	return root ~= nil
		and root:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= distance
end

-- Converte a tabela de materiais recebidos em uma mensagem curta e ordenada para a notificação do jogador.
local function formatarTextoRecompensas(rewards: { [string]: number }): string
	local parts = {}
	for _, material in MaterialDefinitions.ObterTodos() do
		local materialId, displayName = material.Id, material.DisplayName
		local amount = rewards[materialId]
		if amount and amount > 0 then
			table.insert(parts, `{amount} {displayName}`)
		end
	end
	return table.concat(parts, " • ")
end

-- Injeta os serviços necessários e conecta os pontos de reciclagem existentes às interações de jogadores.
function SalvageService:Inicializar(
	dataService: any,
	worldService: any,
	inventoryService: any,
	notifyRemote: RemoteEvent
)
	DataService, WorldService, InventoryService, Notify =
		dataService, worldService, inventoryService, notifyRemote
	for _, instance in CollectionService:GetTagged("WorkshopPad") do
		if instance:IsA("BasePart") then
			local prompt = instance:FindFirstChild("SalvagePrompt") :: ProximityPrompt
			if not prompt then
				prompt = Instance.new("ProximityPrompt")
				prompt.Name = "SalvagePrompt"
				prompt.ActionText = "Desmontar carga equipada"
				prompt.ObjectText = "Oficina"
				prompt.HoldDuration = 1.25
				prompt.MaxActivationDistance = 10
				prompt.RequiresLineOfSight = false
				prompt.Enabled = false
				prompt.Parent = instance
			end
			prompt.Triggered:Connect(function(player)
				self:TentarReciclar(player, instance)
			end)
		end
	end
end

-- Valida base, proximidade e carga segura antes de consumi-la e creditar os materiais sorteados no servidor.
function SalvageService:TentarReciclar(player: Player, pad: BasePart): boolean
	if salvaging[player] or not estaProximo(player, pad, 12) then
		return false
	end
	local base, profile = WorldService:ObterBase(player), DataService:ObterPerfil(player)
	if not base or not pad:IsDescendantOf(base) or not profile or profile.Upgrades.Workshop < 1 then
		return false
	end
	local tool = InventoryService:ObterCargaEquipada(player, "Secured")
	if not tool then
		Notify:FireClient(
			player,
			{ Kind = "Info", Text = "Equipe um baú ou tesouro seguro para desmontar." }
		)
		return false
	end
	local instanceId = tostring(tool:GetAttribute("CargoInstanceId") or "")
	local record = DataService:EncontrarCargaSegura(player, instanceId)
	if not record then
		return false
	end
	salvaging[player] = true
	local rewards = TreasureEconomy.sortearReciclagem(record.RewardId)
	local removed = DataService:RemoverCargaSegura(player, instanceId)
	if not removed or not DataService:AdicionarMateriais(player, rewards) then
		salvaging[player] = nil
		return false
	end
	InventoryService:ReconciliarCargasSeguras(player)
	task.spawn(function()
		DataService:Salvar(player, false)
	end)
	salvaging[player] = nil
	Notify:FireClient(player, {
		Kind = "Salvage",
		Text = `Desmontagem concluída: {formatarTextoRecompensas(rewards)}`,
		Rewards = rewards,
	})
	return true
end

-- Remove o bloqueio temporário de interação associado ao jogador que saiu da sessão.
function SalvageService:Liberar(player: Player)
	salvaging[player] = nil
end
return SalvageService

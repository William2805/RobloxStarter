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

local UpgradeConfig = require(game:GetService("ReplicatedStorage").Shared.Config.UpgradeConfig)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")


local UpgradeService = {}

local DataService: any = nil
local WorldService: any = nil
local Notify: RemoteEvent
local purchasing: { [Player]: boolean } = {}

-- Reutiliza ou cria o ProximityPrompt de compra da oficina com os textos e a distância configurados.
local function obterPrompt(part: BasePart): ProximityPrompt
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Construir oficina"
		prompt.ObjectText = `Custo: {UpgradeConfig.WorkshopCost}`
		prompt.HoldDuration = 0.35
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end
	prompt.Name = "WorkshopPurchasePrompt"
	return prompt
end

-- Valida que o personagem possui raiz e permanece fisicamente próximo ao pad que originou a compra.
local function estaProximo(player: Player, part: BasePart, distance: number): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return root ~= nil
		and root:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= distance
end

-- Registra as dependências do serviço e conecta os prompts de oficina das bases às validações de compra.
function UpgradeService:Inicializar(dataService: any, worldService: any, notifyRemote: RemoteEvent)
	DataService = dataService
	WorldService = worldService
	Notify = notifyRemote

	for _, instance in CollectionService:GetTagged("WorkshopPad") do
		if instance:IsA("BasePart") then
			local prompt = obterPrompt(instance)
			prompt.Triggered:Connect(function(player)
				self:TentarComprarOficina(player, instance)
			end)
		end
	end
end

-- Reaplica ao mundo o estado persistido da oficina do jogador após sua base e perfil estarem disponíveis.
function UpgradeService:Restaurar(player: Player)
	local profile = DataService:ObterPerfil(player)
	if not profile then
		return
	end
	WorldService:AtualizarVisualOficina(player, profile.Upgrades.Workshop >= 1)
end

-- Autoriza a compra somente para o dono da base, próximo ao pad, sem aquisição anterior e com saldo suficiente.
-- Em caso de sucesso, persiste o upgrade, atualiza o cenário e notifica o jogador.
function UpgradeService:TentarComprarOficina(player: Player, pad: BasePart): boolean
	if purchasing[player] or not estaProximo(player, pad, 12) then
		return false
	end
	local base = WorldService:ObterBase(player)
	if not base or not pad:IsDescendantOf(base) then
		return false
	end
	local profile = DataService:ObterPerfil(player)
	if not profile then
		return false
	end
	if profile.Upgrades.Workshop >= 1 then
		Notify:FireClient(player, { Kind = "Info", Text = "A oficina já foi construída." })
		return false
	end

	purchasing[player] = true
	if not DataService:TentarGastar(player, UpgradeConfig.WorkshopCost) then
		purchasing[player] = nil
		Notify:FireClient(
			player,
			{ Kind = "Error", Text = `Você precisa de {UpgradeConfig.WorkshopCost} moedas.` }
		)
		return false
	end

	if not DataService:DefinirOficinaComprada(player) then
		DataService:AdicionarDinheiro(player, UpgradeConfig.WorkshopCost)
		purchasing[player] = nil
		return false
	end

	WorldService:AtualizarVisualOficina(player, true)
	DataService:Salvar(player, false)
	purchasing[player] = nil
	Notify:FireClient(
		player,
		{ Kind = "Upgrade", Text = "Oficina construída! Arma nível 2 liberada." }
	)
	return true
end

-- Limpa o debounce de compra mantido para o jogador ao encerrar sua sessão.
function UpgradeService:Liberar(player: Player)
	purchasing[player] = nil
end

return UpgradeService

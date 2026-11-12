--!strict

local DungeonConfig = require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Config.DungeonConfig)
local EnemyDefinitions = require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Definitions.EnemyDefinitions)
local EncounterRoomDefinitions = require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Definitions.EncounterRoomDefinitions)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")


local Types = require(game.ServerStorage.ValidacaoGuardaDummy20261021.Shared.Types)

local DungeonService = {}

type EncounterState = {
	EncounterId: string,
	Socket: BasePart,
	Room: Model,
	RoomBounds: BasePart,
	ReturnPoint: BasePart,
	Generation: number,
}

local EnemyService: any = nil
local encounters: { [string]: EncounterState } = {}
local generations: { [string]: number } = {}
local runtimeFolder: Folder
local rng = Random.new()
local stopped = false

-- Converte o ponto para o espaço local da peça e verifica se ele está contido nos três eixos de sua caixa.
local function pontoEstaDentroParte(part: BasePart, point: Vector3): boolean
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local half = part.Size * 0.5
	return math.abs(localPoint.X) <= half.X
		and math.abs(localPoint.Y) <= half.Y
		and math.abs(localPoint.Z) <= half.Z
end

-- Sorteia um ID proporcionalmente aos pesos positivos da lista usando a fonte aleatória recebida.
local function escolherPorPeso(entries: { { Id: string, Weight: number } }, random: Random): string
	local total = 0
	for _, entry in entries do
		total += math.max(0, entry.Weight)
	end
	assert(total > 0, "RUM: sorteio ponderado sem peso")
	local value = random:NextNumber(0, total)
	local cursor = 0
	for _, entry in entries do
		cursor += math.max(0, entry.Weight)
		if value <= cursor then
			return entry.Id
		end
	end
	return entries[#entries].Id
end

-- Localiza a pasta de modelos de salas no catálogo compartilhado, retornando nil quando o mundo ainda não foi montado.
local function obterPastaModelosSala(): Folder?
	local content = ServerStorage:FindFirstChild("Content")
	local props = if content then content:FindFirstChild("Props") else nil
	local cave = if props then props:FindFirstChild("Cave") else nil
	local rooms = if cave then cave:FindFirstChild("EncounterRooms") else nil
	return if rooms and rooms:IsA("Folder") then rooms else nil
end

-- Coleta e ordena os sockets marcados para encontros, garantindo uma sequência espacial determinística da galeria.
local function obterPontosEncontro(): { BasePart }
	local result = {}
	for _, instance in CollectionService:GetTagged("EncounterSocket") do
		if instance:IsA("BasePart") and instance:IsDescendantOf(Workspace) then
			table.insert(result, instance)
		end
	end
	table.sort(result, function(a, b)
		return tostring(a:GetAttribute("SocketId")) < tostring(b:GetAttribute("SocketId"))
	end)
	return result
end

-- Seleciona uma definição de inimigo conforme os pesos configurados, aceitando uma fonte aleatória injetada para testes.
function DungeonService.EscolherIdDefinicaoInimigo(random: Random?): string
	local entries = {}
	for _, definition in EnemyDefinitions.ObterTodos() do
		local id = definition.Id
		table.insert(entries, { Id = id, Weight = definition.SpawnWeight })
	end
	table.sort(entries, function(a, b)
		return a.Id < b.Id
	end)
	return escolherPorPeso(entries, random or rng)
end

-- Sorteia e retorna a configuração de sala que orientará a composição do próximo encontro.
function DungeonService.EscolherDefinicaoSala(random: Random?): Types.EncounterRoomDefinition
	local entries = {}
	for _, definition in EncounterRoomDefinitions.ObterTodos() do
		table.insert(entries, { Id = definition.Id, Weight = definition.Weight })
	end
	local selectedId = escolherPorPeso(entries, random or rng)
	for _, definition in EncounterRoomDefinitions.ObterTodos() do
		if definition.Id == selectedId then
			return definition
		end
	end
	error(`RUM: sala sorteada ausente {selectedId}`)
end

-- Registra a dependência de inimigos e constrói um encontro inicial para cada socket disponível na caverna.
function DungeonService:Inicializar(enemyService: any)
	-- As previas do editor nunca coexistem com as salas reais e suas superficies.
	local previa = Workspace:FindFirstChild("PreviaSalasMina")
	if previa then previa:Destroy() end
	EnemyService = enemyService
	stopped = false
	runtimeFolder = Workspace:FindFirstChild("RUM_RuntimeDungeon") :: Folder
	if not runtimeFolder then
		runtimeFolder = Instance.new("Folder")
		runtimeFolder.Name = "RUM_RuntimeDungeon"
		runtimeFolder.Parent = Workspace
	end
	for _, child in runtimeFolder:GetChildren() do
		child:Destroy()
	end
	table.clear(encounters)
	table.clear(generations)
	local sockets = obterPontosEncontro()
	assert(
		#sockets == DungeonConfig.ActiveEncounters,
		`RUM: esperava {DungeonConfig.ActiveEncounters} EncounterSocket, encontrou {#sockets}`
	)
	for _, socket in sockets do
		self:ConstruirEncontro(socket)
	end
end

-- Gera uma sala para o socket, cria seus inimigos e associa uma geração que invalida reciclagens antigas.
function DungeonService:ConstruirEncontro(socket: BasePart)
	if stopped or not socket.Parent then
		return
	end
	local socketId = tostring(socket:GetAttribute("SocketId") or socket.Name)
	local generation = (generations[socketId] or 0) + 1
	generations[socketId] = generation
	local definition = self.EscolherDefinicaoSala()
	local modeloSalaFixo = socket:GetAttribute("ModeloSalaFixo")
	if typeof(modeloSalaFixo) == "string" then
		local salaConfigurada = EncounterRoomDefinitions.ObterPorId(modeloSalaFixo)
		assert(salaConfigurada, "Sala fixa desconhecida: " .. modeloSalaFixo)
		definition = salaConfigurada
	end
	local folder = obterPastaModelosSala()
	local template = if folder then folder:FindFirstChild(definition.TemplateName) else nil
	assert(
		template and template:IsA("Model"),
		`RUM: template de sala ausente {definition.TemplateName}`
	)
	local room = template:Clone()
	room.Name = `{socketId}_{definition.Id}`
	room:SetAttribute("EncounterId", socketId)
	room:SetAttribute("RoomTemplateId", definition.Id)
	room:SetAttribute("Generation", generation)
	room.Parent = runtimeFolder
	room:PivotTo(socket.CFrame)
	CollectionService:AddTag(room, "EncounterRoom")
	local enemyAnchor = room:FindFirstChild("EnemyAnchor", true)
	local lootAnchor = room:FindFirstChild("LootAnchor", true)
	local roomBounds = room:FindFirstChild("RoomBounds", true)
	local returnPoint = room:FindFirstChild("ReturnPoint", true)
	assert(enemyAnchor and enemyAnchor:IsA("BasePart"), `RUM: {definition.Id} sem EnemyAnchor`)
	assert(lootAnchor and lootAnchor:IsA("BasePart"), `RUM: {definition.Id} sem LootAnchor`)
	assert(roomBounds and roomBounds:IsA("BasePart"), `RUM: {definition.Id} sem RoomBounds`)
	assert(returnPoint and returnPoint:IsA("BasePart"), `RUM: {definition.Id} sem ReturnPoint`)
	CollectionService:AddTag(enemyAnchor, "EnemyAnchor")
	CollectionService:AddTag(lootAnchor, "LootAnchor")
	CollectionService:AddTag(roomBounds, "RoomBounds")
	CollectionService:AddTag(returnPoint, "ReturnPoint")
	local state: EncounterState = {
		EncounterId = socketId,
		Socket = socket,
		Room = room,
		RoomBounds = roomBounds,
		ReturnPoint = returnPoint,
		Generation = generation,
	}
	encounters[socketId] = state
	local context: Types.EncounterContext = {
		EncounterId = socketId,
		SocketId = socketId,
		Room = room,
		EnemyAnchor = enemyAnchor,
		LootAnchor = lootAnchor,
		RoomBounds = roomBounds,
		ReturnPoint = returnPoint,
	}
	local enemyId = self.EscolherIdDefinicaoInimigo()
	local idInimigoFixo = socket:GetAttribute("IdInimigoFixo")
	if typeof(idInimigoFixo) == "string" then
		assert(EnemyDefinitions.ObterPorId(idInimigoFixo), "Inimigo fixo desconhecido: " .. idInimigoFixo)
		enemyId = idInimigoFixo
	end
	room:SetAttribute("EnemyDefinitionId", enemyId)
	local spawned = EnemyService:CriarEncontro(context, enemyId, function(respawnSeconds: number)
		self:AgendarReciclagem(socketId, generation, respawnSeconds)
	end)
	assert(spawned, `RUM: falha ao criar inimigo para {socketId}`)
end

-- Programa a reconstrução de um encontro após o atraso, desde que sua geração ainda seja a mesma ao executar.
function DungeonService:AgendarReciclagem(encounterId: string, generation: number, seconds: number)
	task.delay(seconds, function()
		if stopped or generations[encounterId] ~= generation then
			return
		end
		self:ReciclarEncontro(encounterId)
	end)
end

-- Remove o encontro concluído e reutiliza seu socket para construir uma nova composição de sala e inimigos.
function DungeonService:ReciclarEncontro(encounterId: string)
	local state = encounters[encounterId]
	if not state then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			character
			and root
			and root:IsA("BasePart")
			and pontoEstaDentroParte(state.RoomBounds, root.Position)
		then
			character:PivotTo(state.ReturnPoint.CFrame + Vector3.new(0, 3, 0))
		end
	end
	local socket = state.Socket
	state.Room:Destroy()
	encounters[encounterId] = nil
	self:ConstruirEncontro(socket)
end

-- Conta os encontros atualmente registrados, independentemente do número de inimigos vivos em cada um.
function DungeonService:ObterQuantidadeEncontrosAtivos(): number
	local count = 0
	for _ in encounters do
		count += 1
	end
	return count
end

-- Invalida tarefas atrasadas e destrói todos os encontros ativos para encerrar o serviço de forma limpa.
function DungeonService:Parar()
	stopped = true
	for id in generations do
		generations[id] += 1
	end
end

return DungeonService


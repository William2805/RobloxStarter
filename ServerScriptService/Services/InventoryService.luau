--!strict

local TreasureConfig = require(game:GetService("ReplicatedStorage").Shared.Config.TreasureConfig)
local TreasureDefinitions =
    require(game:GetService("ReplicatedStorage").Shared.Definitions.TreasureDefinitions)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local WeaponDefinitions = require(ReplicatedStorage.Shared.Definitions.WeaponDefinitions)
local MontagemArmasService = require(script.Parent.MontagemArmasService)

local InventoryService = {}

local DataService: any = nil
local connections: { [Player]: { RBXScriptConnection } } = {}
local vulnerableTools: { [Player]: Tool } = {}
local securedTools: { [Player]: { [string]: Tool } } = {}
local backVisuals: { [Player]: Model } = {}
type RegistroArma = { Ferramenta: Tool, Definicao: Types.WeaponDefinition }
local armasJogadores: { [Player]: RegistroArma } = {}

-- Percorre o catálogo privado de props e retorna a pasta da categoria solicitada sem expor templates ao cliente.
local function obterPastaObjetos(category: string): Folder?
    local content = ServerStorage:FindFirstChild("Content")
    local props = if content then content:FindFirstChild("Props") else nil
    local folder = if props then props:FindFirstChild(category) else nil
    return if folder and folder:IsA("Folder") then folder else nil
end

-- Resolve no catálogo de equipamentos o modelo indicado pela definição da arma equipada.
local function obterModeloArma(definition: Types.WeaponDefinition): Model?
    local folder = obterPastaObjetos("Equipment")
    local template = if folder then folder:FindFirstChild(definition.TemplateName) else nil
    return if template and template:IsA("Model") then template else nil
end

-- Localiza o template visual de uma carga, preferindo a variante de raridade para baús e recorrendo ao modelo base.
local function obterModeloCarga(kind: string, rewardId: string, rarity: string?): Model?
    local folder = obterPastaObjetos("Treasures")
    if not folder then
        return nil
    end
    local reward = TreasureDefinitions.ObterPorId(rewardId)
    local name = if kind == "Chest"
        then TreasureConfig.ChestPropName
        else if reward then reward.ModelId else ""
    local rarityTemplateName = if kind == "Chest" and rarity then `{name}_{rarity}` else name
    local template = folder:FindFirstChild(rarityTemplateName) or folder:FindFirstChild(name)
    return if template and template:IsA("Model") then template else nil
end

-- Seleciona a aparência final da carga; somente baús podem trocar o template recebido por uma variante de raridade.
local function resolverModeloVisualCarga(template: Model, kind: string, rarity: string): Model
    if kind ~= "Chest" then
        return template
    end
    local folder = obterPastaObjetos("Treasures")
    local rarityTemplate = if folder
        then folder:FindFirstChild(`{TreasureConfig.ChestPropName}_{rarity}`)
        else nil
    return if rarityTemplate and rarityTemplate:IsA("Model") then rarityTemplate else template
end

-- Clona o modelo dentro da Tool, cria um Handle invisível e solda nele todas as peças sem colisão ou massa.
local function soldarVisualAoCabo(template: Model, tool: Tool)
    local visual = template:Clone()
    visual.Name = "Visual"
    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.6, 2.6, 0.6)
    handle.Transparency = 1
    handle.CanCollide = false
    handle.CanTouch = false
    handle.CanQuery = false
    handle.Massless = true
    handle.Parent = tool
    visual.Parent = tool
    visual:PivotTo(handle.CFrame)
    if tool:GetAttribute("CargoKind") == "Chest" then
        require(script.Parent.ApresentacaoBau).CentralizarVisual(visual, handle)
    end
    for _, descendant in visual:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = false
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
            descendant.Massless = true
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = handle
            weld.Part1 = descendant
            weld.Parent = descendant
        end
    end
end

-- Remove a representação de carga presa às costas do personagem e limpa sua referência interna.
local function destruirVisualCostas(player: Player)
    local visual = backVisuals[player]
    if visual then
        visual:Destroy()
    end
    backVisuals[player] = nil
end

-- Substitui o visual dorsal atual por uma cópia não colidível soldada ao torso com o deslocamento configurado.
-- Se personagem, torso ou peça primária não estiverem disponíveis, encerra sem deixar um modelo parcial.
local function criarVisualCostas(
    player: Player,
    template: Model,
    carryOffset: CFrame,
    tipoCarga: string
)
    destruirVisualCostas(player)
    local character = player.Character
    local torso = if character
        then character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
        else nil
    if not character or not torso or not torso:IsA("BasePart") then
        return
    end
    local visual = template:Clone()
    visual.Name = "RUM_CargoBackVisual"
    if tipoCarga == "Chest" then
        require(script.Parent.ApresentacaoBau).RedimensionarVisual(visual)
    end
    local primary = visual.PrimaryPart or visual:FindFirstChildWhichIsA("BasePart", true)
    if not primary then
        visual:Destroy()
        return
    end
    visual.PrimaryPart = primary
    visual.Parent = character
    for _, descendant in visual:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = false
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
            descendant.Massless = true
        end
    end
    visual:PivotTo(torso.CFrame * carryOffset)
    for _, descendant in visual:GetDescendants() do
        if descendant:IsA("BasePart") then
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = torso
            weld.Part1 = descendant
            weld.Parent = descendant
        end
    end
    backVisuals[player] = visual
end

-- Coleta todas as Tools identificadas como armas no Backpack e no personagem para detectar cópias ou versões obsoletas.
local function encontrarFerramentasArma(player: Player): { Tool }
    local result = {}
    for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
        if container then
            for _, child in container:GetChildren() do
                if child:IsA("Tool") and child:GetAttribute("ItemType") == "Weapon" then
                    table.insert(result, child)
                end
            end
        end
    end
    return result
end

-- Monta uma Tool de carga com identidade, segurança, raridade, renda e proprietário validados pelo servidor.
-- O modelo recebido é clonado e soldado a um Handle invisível para formar a representação equipada.
local function criarFerramentaCarga(
    player: Player,
    template: Model,
    instanceId: string,
    security: string,
    kind: string,
    name: string,
    rarity: string,
    tier: number,
    rewardId: string,
    incomePerSecond: number
): Tool
    local tool = Instance.new("Tool")
    tool.Name = name
    tool.ToolTip = if kind == "Chest"
        then `Baú selado • {rarity} • Tier {tier}`
        else `{rarity} • Leve ao pedestal`
    tool.CanBeDropped = false
    tool.RequiresHandle = true
    tool:SetAttribute("ItemType", "Cargo")
    tool:SetAttribute("CargoSecurity", security)
    tool:SetAttribute("CargoKind", kind)
    tool:SetAttribute("CargoInstanceId", instanceId)
    tool:SetAttribute("CargoRarity", rarity)
    tool:SetAttribute("CargoTier", tier)
    tool:SetAttribute("RewardId", rewardId)
    tool:SetAttribute("IncomePerSecond", incomePerSecond)
    local reward = TreasureDefinitions.ObterPorId(rewardId)
    tool:SetAttribute("WeightClass", if reward then reward.WeightClass else "Light")
    tool:SetAttribute("InventoryOwnerUserId", player.UserId)
    CollectionService:AddTag(tool, "CargoTool")
    soldarVisualAoCabo(template, tool)
    if kind == "Chest" then
        require(script.Parent.ApresentacaoBau).Preparar(tool)
    end
    return tool
end

-- Registra o serviço de dados usado para reconciliar as Tools com o inventário persistido.
function InventoryService:Inicializar(dataService: any)
    DataService = dataService
end

-- Garante que exista exatamente uma entidade de arma compatível com o nível atual do jogador.
-- Ferramentas duplicadas ou de nível antigo são destruídas antes de criar a versão correta no Backpack.
function InventoryService:GarantirArma(jogador: Player)
    local mochila = jogador:FindFirstChildOfClass("Backpack")
    if not mochila then
        return
    end
    local nivelEsperado = math.floor(tonumber(jogador:GetAttribute("WeaponLevel")) or 1)
    local definicao = WeaponDefinitions.ObterPorNivel(nivelEsperado)
        or WeaponDefinitions.ObterPorNivel(1)
    if not definicao then
        warn("[RUM] Definição da espada inicial ausente")
        return
    end
    local existentes = encontrarFerramentasArma(jogador)
    local atual = armasJogadores[jogador]
    local ferramentaAtual = if atual then atual.Ferramenta else nil
    local recipienteAtualValido = ferramentaAtual ~= nil
        and (ferramentaAtual.Parent == mochila or ferramentaAtual.Parent == jogador.Character)
    if atual and atual.Definicao == definicao and recipienteAtualValido then
        for _, ferramenta in existentes do
            if ferramenta ~= ferramentaAtual then
                ferramenta:Destroy()
            end
        end
        return
    end
    if atual then
        atual.Ferramenta:Destroy()
        armasJogadores[jogador] = nil
    end
    for _, ferramenta in existentes do
        ferramenta:Destroy()
    end
    local modelo = obterModeloArma(definicao)
    if not modelo then
        warn(`[RUM] Template de arma {definicao.TemplateName} ausente`)
        return
    end
    local ferramenta = MontagemArmasService.MontarArma(definicao, modelo, jogador.UserId)
    armasJogadores[jogador] = { Ferramenta = ferramenta, Definicao = definicao }
    ferramenta.Parent = mochila
end

-- Sincroniza as Tools de carga segura do Backpack com os registros persistidos, removendo órfãs e criando ausentes.
function InventoryService:ReconciliarCargasSeguras(player: Player)
    local backpack = player:FindFirstChildOfClass("Backpack")
    if not backpack or not DataService then
        return
    end
    local records = DataService:ObterCargasSeguras(player)
    local expected: { [string]: any } = {}
    for _, record in records do
        expected[record.InstanceId] = record
    end
    local playerTools = securedTools[player] or {}
    securedTools[player] = playerTools
    for instanceId, tool in playerTools do
        if not expected[instanceId] or tool.Parent == nil then
            if tool.Parent then
                tool:Destroy()
            end
            playerTools[instanceId] = nil
        end
    end
    for instanceId, record in expected do
        if not playerTools[instanceId] then
            local reward = TreasureDefinitions.ObterPorId(record.RewardId)
            local template = obterModeloCarga(record.Kind, record.RewardId, record.Rarity)
            if reward and template then
                local displayName = if record.Kind == "Chest"
                    then `Baú Seguro T{record.Tier} • {record.Rarity}`
                    else reward.DisplayName
                local tool = criarFerramentaCarga(
                    player,
                    template,
                    instanceId,
                    "Secured",
                    record.Kind,
                    displayName,
                    record.Rarity,
                    record.Tier,
                    record.RewardId,
                    record.IncomePerSecond
                )
                tool.Parent = backpack
                playerTools[instanceId] = tool
            end
        end
    end
end

-- Conecta respawn e mudança de nível para reconstruir arma e cargas seguras sempre que o inventário precisar ser restaurado.
function InventoryService:RegistrarJogador(player: Player)
    self:LiberarJogador(player)
    local list = {}
    connections[player] = list
    table.insert(
        list,
        player.CharacterAdded:Connect(function()
            task.defer(function()
                player:WaitForChild("Backpack")
                self:GarantirArma(player)
                self:ReconciliarCargasSeguras(player)
            end)
        end)
    )
    table.insert(
        list,
        player:GetAttributeChangedSignal("WeaponLevel"):Connect(function()
            self:GarantirArma(player)
        end)
    )
    if player.Character then
        task.defer(function()
            player:WaitForChild("Backpack")
            self:GarantirArma(player)
            self:ReconciliarCargasSeguras(player)
        end)
    end
end

-- Retorna a Tool de arma somente quando ela pertence ao jogador e está atualmente dentro de seu personagem.
function InventoryService:ObterArmaEquipada(jogador: Player): Tool?
    local personagem = jogador.Character
    local registro = armasJogadores[jogador]
    if not personagem or not registro then
        return nil
    end
    local ferramenta = registro.Ferramenta
    if
        ferramenta.Parent == personagem
        and ferramenta:GetAttribute("InventoryOwnerUserId") == jogador.UserId
    then
        return ferramenta
    end
    return nil
end

-- Retorna a definição autoritativa da entidade apenas quando sua Tool correspondente está realmente equipada.
function InventoryService:ObterDefinicaoArmaEquipada(jogador: Player): Types.WeaponDefinition?
    local registro = armasJogadores[jogador]
    if registro and self:ObterArmaEquipada(jogador) == registro.Ferramenta then
        return registro.Definicao
    end
    return nil
end

-- Procura no personagem uma Tool de carga pertencente ao jogador e, opcionalmente, com o nível de segurança solicitado.
function InventoryService:ObterCargaEquipada(player: Player, security: string?): Tool?
    local character = player.Character
    if not character then
        return nil
    end
    for _, child in character:GetChildren() do
        if
            child:IsA("Tool")
            and child:GetAttribute("ItemType") == "Cargo"
            and child:GetAttribute("InventoryOwnerUserId") == player.UserId
            and (security == nil or child:GetAttribute("CargoSecurity") == security)
        then
            return child
        end
    end
    return nil
end

-- Informa se o jogador mantém uma Tool vulnerável registrada e ainda presente no Data Model.
function InventoryService:PossuiCargaVulneravel(player: Player): boolean
    local tool = vulnerableTools[player]
    return tool ~= nil and tool.Parent ~= nil
end

-- Converte uma carga coletada em Tool vulnerável, recusando jogadores que já carregam outra ou não possuem Backpack.
-- Mantém o visual alternando entre mãos e costas conforme a Tool muda de pai.
function InventoryService:EntregarCargaVulneravel(
    player: Player,
    template: Model,
    instanceId: string,
    kind: string,
    displayName: string,
    rarity: string,
    tier: number,
    rewardId: string,
    incomePerSecond: number
): Tool?
    if self:PossuiCargaVulneravel(player) then
        return nil
    end
    local backpack = player:FindFirstChildOfClass("Backpack")
    if not backpack then
        return nil
    end
    local visualTemplate = resolverModeloVisualCarga(template, kind, rarity)
    local tool = criarFerramentaCarga(
        player,
        visualTemplate,
        instanceId,
        "Vulnerable",
        kind,
        displayName,
        rarity,
        tier,
        rewardId,
        incomePerSecond
    )
    tool.Parent = backpack
    vulnerableTools[player] = tool
    tool:GetPropertyChangedSignal("Parent"):Connect(function()
        if vulnerableTools[player] ~= tool then
            return
        end
        if tool.Parent == backpack then
            local reward = TreasureDefinitions.ObterPorId(rewardId)
            criarVisualCostas(
                player,
                visualTemplate,
                if reward then reward.CarryOffset else CFrame.new(0, 0.2, 1.15),
                kind
            )
        else
            destruirVisualCostas(player)
        end
    end)
    local humanoid = if player.Character
        then player.Character:FindFirstChildOfClass("Humanoid")
        else nil
    if humanoid then
        humanoid:EquipTool(tool)
    else
        local reward = TreasureDefinitions.ObterPorId(rewardId)
        criarVisualCostas(
            player,
            visualTemplate,
            if reward then reward.CarryOffset else CFrame.new(0, 0.2, 1.15),
            kind
        )
    end
    return tool
end

-- Desregistra e destrói a Tool vulnerável do jogador, removendo também qualquer cópia visual presa às costas.
function InventoryService:RemoverCargaVulneravel(player: Player)
    local tool = vulnerableTools[player]
    vulnerableTools[player] = nil
    destruirVisualCostas(player)
    if tool then
        tool:Destroy()
    end
end

-- Desconecta observadores e destrói todas as entidades, Tools e visuais mantidos pelo serviço para o jogador.
function InventoryService:LiberarJogador(player: Player)
    local list = connections[player]
    if list then
        for _, connection in list do
            connection:Disconnect()
        end
    end
    connections[player] = nil
    local registro = armasJogadores[player]
    if registro then
        registro.Ferramenta:Destroy()
    end
    armasJogadores[player] = nil
    self:RemoverCargaVulneravel(player)
    local playerTools = securedTools[player]
    if playerTools then
        for _, tool in playerTools do
            tool:Destroy()
        end
    end
    securedTools[player] = nil
end

return InventoryService

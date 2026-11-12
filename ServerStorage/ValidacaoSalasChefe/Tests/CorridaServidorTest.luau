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

-- As cópias não conectam controles nem alteram personagens de jogadores reais.
return function()
	local servicos = script.Parent.Parent.Services:Clone()
	servicos.Parent = game:GetService("ServerStorage")
	local combate = require(servicos.CombatService)
	local recipiente = Instance.new("Folder")
	local personagem = Instance.new("Model")
	personagem.Parent = recipiente
	local humanoide = Instance.new("Humanoid")
	humanoide.Parent = personagem
	local raiz = Instance.new("Part")
	raiz.Name, raiz.Parent = "HumanoidRootPart", personagem
	local ferramenta = Instance.new("Tool")
	ferramenta.Parent = personagem
	local equipado = true
	local jogador = {
		Parent = game:GetService("Players"), Character = personagem,
		GetAttribute = function(_self: any, nome: string) return personagem:GetAttribute(nome) end,
		SetAttribute = function(_self: any, nome: string, valor: any) personagem:SetAttribute(nome, valor) end,
	} :: any
	local function remoto(): RemoteEvent
		local evento = Instance.new("RemoteEvent")
		evento.Parent = recipiente
		return evento
	end
	combate:Inicializar({}, {}, { Soltar = function() return true end }, {
		ObterArmaEquipada = function() return if equipado then ferramenta else nil end,
	}, remoto(), remoto(), remoto())
	local function conferir(velocidade: number, correndo: boolean)
		combate:AtualizarMovimento(jogador)
		assert(math.abs(humanoide.WalkSpeed - velocidade) < 0.0001)
		assert(personagem:GetAttribute("Correndo") == correndo)
	end
	local sucesso, erro = pcall(function()
		personagem:SetAttribute("CombatAction", "Idle")
		combate:DefinirCorrida(jogador, "sim")
		assert(personagem:GetAttribute("CorridaSolicitada") == nil)
		combate:DefinirCorrida(jogador, true)
		conferir(24, true)
		combate:DefinirAtaqueMantido(jogador, true)
		conferir(16, false)
		personagem:SetAttribute("CombatAction", "Attacking")
		combate:DefinirAtaqueMantido(jogador, false)
		conferir(16, false)
		personagem:SetAttribute("CombatAction", "Idle")
		conferir(24, true)
		personagem:SetAttribute("CarryingVulnerableCargo", true)
		personagem:SetAttribute("CargoWeightClass", "Heavy")
		conferir(24 * 0.78, true)
		personagem:SetAttribute("RecoverySlow", true)
		conferir(24 * 0.78 * 0.65, true)
		equipado = false
		combate:DefinirAtaqueMantido(jogador, true)
		assert(personagem:GetAttribute("AtaqueMantido") == false, "Sem arma não pode manter ataque")
		personagem:SetAttribute("Ragdoll", true)
		conferir(0, false)
		combate:DefinirCorrida(jogador, false)
		combate:DefinirCorrida(jogador, true)
		assert(personagem:GetAttribute("CorridaSolicitada") == false)
	end)
	combate:Parar()
	recipiente:Destroy()
	servicos:Destroy()
	assert(sucesso, erro)
end

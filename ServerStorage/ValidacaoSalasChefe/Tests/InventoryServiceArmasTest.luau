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

local ServerStorage = game:GetService("ServerStorage")
local WeaponDefinitions = require(game:GetService("ReplicatedStorage").Shared.Definitions.WeaponDefinitions)

-- Usa cópias dos serviços e um jogador simulado; não altera inventários reais.
return function()
	local recipiente = Instance.new("Folder")
	recipiente.Name, recipiente.Parent = "RUM_TesteInventarioArmas", ServerStorage
	local servicos = Instance.new("Folder")
	servicos.Name, servicos.Parent = "Services", recipiente
	for _, nome in { "InventoryService", "MontagemArmasService" } do
		script.Parent.Parent.Services[nome]:Clone().Parent = servicos
	end
	local inventario = require(servicos.InventoryService)
	local mochila = Instance.new("Backpack")
	mochila.Parent = recipiente
	local personagem = Instance.new("Model")
	personagem.Parent = recipiente
	local nivel = 1
	local jogador = {
		UserId = -12345,
		Character = personagem,
		FindFirstChildOfClass = function(_self: any, classe: string): Instance?
			return if classe == "Backpack" then mochila else nil
		end,
		GetAttribute = function(_self: any, nome: string): number?
			return if nome == "WeaponLevel" then nivel else nil
		end,
	} :: any
	local function obterFerramenta(): Tool
		local ferramenta = mochila:FindFirstChildOfClass("Tool")
		assert(ferramenta, "arma não foi entregue ao Backpack")
		return ferramenta
	end
	local sucesso, erro = pcall(function()
		inventario:GarantirArma(jogador)
		local inicial = obterFerramenta()
		assert(inventario:ObterArmaEquipada(jogador) == nil)
		assert(inventario:ObterDefinicaoArmaEquipada(jogador) == nil)
		inventario:GarantirArma(jogador)
		assert(obterFerramenta() == inicial and #mochila:GetChildren() == 1, "reconciliação deve ser idempotente")
		local duplicada = inicial:Clone()
		duplicada.Parent = mochila
		inventario:GarantirArma(jogador)
		assert(duplicada.Parent == nil and obterFerramenta() == inicial, "cópia excedente deve ser removida")
		inicial.Parent = personagem
		inventario:GarantirArma(jogador)
		assert(inventario:ObterArmaEquipada(jogador) == inicial, "arma equipada não deve ser reconstruída")
		assert(inventario:ObterDefinicaoArmaEquipada(jogador) == WeaponDefinitions.ObterPorNivel(1))
		inicial:SetAttribute("InventoryOwnerUserId", 999)
		assert(inventario:ObterArmaEquipada(jogador) == nil and inventario:ObterDefinicaoArmaEquipada(jogador) == nil)
		inicial:SetAttribute("InventoryOwnerUserId", jogador.UserId)
		nivel = 2
		inventario:GarantirArma(jogador)
		local aprimorada = obterFerramenta()
		assert(inicial.Parent == nil and aprimorada ~= inicial and aprimorada:GetAttribute("WeaponLevel") == 2)
		aprimorada.Parent = nil
		inventario:GarantirArma(jogador)
		local restaurada = obterFerramenta()
		assert(restaurada ~= aprimorada, "ferramenta removida deve ser reconstruída")
		restaurada.Parent = personagem
		assert(inventario:ObterArmaEquipada(jogador) == restaurada)
		inventario:LiberarJogador(jogador)
		assert(restaurada.Parent == nil and inventario:ObterArmaEquipada(jogador) == nil)
		assert(inventario:ObterDefinicaoArmaEquipada(jogador) == nil)
		inventario:LiberarJogador(jogador)
		assert(#mochila:GetChildren() == 0, "limpeza repetida deve ser segura")
	end)
	inventario:LiberarJogador(jogador)
	recipiente:Destroy()
	assert(sucesso, tostring(erro))
end

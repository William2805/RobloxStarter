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

local Regras = require(game:GetService("ReplicatedStorage").Shared.Combat.RegrasDash)
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.ConfiguracaoDash)

return function()
	local mundo = Instance.new("WorldModel")
	mundo.Name = "CenarioIsoladoDash"
	mundo.Parent = game:GetService("ServerStorage")
	local sucesso, erro = pcall(function()
		local quadro, volume = Regras.ObterVolumeColisao(CFrame.new(0, 2, 0))
		local direcao = Vector3.xAxis * Regras.ObterDistancia("Direita")
		assert(mundo:Blockcast(quadro, volume, direcao) == nil)
		local parede = Instance.new("Part")
		parede.Anchored = true
		parede.Size = Vector3.new(1, 8, 8)
		parede.CFrame = CFrame.new(4, 2, 0)
		parede.Parent = mundo
		local contato = mundo:Blockcast(quadro, volume, direcao)
		assert(contato and contato.Instance == parede, "Dash deve detectar parede antes de completar 30 studs")
		assert(Regras.ContatoBloqueiaDash(contato.Normal, 45))
		local distanciaSegura = math.max(0, contato.Distance - Configuracao.MargemColisao)
		assert(distanciaSegura < Regras.ObterDistancia("Direita") and distanciaSegura + volume.X / 2 < 3.5)
	end)
	mundo:Destroy()
	assert(sucesso, erro)
end

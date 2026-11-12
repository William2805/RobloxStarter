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

local congelar = require(script.Parent.Parent.Utils.DeepFreeze)
local tamanhoContato = Vector3.new(4.962646, 5.5, 3.674789)
local deslocamentoContato = CFrame.new(0, 0, -4)
return congelar({
	JanelaAcerto = 0.3,
	PassoVarredura = 0.5,
	PassoAngularVarredura = math.rad(5),
	MaximoSubdivisoesVarredura = 64,
	IntervaloMaximoVarredura = 0.15,
	TempoPreparacao = 0.2,
	Recuperacao = 0.45,
	RecuperacaoFinal = 0.2 + 0.3 + 1.5,
	RecuperacaoFinalErro = 1.5,
	RecuperacaoFinalAcerto = 0.5,
 RespostaGiroRecuperacao = 20,
	TempoReinicioCombo = 1,
	-- M1s cobrem de 0 a 5 studs a frente, preservando largura e altura do frontal.
	TamanhoBasico = Vector3.new(tamanhoContato.X, tamanhoContato.Y, 5),
	DeslocamentoBasico = CFrame.new(0, 0, -2.5),
	TamanhoDash = tamanhoContato,
	DeslocamentoDash = deslocamentoContato,
	-- Guarda secundaria do servidor; a caixa movel continua sendo a deteccao real.
	AlcanceValidacao = 12,
})

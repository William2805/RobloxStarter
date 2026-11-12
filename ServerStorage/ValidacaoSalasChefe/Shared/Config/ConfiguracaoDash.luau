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

return congelar({
	-- Laterais incluem a parada no proprio impulso: cerca de 15,6 studs em piso livre.
	VelocidadeLateral = 55,
	DuracaoLateral = 0.35,
	DuracaoDesaceleracaoLateral = 0.1,
	VelocidadeTraseira = 80,
	VelocidadeFrontal = 75,
	VelocidadeAproximacaoFrontal = 22,
	DuracaoArranqueFrontal = 0.18,
	DuracaoTransicaoFrontal = 0.1,
	DuracaoDesaceleracaoFrontal = 0.16,
	InicioDesaceleracaoFrontal = 0.3,
	InicioContatoFrontal = 0.1,
	ParadaContatoFrontal = 0.16,
	MisturaGolpeFrontal = 0.07,
	DuracaoCurta = 0.25,
	ForcaMaxima = 80000,
	-- Os clipes existentes sao preservados; o impulso usa os tempos do kit.
	DuracaoAnimacaoCurta = 0.5,
	DuracaoAnimacaoFrontal = 14 / 24,
 DuracaoAnimacaoGolpeFrontal = 10 / 24,
	MarcadorGolpe = 5 / 24,
	MarcadorContinuacao = 6 / 24,
	DuracaoFrontal = 0.4,
	DuracaoAtaque = 5 / 24 + 0.12,
	JanelaAcertoFrontal = 0.12,
	TempoAcerto = 0.4,
 TempoContinuacaoFrontal = 0.3,
	RecuperacaoErroFrontal = 0.5,
 JanelaAntecipacao = 0.15,
	IntensidadeImpulsoFrontal = 0.03,
	RecargaCurta = 2,
	RecargaFrontal = 5,
	IntervaloDirecao = 0.05,
	VelocidadeAngular = math.rad(1440),
	RespostaDirecao = math.log(20) / 0.1,
	ToleranciaReplicacao = 0.15,
	-- Margem global para arredondamento e acomodacao fisica, sem renovar por pacote.
	MargemNumericaDeslocamento = 0.08,
	MargemColisao = 0.65,
 AnimacaoGolpeFrontal = "rbxassetid://124261147074909",
	Animacoes = {
		Direita = "rbxassetid://126580736102061",
		Esquerda = "rbxassetid://106448956112989",
		Tras = "rbxassetid://115108371075008",
		Frente = "rbxassetid://132458629044473",
	},
})

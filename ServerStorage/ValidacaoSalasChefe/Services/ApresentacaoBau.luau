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

local ApresentacaoBau = {}

function ApresentacaoBau.RedimensionarVisual(visual: Model)
	local _, tamanho = visual:GetBoundingBox()
	visual:ScaleTo(visual:GetScale() * 2.4 / math.max(tamanho.X, 0.01))
end

function ApresentacaoBau.CentralizarVisual(visual: Model, suporte: BasePart)
	ApresentacaoBau.RedimensionarVisual(visual)
	local quadro = visual:GetBoundingBox()
	visual:PivotTo(suporte.CFrame * CFrame.new(-quadro.Position) * visual:GetPivot())
end

-- O suporte segue o torso animado; assim as duas mãos não deslizam no baú.
function ApresentacaoBau.Preparar(ferramenta: Tool)
	local suporte = ferramenta:FindFirstChild("Handle")
	local visual = ferramenta:FindFirstChild("Visual")
	assert(suporte and suporte:IsA("BasePart"))
	assert(visual and visual:IsA("Model"))
	-- Sem Handle nativo, o Roblox não cria um segundo vínculo na mão direita.
	ferramenta.RequiresHandle = false
	suporte.Name = "SuporteBau"
	local vinculo = Instance.new("Weld")
	vinculo.Name = "ApoioDuasMaos"
	vinculo.C0 = CFrame.new(0, 0.7, -1.52)
	vinculo.Part1 = suporte
	vinculo.Parent = suporte
	local function atualizarApoio()
		local personagem = ferramenta.Parent
		local torso = if personagem and personagem:IsA("Model") and personagem:FindFirstChildOfClass("Humanoid")
			then personagem:FindFirstChild("Torso") else nil
		vinculo.Part0 = nil
		if torso and torso:IsA("BasePart") then
			suporte.CFrame = torso.CFrame * vinculo.C0
			vinculo.Part0 = torso
		end
	end
	ferramenta:GetPropertyChangedSignal("Parent"):Connect(atualizarApoio)
	atualizarApoio()
end

return ApresentacaoBau
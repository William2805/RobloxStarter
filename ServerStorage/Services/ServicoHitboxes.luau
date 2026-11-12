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

local Mundo = game:GetService("Workspace")
local Ciclo = game:GetService("RunService")
local Armazenamento = game:GetService("ReplicatedStorage")
local Diagnostico = require(Armazenamento.Shared.Config.ConfiguracaoDiagnostico)
local RegrasVarredura = require(Armazenamento.Shared.Combat.RegrasVarredura)
local ServicoHitboxes = {}
export type Perfil = {Tamanho: Vector3, Deslocamento: CFrame, Duracao: number, ObterFrente: (() -> Vector3)?}
export type Registro = {Caixa: Part, Encerrar: () -> ()}

function ServicoHitboxes.Iniciar(personagem: Model, perfil: Perfil, estaValido: () -> boolean, aoAlvo: (Model) -> boolean, aoEncerrar: ((boolean) -> ())?): Registro?
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not raiz or not raiz:IsA("BasePart") or not estaValido() then return nil end
	local caixa = Instance.new("Part")
	caixa.Name = "HitboxAtaque"
	caixa.Size = perfil.Tamanho
	caixa.CFrame = raiz.CFrame * perfil.Deslocamento
	caixa.Anchored = false
	caixa.Massless = true
	caixa.CanCollide = false
	caixa.CanTouch = false
	caixa.CanQuery = false
	caixa.CastShadow = false
	caixa.Color = Color3.fromRGB(255, 35, 35)
	caixa.Material = Enum.Material.Neon
	caixa.Transparency = if Ciclo:IsStudio() and Diagnostico.ExibirHitboxes then 0.8 else 1
	local vinculo = Instance.new("Weld")
	vinculo.Name = "VinculoHitbox"
	vinculo.Part0 = raiz
	vinculo.Part1 = caixa
	vinculo.C0 = perfil.Deslocamento
	vinculo.Parent = caixa
	caixa.Parent = personagem
	local parametros = OverlapParams.new()
	parametros.FilterType = Enum.RaycastFilterType.Exclude
	parametros.FilterDescendantsInstances = {personagem}
	local atingidos: {[Model]: boolean} = {}
	local acertou = false
	local encerrado = false
	local conexao: RBXScriptConnection? = nil
	local prazo = os.clock() + perfil.Duracao
	local quadroAnterior: CFrame? = nil
	local consultaAnterior = os.clock()
	local function encerrar()
		if encerrado then return end
		encerrado = true
		if conexao then conexao:Disconnect() end
		caixa:Destroy()
		if aoEncerrar then aoEncerrar(acertou) end
	end
	local function consultar()
		if encerrado then return end
		if not personagem.Parent or not raiz.Parent or not caixa.Parent or not estaValido() or os.clock() >= prazo then encerrar(); return end
		local agora = os.clock()
		local frente = if perfil.ObterFrente then perfil.ObterFrente() else raiz.CFrame.LookVector
		frente = Vector3.new(frente.X, 0, frente.Z)
		if frente.Magnitude < .001 then return end
		local quadroAtual = CFrame.lookAt(raiz.Position, raiz.Position + frente.Unit)
		vinculo.C0 = raiz.CFrame:ToObjectSpace(quadroAtual * perfil.Deslocamento)
		local anterior = quadroAnterior or quadroAtual
		local quantidade = if quadroAnterior then RegrasVarredura.ObterSubdivisoes(anterior, quadroAtual, agora - consultaAnterior) else 0
		quadroAnterior = quadroAtual
		consultaAnterior = agora
		for indice = 1, math.max(1, quantidade) do
			local quadro = if quantidade == 0 then quadroAtual else RegrasVarredura.InterpolarRaiz(anterior, quadroAtual, indice / quantidade)
			local partes = Mundo:GetPartBoundsInBox(quadro * perfil.Deslocamento, perfil.Tamanho, parametros)
			for _, parte in partes do
				local modelo: Instance? = parte.Parent
				while modelo and modelo ~= Mundo and not (modelo:IsA("Model") and modelo:FindFirstChildOfClass("Humanoid")) do modelo = modelo.Parent end
				if modelo and modelo:IsA("Model") and modelo ~= personagem and not atingidos[modelo] then
					atingidos[modelo] = true
					if aoAlvo(modelo) then acertou = true end
					if encerrado or not estaValido() then return end
				end
			end
		end
	end
	conexao = Ciclo.Heartbeat:Connect(consultar)
	task.delay(perfil.Duracao, encerrar)
	consultar()
	return {Caixa = caixa, Encerrar = encerrar}
end

return ServicoHitboxes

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
local Jogadores = game:GetService("Players")
local Ciclo = game:GetService("RunService")
local Desaceleracao = require(game:GetService("ReplicatedStorage").Shared.Combat.DesaceleracaoCombate)
local Controlador = {}
local conexao: RBXScriptConnection? = nil
local anterior: Model? = nil
local recuperando = false

function Controlador.Iniciar()
 if conexao then return end
 conexao = Ciclo.PreSimulation:Connect(function()
  local jogador = Jogadores.LocalPlayer
  local personagem = jogador.Character
  if anterior ~= personagem then
   if anterior then Desaceleracao.Parar(anterior) end
   anterior = personagem; recuperando = false
  end
  if not personagem then return end
  local ativo = jogador:GetAttribute("RecuperandoCombo") == true
   or jogador:GetAttribute("DashEmAtaque") == true or jogador:GetAttribute("RecuperandoAtaque") == true
   or jogador:GetAttribute("Atordoado") == true
  local raiz = personagem:FindFirstChild("HumanoidRootPart")
  if raiz and raiz:FindFirstChild("ImpulsoDash") then return end
  if ativo and not recuperando then Desaceleracao.Iniciar(personagem) end
  if (recuperando and not ativo) or jogador:GetAttribute("Ragdoll") then Desaceleracao.Parar(personagem) end
  recuperando = ativo
 end)
end

function Controlador.Parar()
 if conexao then conexao:Disconnect(); conexao = nil end
 if anterior then Desaceleracao.Parar(anterior) end
 anterior = nil; recuperando = false
end
return Controlador

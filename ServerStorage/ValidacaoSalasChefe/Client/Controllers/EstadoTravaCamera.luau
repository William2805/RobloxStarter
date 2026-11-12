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
-- Estado exclusivamente local; nunca autoriza acoes de combate no servidor.
local Estado = {}
local personagemAtual: Model? = nil

function Estado.DefinirPersonagem(personagem: Model?)
 personagemAtual = personagem
end

function Estado.Prioriza(personagem: Model): boolean
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 return personagemAtual == personagem and humanoide ~= nil and humanoide.Health > 0
  and not humanoide.PlatformStand and not personagem:GetAttribute("Ragdoll")
end

return Estado

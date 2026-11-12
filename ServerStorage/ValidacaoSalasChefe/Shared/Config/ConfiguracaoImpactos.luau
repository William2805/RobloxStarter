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
return table.freeze({
 DuracaoStun = 1,
 DuracaoRagdoll = 3,
 -- O finalizador normal usa o mesmo perfil horizontal do dash lateral.
 ElevacaoNormal = 0,
 AlturaUppercut = 12,
 DuracaoImpulso = 0.1,
 ImpulsoDownslam = -110,
 LimiteHorizontalVertical = 8,
 AberturaBloqueio = 175,
 MultiplicadorBloqueio = 0.5,
})

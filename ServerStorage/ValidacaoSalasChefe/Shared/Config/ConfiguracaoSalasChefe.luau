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
 DuracaoInteracao = 2,
 AlcanceInteracao = 10,
 PrazoRecompensa = 30,
 DistanciaCaverna = 1024,
 MargemArenas = 128,
 DuracaoTransicao = 0.25,
 LimiteCarregamento = 8,
 VelocidadeExpulsao = 80,
 ElevacaoExpulsao = 25,
 DuracaoRagdollExpulsao = 3,
 MalhaNevoa = "rbxassetid://6566064408", -- MeshPart do asset 6566066361 inspecionado.
 TamanhoPorta = Vector3.new(14, 14, 2),
 PeriodoNevoa = 8,
})

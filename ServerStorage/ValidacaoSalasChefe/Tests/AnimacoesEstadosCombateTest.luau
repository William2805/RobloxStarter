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
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)
return function()
 local fontes = game.ServerStorage.AnimacoesFonte.EstadosCombateR6
 local personagem = game.StarterPlayer.StarterCharacter
 local torso = personagem.Torso
 for nome, definicao in Configuracao.Finalizadores do
  assert(math.abs(definicao.Duracao-5/6)<.00001 and definicao.TempoAcerto == .20 and definicao.Recuperacao == 2)
  local sequencia = fontes[nome]
  local marcadores = 0
  for _, quadro in sequencia:GetKeyframes() do
   if nome == "Uppercut" then assert(not quadro:FindFirstChild("Left Leg",true),"Uppercut preserva as pernas da locomocao") end
   for _, marcador in quadro:GetChildren() do
    if marcador:IsA("KeyframeMarker") then
     if marcador.Name == "hit" then assert(math.abs(quadro.Time-.25)<.00001); marcadores += 1
     elseif marcador.Name == "continuar" then assert(math.abs(quadro.Time-.65)<.00001) else error("Marcador inesperado") end
    end
   end
  end
  assert(marcadores == 1)
 end
 for _, quadro in fontes.Atordoado:GetKeyframes() do
  for _, lado in { "Left", "Right" } do
   local pose = quadro:FindFirstChild(lado .. " Arm", true)
   local junta = torso:FindFirstChild(lado .. " Shoulder")
   local relativa = junta.C0 * pose.CFrame * junta.C1:Inverse()
   local ombro = relativa * Vector3.new(0, 1, 0)
   local mao = relativa * Vector3.new(0, -1, 0)
   assert(mao.Y < ombro.Y - 1.8, "Stun deve manter os bracos caidos")
  end
 end
 for _, sequencia in { fontes.Bloqueio, fontes.ReacaoBloqueio } do
 for _, quadro in sequencia:GetKeyframes() do
  for _, lado in { "Left", "Right" } do
   local pose = quadro:FindFirstChild(lado .. " Arm", true)
   local junta = torso:FindFirstChild(lado .. " Shoulder")
   local relativa = junta.C0 * pose.CFrame * junta.C1:Inverse()
   assert(relativa.Position.Z < -.65, "Bracos devem ficar diante do rosto")
   assert(relativa.Position.Y > .8, "Guarda deve cobrir rosto e peito")
   assert(math.abs(relativa.Position.X) < .9, "Bracos devem ficar proximos")
   assert(relativa.UpVector:Dot(Vector3.yAxis) < -.95, "Maos devem apontar para cima")
   local mao=relativa*Vector3.new(0,-1,0)
   local ombro=relativa*Vector3.new(0,1,0)
   assert(mao.Y>ombro.Y+1.8, "Mao deve ficar acima da extremidade superior do braco R6")
  end
 end
 end
end

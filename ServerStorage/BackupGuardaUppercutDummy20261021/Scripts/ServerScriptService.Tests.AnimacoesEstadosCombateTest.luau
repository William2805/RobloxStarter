--!strict
local Configuracao = require(game:GetService("ReplicatedStorage").Shared.Config.AnimacoesJogador)
return function()
 local fontes = game.ServerStorage.AnimacoesFonte.EstadosCombateR6
 local personagem = game.StarterPlayer.StarterCharacter
 local torso = personagem.Torso
 for nome, definicao in Configuracao.Finalizadores do
  assert(definicao.Duracao == 1 and definicao.TempoAcerto == .5)
  local sequencia = fontes[nome]
  local marcadores = 0
  for _, quadro in sequencia:GetKeyframes() do
   assert(not quadro:FindFirstChild("Left Leg", true) and not quadro:FindFirstChild("Right Leg", true), "Finalizador preserva walk")
   for _, marcador in quadro:GetChildren() do
    if marcador:IsA("KeyframeMarker") then
     assert(marcador.Name == "hit" and quadro.Time == .5); marcadores += 1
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
 for _, quadro in fontes.Bloqueio:GetKeyframes() do
  for _, lado in { "Left", "Right" } do
   local pose = quadro:FindFirstChild(lado .. " Arm", true)
   local junta = torso:FindFirstChild(lado .. " Shoulder")
   local relativa = junta.C0 * pose.CFrame * junta.C1:Inverse()
   assert(relativa.Position.Z < -.65, "Bracos devem ficar diante do rosto")
   assert(relativa.Position.Y > .8, "Guarda deve cobrir rosto e peito")
   assert(math.abs(relativa.Position.X) < .9, "Bracos devem ficar proximos")
   assert(relativa.UpVector:Dot(Vector3.yAxis) > .95, "Bracos devem ficar quase verticais")
  end
 end
end

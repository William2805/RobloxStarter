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
return function()
 local servicos = script.Parent.Parent.Services:Clone()
 servicos.Parent = game:GetService("ServerStorage")
 local combate = require(servicos.CombatService)
 local recipiente = Instance.new("Folder")
 local personagem = Instance.new("Model"); personagem.Parent = recipiente
 local humanoide = Instance.new("Humanoid"); humanoide.Parent = personagem
 local raiz = Instance.new("Part"); raiz.Name = "HumanoidRootPart"; raiz.Parent = personagem
 local ferramenta = Instance.new("Tool"); ferramenta.Parent = personagem
 local quedas = 0
 local jogador = {
  Parent = game:GetService("Players"), Character = personagem,
  GetAttribute = function(_eu: any, nome: string) return personagem:GetAttribute(nome) end,
  SetAttribute = function(_eu: any, nome: string, valor: any) personagem:SetAttribute(nome, valor) end,
 } :: any
 local function remoto(): RemoteEvent
  local evento = Instance.new("RemoteEvent"); evento.Parent = recipiente
  return {OnServerEvent = evento.OnServerEvent, FireClient = function() end, FireAllClients = function() end} :: any
 end
 combate:Inicializar({}, {}, { Soltar = function() quedas += 1; return true end }, {
  ObterArmaEquipada = function() return ferramenta end,
  ObterCargaEquipada = function() return nil end,
 }, remoto(), remoto(), remoto())
 local sucesso, erro = pcall(function()
  personagem:SetAttribute("CombatAction", "Idle")
  combate:DefinirCorrida(jogador, true)
  combate:AtualizarMovimento(jogador)
  assert(humanoide.WalkSpeed == 24)
  combate:DefinirBloqueio(jogador, true)
  assert(personagem:GetAttribute("Bloqueando") and humanoide.WalkSpeed == 8)
  assert(humanoide.JumpPower == 0 and humanoide.JumpHeight == 0)
  personagem:SetAttribute("CarryingVulnerableCargo", true)
  personagem:SetAttribute("CargoWeightClass", "Heavy")
  personagem:SetAttribute("RecoverySlow", true)
  combate:AtualizarMovimento(jogador)
  assert(math.abs(humanoide.WalkSpeed - 8 * .78 * .65) < .0001)
  combate:Atordoar(jogador, .08)
  assert(personagem:GetAttribute("Atordoado") and humanoide.WalkSpeed == 0)
  assert(not combate:PodeAgir(jogador))
  task.wait(.04)
  combate:Atordoar(jogador, .15)
  task.wait(.08)
  assert(personagem:GetAttribute("Atordoado"), "Stun renovado nao termina no prazo antigo")
  task.wait(.1)
  assert(not personagem:GetAttribute("Atordoado") and humanoide.WalkSpeed > 0)
  combate:DefinirBloqueio(jogador, true)
  assert(not personagem:GetAttribute("Bloqueando"), "Interrupcao exige soltar F")
  combate:DefinirBloqueio(jogador, false)
  combate:DefinirBloqueio(jogador, true)
  assert(personagem:GetAttribute("Bloqueando"))
  combate:AplicarRagdoll(jogador, Vector3.new(0, 50, 0))
  combate:AplicarRagdoll(jogador, Vector3.new(0, -70, 0))
  assert(quedas == 1 and personagem:GetAttribute("Ragdoll"))
  assert(not personagem:GetAttribute("Atordoado") and not personagem:GetAttribute("Bloqueando"))
  assert(not personagem:GetAttribute("CorridaSolicitada") and humanoide.WalkSpeed == 0)
  assert(not combate:PodeAgir(jogador))
  task.wait(3.1)
  assert(not personagem:GetAttribute("Ragdoll") and not humanoide.PlatformStand)
  assert(personagem:GetAttribute("CombatAction") == "Idle")
  personagem:SetAttribute("CarryingVulnerableCargo", false)
  personagem:SetAttribute("RecoverySlow", false)
  combate:AtualizarMovimento(jogador)
  assert(humanoide.WalkSpeed == 16, "Ragdoll nao acrescenta lentidao apos recuperar")
  combate:AplicarRagdoll(jogador, Vector3.zero)
  assert(quedas == 1, "Carga segura nao deve cair")
 end)
 combate:LiberarJogador(jogador)
 combate:Parar(); recipiente:Destroy(); servicos:Destroy()
 assert(sucesso, erro)
end

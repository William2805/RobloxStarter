--!strict

local Jogadores = game:GetService("Players")
local Armazenamento = game:GetService("ReplicatedStorage")
local Mundo = game:GetService("Workspace")
local Entrada = game:GetService("UserInputService")
local Ataques = require(script.Parent.Parent.Animators.SwordAttackAnimator)
local Esquiva = require(script.Parent.Parent.Animators.DodgeAnimator)
local AnimadorMovimento = require(script.Parent.Parent.Animators.AnimadorMovimento)
local EstadoEntrada = require(script.Parent.EstadoEntradaCombate)
local RepetidorAtaques = require(script.Parent.RepetidorAtaques)
local Armas = require(Armazenamento.Shared.Definitions.WeaponDefinitions)
local remotos = Armazenamento:WaitForChild("Remotes")
local pedirAtaque = remotos:WaitForChild("RequestAttack") :: RemoteEvent
local pedirAcao = remotos:WaitForChild("RequestAbility") :: RemoteEvent
local WeaponController = {}
local iniciado = false
local conexoes: { RBXScriptConnection } = {}
local conexoesPersonagem: { RBXScriptConnection } = {}
local ferramentas: { [Tool]: { RBXScriptConnection } } = {}
local repetidor: RepetidorAtaques.Repetidor

type ManipuladorNotificacao = (dados: { [string]: any }) -> ()

local function obterDirecaoMira(): Vector3
 local camera = Mundo.CurrentCamera
 return if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
end

local function obterDefinicao(ferramenta: Tool): any
 local identificador = ferramenta:GetAttribute("WeaponId")
 return (if typeof(identificador) == "string" then Armas.ObterPorId(identificador) else nil)
  or Armas.ObterPorNivel(tonumber(ferramenta:GetAttribute("WeaponLevel")) or 1)
end

local function encerrarRepeticao()
 repetidor:Parar()
end

local function tentarGolpe(ferramenta: Tool): boolean
 local jogador = Jogadores.LocalPlayer
 local personagem = jogador.Character
 local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
 if ferramenta.Parent ~= personagem or not humanoide or humanoide.Health <= 0
  or jogador:GetAttribute("Ragdoll") or jogador:GetAttribute("Atordoado") or jogador:GetAttribute("Bloqueando") or Entrada:GetFocusedTextBox() or Ataques.EstaOcupado() then return false end
 local acao = jogador:GetAttribute("CombatAction")
 local permitido = (acao == "Idle" and not Esquiva.EstaOcupado())
  or (acao == "Dodging" and Esquiva.PermiteAtaque())
 if not permitido then return false end
 local definicao = obterDefinicao(ferramenta)
 if definicao and Ataques.Reproduzir(personagem, definicao) then
  pedirAtaque:FireServer(obterDirecaoMira())
  return true
 end
 return false
end

repetidor = RepetidorAtaques.novo({
 EstaValido = function(ferramenta: Tool): boolean
  local jogador = Jogadores.LocalPlayer
  local humanoide = if jogador.Character then jogador.Character:FindFirstChildOfClass("Humanoid") else nil
  return iniciado and ferramenta.Parent == jogador.Character and humanoide ~= nil and humanoide.Health > 0
   and not jogador:GetAttribute("Ragdoll") and not jogador:GetAttribute("Atordoado") and not jogador:GetAttribute("Bloqueando") and Entrada:GetFocusedTextBox() == nil
 end,
 TentarGolpe = tentarGolpe,
 AoMudar = function(mantido: boolean)
  EstadoEntrada.DefinirAtaqueMantido(mantido)
  pedirAcao:FireServer("DefinirAtaqueMantido", mantido)
 end,
})

local function desconectarFerramenta(ferramenta: Tool)
 if repetidor:ObterFerramenta() == ferramenta then encerrarRepeticao() end
 local lista = ferramentas[ferramenta]
 if lista then
  for _, conexao in lista do conexao:Disconnect() end
  ferramentas[ferramenta] = nil
 end
end

local function conectarFerramenta(objeto: Instance)
 if not objeto:IsA("Tool") or objeto:GetAttribute("ItemType") ~= "Weapon" or ferramentas[objeto] then return end
 local ferramenta = objeto
 ferramentas[ferramenta] = {
  ferramenta.Activated:Connect(function() repetidor:Iniciar(ferramenta) end),
  ferramenta.Deactivated:Connect(function()
   if repetidor:ObterFerramenta() == ferramenta then encerrarRepeticao() end
  end),
  ferramenta.Unequipped:Connect(function()
   if repetidor:ObterFerramenta() == ferramenta then encerrarRepeticao() end
   Ataques.Parar()
  end),
  ferramenta.Destroying:Connect(function() desconectarFerramenta(ferramenta) end),
  ferramenta.AncestryChanged:Connect(function()
   local jogador = Jogadores.LocalPlayer
   if repetidor:ObterFerramenta() == ferramenta and ferramenta.Parent ~= jogador.Character then encerrarRepeticao() end
   local mochila = jogador:FindFirstChildOfClass("Backpack")
   if ferramenta.Parent ~= jogador.Character and ferramenta.Parent ~= mochila then desconectarFerramenta(ferramenta) end
  end),
 }
end

local function observarPersonagem(personagem: Model)
 encerrarRepeticao()
 Ataques.Parar()
 for _, conexao in conexoesPersonagem do conexao:Disconnect() end
 table.clear(conexoesPersonagem)
 task.spawn(AnimadorMovimento.Iniciar, personagem)
 for _, objeto in personagem:GetChildren() do conectarFerramenta(objeto) end
 table.insert(conexoesPersonagem, personagem.ChildAdded:Connect(conectarFerramenta))
 local humanoide = personagem:FindFirstChildOfClass("Humanoid")
 if humanoide then table.insert(conexoesPersonagem, humanoide.Died:Connect(encerrarRepeticao)) end
end

function WeaponController.Iniciar(_notificacao: ManipuladorNotificacao)
 if iniciado then return end
 iniciado = true
 local jogador = Jogadores.LocalPlayer
 local mochila = jogador:WaitForChild("Backpack")
 for _, objeto in mochila:GetChildren() do conectarFerramenta(objeto) end
 table.insert(conexoes, mochila.ChildAdded:Connect(conectarFerramenta))
 table.insert(conexoes, jogador.CharacterAdded:Connect(observarPersonagem))
 table.insert(conexoes, jogador.CharacterRemoving:Connect(function()
  encerrarRepeticao()
  Ataques.Parar()
  AnimadorMovimento.Parar()
 end))
 table.insert(conexoes, Entrada.WindowFocusReleased:Connect(encerrarRepeticao))
 table.insert(conexoes, Entrada.TextBoxFocused:Connect(encerrarRepeticao))
 for _, atributo in { "Ragdoll", "Atordoado", "Bloqueando" } do
  table.insert(conexoes, jogador:GetAttributeChangedSignal(atributo):Connect(function()
   if jogador:GetAttribute(atributo) then encerrarRepeticao(); Ataques.Parar() end
  end))
 end
 if jogador.Character then observarPersonagem(jogador.Character) end
end

function WeaponController.Parar()
 if not iniciado then return end
 iniciado = false
 encerrarRepeticao()
 for _, conexao in conexoes do conexao:Disconnect() end
 for _, conexao in conexoesPersonagem do conexao:Disconnect() end
 table.clear(conexoes)
 table.clear(conexoesPersonagem)
 local lista = {}
 for ferramenta in ferramentas do table.insert(lista, ferramenta) end
 for _, ferramenta in lista do desconectarFerramenta(ferramenta) end
 Ataques.Parar()
 AnimadorMovimento.Parar()
end

return WeaponController

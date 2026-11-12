--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
require(script.Parent.Controllers.ControladorCicloAmbiente).Iniciar()
require(script.Parent.Controllers.ControladorVentoExterior).Iniciar()
require(script.Parent.Controllers.ControladorGramaArticulada).Iniciar()

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local HudController = require(script.Parent.UI.HudController)
local WeaponController = require(script.Parent.Controllers.WeaponController)
local DodgeController = require(script.Parent.Controllers.DodgeController)
local ControladorCorrida = require(script.Parent.Controllers.ControladorCorrida)
local CaveAmbienceController = require(script.Parent.Controllers.CaveAmbienceController)

require(script.Parent.Controllers.PreparadorAnimacoes).Iniciar()
HudController.Iniciar(player)
require(script.Parent.UI.PainelAprendizadoElemental).Iniciar()
notifyRemote.OnClientEvent:Connect(HudController.ExibirNotificacao)
WeaponController.Iniciar(HudController.ExibirNotificacao)
require(script.Parent.Controllers.ControladorHabilidadesEspadas).Iniciar()
DodgeController.Iniciar()
require(script.Parent.Controllers.ControladorInerciaCombate).Iniciar()
ControladorCorrida.Iniciar()
require(script.Parent.Controllers.ControladorTravaCamera).Iniciar()
require(script.Parent.Controllers.ControladorColisaoCamera).Iniciar()
require(script.Parent.Controllers.ControladorEstadosCombate).Iniciar()
require(script.Parent.Controllers.ControladorEfeitosCombate).Iniciar()
require(script.Parent.Controllers.ControladorElemental).Iniciar()
require(script.Parent.Controllers.ControladorSalasChefe).Iniciar()
CaveAmbienceController.Iniciar()

pcall(function()
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
    StarterGui:SetCore("ResetButtonCallback", true)
end)

print("[RUM] Cliente inicializado")

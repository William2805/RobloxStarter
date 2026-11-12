--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local HudController = require(script.Parent.UI.HudController)
local WeaponController = require(script.Parent.Controllers.WeaponController)
local DodgeController = require(script.Parent.Controllers.DodgeController)
local ControladorCorrida = require(script.Parent.Controllers.ControladorCorrida)
local CaveAmbienceController = require(script.Parent.Controllers.CaveAmbienceController)

HudController.Iniciar(player)
notifyRemote.OnClientEvent:Connect(HudController.ExibirNotificacao)
WeaponController.Iniciar(HudController.ExibirNotificacao)
DodgeController.Iniciar()
ControladorCorrida.Iniciar()
require(script.Parent.Controllers.ControladorEstadosCombate).Iniciar()
CaveAmbienceController.Iniciar()

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
	StarterGui:SetCore("ResetButtonCallback", true)
end)

print("[RUM] Cliente inicializado")

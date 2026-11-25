--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Controllers = script.Parent.Controllers
local UI = script.Parent.UI

local ControladorCicloAmbiente = require(Controllers.ControladorCicloAmbiente)
local ControladorVentoExterior = require(Controllers.ControladorVentoExterior)
local ControladorGramaArticulada = require(Controllers.ControladorGramaArticulada)
local BorraoMovimentoEspada = require(Controllers.BorraoMovimentoEspada)
local PreparadorAnimacoes = require(Controllers.PreparadorAnimacoes)
local HudController = require(UI.HudController)
local PainelAprendizadoElemental = require(UI.PainelAprendizadoElemental)
local WeaponController = require(Controllers.WeaponController)
local ControladorHabilidadesEspadas = require(Controllers.ControladorHabilidadesEspadas)
local DodgeController = require(Controllers.DodgeController)
local ControladorInerciaCombate = require(Controllers.ControladorInerciaCombate)
local ControladorCorrida = require(Controllers.ControladorCorrida)
local ControladorTravaCamera = require(Controllers.ControladorTravaCamera)
local ControladorColisaoCamera = require(Controllers.ControladorColisaoCamera)
local ControladorEstadosCombate = require(Controllers.ControladorEstadosCombate)
local ControladorEfeitosCombate = require(Controllers.ControladorEfeitosCombate)
local ControladorElemental = require(Controllers.ControladorElemental)
local ControladorSalasChefe = require(Controllers.ControladorSalasChefe)
local CaveAmbienceController = require(Controllers.CaveAmbienceController)

local player = Players.LocalPlayer

-- Controladores de ambiente nao usam Remotes: iniciam antes da espera.
local semRemotes: { { nome: string, iniciar: () -> () } } = {
    { nome = "CicloAmbiente", iniciar = ControladorCicloAmbiente.Iniciar },
    { nome = "VentoExterior", iniciar = ControladorVentoExterior.Iniciar },
    { nome = "GramaArticulada", iniciar = ControladorGramaArticulada.Iniciar },
    { nome = "BorraoMovimentoEspada", iniciar = BorraoMovimentoEspada.Iniciar },
}

local function iniciarLista(lista: { { nome: string, iniciar: () -> () } })
    for _, item in lista do
        local sucesso, erro = pcall(item.iniciar)
        if not sucesso then
            warn(string.format("[RUM] Falha ao iniciar %s: %s", item.nome, tostring(erro)))
        end
    end
end

iniciarLista(semRemotes)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent

local comRemotes: { { nome: string, iniciar: () -> () } } = {
    { nome = "PreparadorAnimacoes", iniciar = PreparadorAnimacoes.Iniciar },
    {
        nome = "HudController",
        iniciar = function()
            HudController.Iniciar(player)
        end,
    },
    {
        nome = "PainelAprendizadoElemental",
        iniciar = function()
            PainelAprendizadoElemental.Iniciar()
        end,
    },
    {
        nome = "Notificacoes",
        iniciar = function()
            notifyRemote.OnClientEvent:Connect(HudController.ExibirNotificacao)
        end,
    },
    {
        nome = "WeaponController",
        iniciar = function()
            WeaponController.Iniciar(HudController.ExibirNotificacao)
        end,
    },
    { nome = "HabilidadesEspadas", iniciar = ControladorHabilidadesEspadas.Iniciar },
    { nome = "DodgeController", iniciar = DodgeController.Iniciar },
    { nome = "InerciaCombate", iniciar = ControladorInerciaCombate.Iniciar },
    { nome = "Corrida", iniciar = ControladorCorrida.Iniciar },
    { nome = "TravaCamera", iniciar = ControladorTravaCamera.Iniciar },
    { nome = "ColisaoCamera", iniciar = ControladorColisaoCamera.Iniciar },
    { nome = "EstadosCombate", iniciar = ControladorEstadosCombate.Iniciar },
    { nome = "EfeitosCombate", iniciar = ControladorEfeitosCombate.Iniciar },
    { nome = "Elemental", iniciar = ControladorElemental.Iniciar },
    { nome = "SalasChefe", iniciar = ControladorSalasChefe.Iniciar },
    { nome = "CaveAmbience", iniciar = CaveAmbienceController.Iniciar },
}

iniciarLista(comRemotes)

pcall(function()
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
    StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
    StarterGui:SetCore("ResetButtonCallback", true)
end)

print("[RUM] Cliente inicializado")

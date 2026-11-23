--!strict

local armazenamento = game:GetService("ReplicatedStorage")
local execucao = game:GetService("RunService")
local conteudo = game:GetService("ContentProvider")
local etiquetas = game:GetService("CollectionService")

local configuracao = require(armazenamento.Shared.Config.ConfiguracaoAmbiente)
local iluminacao = require(armazenamento.Shared.Ambiente.IluminacaoExterior)

local ControladorCicloAmbiente = {}
local iniciado = false
local conexoes: { RBXScriptConnection } = {}

function ControladorCicloAmbiente.Parar()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    iniciado = false
end

function ControladorCicloAmbiente.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local luzes: { [PointLight]: boolean } = {}

    local function registrarLuz(objeto: Instance)
        if objeto:IsA("PointLight") then
            luzes[objeto] = true
        end
    end
    for _, objeto in etiquetas:GetTagged("LuzCristalExterior") do
        registrarLuz(objeto)
    end
    table.insert(
        conexoes,
        etiquetas:GetInstanceAddedSignal("LuzCristalExterior"):Connect(registrarLuz)
    )
    table.insert(
        conexoes,
        etiquetas:GetInstanceRemovedSignal("LuzCristalExterior"):Connect(function(objeto)
            luzes[objeto :: PointLight] = nil
        end)
    )
    task.spawn(function()
        local imagens = {}
        for _, ceu in { configuracao.CeuDiurno, configuracao.CeuNoturno } do
            for _, imagem in ceu do
                table.insert(imagens, imagem)
            end
        end
        local sucesso, mensagem = pcall(function()
            conteudo:PreloadAsync(imagens)
        end)
        if not sucesso then
            warn("[Ambiente] Falha ao antecipar imagens do ceu:", mensagem)
        end
    end)
    local acumulado = 0
    local intervaloLuzes = 0
    table.insert(conexoes, execucao.Heartbeat:Connect(function(intervalo)
        acumulado += intervalo
        intervaloLuzes += intervalo
        if acumulado < 1 / 30 then
            return
        end
        acumulado = 0
        local inicio = workspace:GetAttribute("InicioCicloAmbiente")
        if typeof(inicio) ~= "number" then
            return
        end
        local hora = iluminacao.CalcularHora(
            workspace:GetServerTimeNow(),
            inicio,
            configuracao.DuracaoCicloSegundos
        )
        iluminacao.AplicarHora(hora)
        if intervaloLuzes >= 0.25 then
            intervaloLuzes = 0
            local intensidade = 0.16 + 0.84 * iluminacao.ObterIntensidadeNoturna(hora)
            for luz in luzes do
                luz.Brightness = (tonumber(luz:GetAttribute("IntensidadeNoturna")) or 0.85)
                    * intensidade
            end
        end
    end))
end

return ControladorCicloAmbiente

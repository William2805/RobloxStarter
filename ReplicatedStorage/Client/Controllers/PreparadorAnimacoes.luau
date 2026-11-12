--!strict

local Jogadores = game:GetService("Players")
local Conteudo = game:GetService("ContentProvider")
local Armazenamento = game:GetService("ReplicatedStorage")

local Configuracao = require(Armazenamento.Shared.Config.AnimacoesJogador)
local Inventario = require(Armazenamento.Shared.Config.ConfiguracaoInventario)
local Habilidades = require(Armazenamento.Shared.Config.ConfiguracaoHabilidadesEspadas)
local Dash = require(Armazenamento.Shared.Config.ConfiguracaoDash)
local Cache = require(Armazenamento.Shared.Utils.CacheAnimacoes)

local Preparador = {}
local personagemAtual: Model? = nil
local pronto = false
local geracao = 0
local iniciado = false
local painel: ScreenGui
local mensagem: TextLabel
local tentarNovamente: TextButton

function Preparador.ObterCatalogo(): { [string]: string }
    local catalogo: { [string]: string } = {}
    for _, grupo in
        {
            Configuracao.Movimento,
            Configuracao.Ataques,
            Configuracao.Finalizadores,
            Configuracao.EstadosCombate,
        }
    do
        for nome, definicao in grupo do
            catalogo[definicao.Id] = definicao.Nome or tostring(nome)
        end
    end
    for nome, identificador in Dash.Animacoes do
        catalogo[identificador] = "Dash_" .. nome
    end
    catalogo[Dash.AnimacaoGolpeFrontal] = "Dash_Golpe"
    for nome, identificador in Inventario.Animacoes do
        catalogo[identificador] = "Inventario_" .. nome
    end
    for nome, identificador in Habilidades.Animacoes do
        catalogo[identificador] = "Habilidade_" .. nome
    end
    return catalogo
end

function Preparador.EstaPronto(personagem: Model?): boolean
    return pronto and personagem ~= nil and personagem == personagemAtual
end

function Preparador.Preparar(personagem: Model)
    if personagemAtual == personagem and not pronto then
        local humanoide = personagem:FindFirstChildOfClass("Humanoid")
        local animador = humanoide and humanoide:FindFirstChildOfClass("Animator")
        if animador then
            Cache.Liberar(animador)
        end
    end
    geracao += 1
    local tentativa = geracao
    local catalogo = Preparador.ObterCatalogo()
    local falhas: { [string]: string } = {}
    local trilhas: { [string]: AnimationTrack } = {}
    personagemAtual = personagem
    pronto = false
    painel.Enabled = true
    mensagem.Text = "Preparando animações…"
    tentarNovamente.Visible = false

    local function vigente(): boolean
        return tentativa == geracao and personagemAtual == personagem and personagem.Parent ~= nil
    end

    local function falhar(motivo: string)
        if not vigente() then
            return
        end
        geracao += 1 -- Invalida inclusive um PreloadAsync que retornar depois do prazo.
        mensagem.Text = "Não foi possível preparar as animações. Tente novamente."
        tentarNovamente.Visible = true
        local pendentes = {}
        for identificador, nome in catalogo do
            local trilha = trilhas[identificador]
            if not trilha or trilha.Length <= 0 then
                table.insert(
                    pendentes,
                    nome
                        .. " ("
                        .. identificador
                        .. ", "
                        .. (falhas[identificador] or "aguardando trilha")
                        .. ")"
                )
            end
        end
        table.sort(pendentes)
        painel:SetAttribute("QuantidadeAnimacoesPendentes", #pendentes)
        warn(
            "[RUM] Preparação de animações: "
                .. motivo
                .. "; pendentes: "
                .. table.concat(pendentes, ", ")
        )
    end
    task.delay(15, function()
        falhar("Prazo de 15 segundos excedido")
    end)
    task.spawn(function()
        local objetos: { Animation } = {}
        local sucesso, erro = pcall(function()
            local humanoide = personagem:WaitForChild("Humanoid", 10)
            assert(humanoide and humanoide:IsA("Humanoid"), "Humanoid indisponível")
            local animador = humanoide:WaitForChild("Animator", 10)
            assert(animador and animador:IsA("Animator"), "Animator indisponível")
            if not vigente() then
                return
            end
            for identificador, nome in catalogo do
                local animacao = Instance.new("Animation")
                animacao.Name = nome
                animacao.AnimationId = identificador
                table.insert(objetos, animacao)
            end
            Conteudo:PreloadAsync(objetos, function(identificador, estado)
                if not vigente() then
                    return
                end
                if estado ~= Enum.AssetFetchStatus.Success then
                    falhas[identificador] = estado.Name
                end
            end)
            if not vigente() then
                return
            end
            -- A trilha carregada e a verificacao final. Uma falha transitoria do preload
            -- nao deve invalidar uma animacao que o Animator ja conseguiu carregar.
            for identificador, nome in catalogo do
                trilhas[identificador] = Cache.Obter(animador, identificador, nome)
            end
            while vigente() do
                local completas = true
                for _, trilha in trilhas do
                    if trilha.Length <= 0 then
                        completas = false
                        break
                    end
                end
                if completas then
                    pronto = true
                    geracao += 1
                    painel.Enabled = false
                    painel:SetAttribute("QuantidadeAnimacoesPendentes", 0)
                    return
                end
                task.wait(0.05)
            end
        end)
        for _, objeto in objetos do
            objeto:Destroy()
        end
        if not sucesso then
            falhar(tostring(erro))
        end
    end)
end

function Preparador.Iniciar()
    if iniciado then
        return
    end
    iniciado = true
    local jogador = Jogadores.LocalPlayer
    painel = Instance.new("ScreenGui")
    painel.Name = "PreparacaoAnimacoes"
    painel.ResetOnSpawn = false
    painel.DisplayOrder = 20
    painel.Enabled = false
    mensagem = Instance.new("TextLabel")
    mensagem.Size = UDim2.fromOffset(420, 60)
    mensagem.Position = UDim2.new(0.5, -210, 0.15, 0)
    mensagem.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    mensagem.TextColor3 = Color3.new(1, 1, 1)
    mensagem.TextWrapped = true
    mensagem.TextSize = 18
    mensagem.Parent = painel
    tentarNovamente = Instance.new("TextButton")
    tentarNovamente.Size = UDim2.fromOffset(200, 36)
    tentarNovamente.Position = UDim2.new(0.5, -100, 0.15, 64)
    tentarNovamente.Text = "Tentar novamente"
    tentarNovamente.TextSize = 18
    tentarNovamente.Parent = painel
    tentarNovamente.Activated:Connect(function()
        if personagemAtual then
            Preparador.Preparar(personagemAtual)
        end
    end)
    painel.Parent = jogador:WaitForChild("PlayerGui")
    jogador.CharacterAdded:Connect(Preparador.Preparar)
    jogador.CharacterRemoving:Connect(function(personagem)
        geracao += 1
        pronto = false
        personagemAtual = nil
        painel.Enabled = false
        local humanoide = personagem:FindFirstChildOfClass("Humanoid")
        local animador = humanoide and humanoide:FindFirstChildOfClass("Animator")
        if animador then
            task.defer(Cache.Liberar, animador)
        end
    end)
    if jogador.Character then
        Preparador.Preparar(jogador.Character)
    end
end

return Preparador

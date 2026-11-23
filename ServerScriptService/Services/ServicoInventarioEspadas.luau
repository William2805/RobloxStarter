--!strict

local Servico = {}
local Armazenamento = game:GetService("ReplicatedStorage")
local Apresentacao = require(script.Parent.ServicoApresentacaoInventario)
local Cooldown = require(Armazenamento.Shared.Utils.Cooldown)
local LimitesRemotes = require(Armazenamento.Shared.Config.LimitesRemotes)
local dados: any
local inventario: any
local combate: any
local remoto: RemoteEvent
local conexao: RBXScriptConnection?
local ultimasSolicitacoes: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local conexoes: { [Player]: RBXScriptConnection } = {}

function Servico.Enviar(jogador: Player)
    if not dados:ObterPerfil(jogador) then
        return
    end
    remoto:FireClient(
        jogador,
        "Colecao",
        dados:ObterEspadas(jogador),
        jogador:GetAttribute("WeaponLevel")
    )
end

function Servico.TentarEquipar(jogador: Player, identificador: any): boolean
    if
        typeof(identificador) ~= "string"
        or #identificador > 64
        or not combate:PodeTrocarArma(jogador)
    then
        return false
    end
    if not dados:SelecionarEspada(jogador, identificador) then
        return false
    end
    inventario:GarantirArma(jogador)
    local mochila = jogador:FindFirstChildOfClass("Backpack")
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    if mochila and humanoide and not jogador:GetAttribute("InventarioAberto") then
        for _, objeto in mochila:GetChildren() do
            if objeto:IsA("Tool") and objeto:GetAttribute("WeaponId") == identificador then
                humanoide:EquipTool(objeto)
                break
            end
        end
    end
    Servico.Enviar(jogador)
    return true
end

function Servico.RegistrarJogador(jogador: Player)
    Apresentacao.RegistrarJogador(jogador)
    if conexoes[jogador] then
        conexoes[jogador]:Disconnect()
    end
    conexoes[jogador] = jogador:GetAttributeChangedSignal("WorkshopLevel"):Connect(function()
        Servico.Enviar(jogador)
    end)
    Servico.Enviar(jogador)
end

function Servico.LiberarJogador(jogador: Player)
    Apresentacao.LiberarJogador(jogador)
    if conexoes[jogador] then
        conexoes[jogador]:Disconnect()
        conexoes[jogador] = nil
    end
    ultimasSolicitacoes[jogador] = nil
end

function Servico.Inicializar(
    servicoDados: any,
    servicoInventario: any,
    servicoCombate: any,
    evento: RemoteEvent
)
    dados, inventario, combate, remoto = servicoDados, servicoInventario, servicoCombate, evento
    Apresentacao.Inicializar(servicoCombate, servicoDados, evento)
    local previas = Armazenamento:FindFirstChild("PreviasEspadas")
    if not previas then
        previas = Instance.new("Folder")
        previas.Name = "PreviasEspadas"
        previas.Parent = Armazenamento
    end
    local modelos = game:GetService("ServerStorage").Content.Props.Equipment
    for _, definicao in require(Armazenamento.Shared.Definitions.WeaponDefinitions).ObterTodos() do
        local modelo = modelos:FindFirstChild(definicao.TemplateName)
        if modelo and not previas:FindFirstChild(definicao.Id) then
            local copia = modelo:Clone()
            copia.Name = definicao.Id
            for _, objeto in copia:GetDescendants() do
                if objeto:IsA("LuaSourceContainer") then
                    objeto:Destroy()
                elseif objeto:IsA("BasePart") then
                    objeto.Anchored = true
                    objeto.CanCollide = false
                    objeto.CanTouch = false
                    objeto.CanQuery = false
                end
            end
            copia.Parent = previas
        end
    end
    if conexao then
        conexao:Disconnect()
    end
    conexao = remoto.OnServerEvent:Connect(
        function(jogador: Player, acao: any, identificador: any, versao: any)
            if typeof(acao) ~= "string" then
                return
            end
            local agora = os.clock()
            -- Fechar nunca é descartado: perder esse pedido deixaria o inventário preso aberto no servidor.
            if
                acao ~= "FecharInventario"
                and not Cooldown.estaDisponivel(
                    ultimasSolicitacoes[jogador],
                    agora,
                    LimitesRemotes.EstadoInventario
                )
            then
                return
            end
            if acao ~= "FecharInventario" then
                ultimasSolicitacoes[jogador] = agora
            end
            if Apresentacao.Processar(jogador, acao, identificador, versao) then
                return
            end
            if acao == "Solicitar" then
                Servico.Enviar(jogador)
            elseif acao == "Equipar" then
                if
                    typeof(identificador) ~= "string"
                    or #identificador > 64
                    or not Apresentacao.SessaoValida(jogador, versao)
                then
                    return
                end
                if not Servico.TentarEquipar(jogador, identificador) then
                    remoto:FireClient(
                        jogador,
                        "Recusado",
                        "Não é possível equipar esta espada agora."
                    )
                end
            end
        end
    )
end

return Servico

--!strict

local Armazenamento = game:GetService("ReplicatedStorage")
local Ciclo = game:GetService("RunService")
local Configuracao = require(Armazenamento.Shared.Config.ConfiguracaoInventario)
local Regras = require(Armazenamento.Shared.Combat.RegrasInventario)
local Visual = require(script.Parent.VisualInventario)

local Servico = {}
local sessoes: { [Player]: any } = {}
local versoes: { [Player]: number } = {}
local observacoes: { [Player]: { RBXScriptConnection } } = {}
local ultimasAberturas: { [Player]: number } = {}
local combate: any
local dados: any
local remoto: RemoteEvent

local function equiparArmaAtual(jogador: Player, humanoide: Humanoid)
    local mochila = jogador:FindFirstChildOfClass("Backpack")
    if not mochila or humanoide.Health <= 0 then
        return
    end
    for _, ferramenta in mochila:GetChildren() do
        if
            ferramenta:IsA("Tool")
            and ferramenta:GetAttribute("ItemType") == "Weapon"
            and ferramenta:GetAttribute("WeaponLevel") == jogador:GetAttribute("WeaponLevel")
        then
            humanoide:EquipTool(ferramenta)
            return
        end
    end
end

function Servico.Encerrar(jogador: Player, imediato: boolean)
    local sessao = sessoes[jogador]
    if not sessao or (sessao.Fechando and not imediato) then
        return
    end
    sessao.Fechando = true
    remoto:FireClient(jogador, "FecharInventario", sessao.Versao, imediato)

    local function concluir()
        if sessoes[jogador] ~= sessao then
            return
        end
        sessoes[jogador] = nil
        Visual.Destruir(sessao.Visual)
        jogador:SetAttribute("InventarioAberto", false)
        if sessao.Humanoide.Parent and sessao.Humanoide.Health > 0 then
            if not jogador:GetAttribute("Ragdoll") and not jogador:GetAttribute("Atordoado") then
                sessao.Humanoide.AutoRotate = sessao.RotacaoAnterior
            end
            combate:AtualizarMovimento(jogador)
            if not sessao.Humanoide.PlatformStand then
                equiparArmaAtual(jogador, sessao.Humanoide)
            end
        end
        remoto:FireClient(jogador, "InventarioEncerrado", sessao.Versao, imediato)
    end

    if imediato then
        concluir()
    else
        if sessao.Visual.Espada then
            sessao.Visual.Espada:Destroy()
            sessao.Visual.Espada = nil
        end
        local sucesso = pcall(Visual.Reproduzir, sessao.Visual, "GuardarMochila", false)
        if sucesso then
            task.delay(Configuracao.DuracaoFechamento, concluir)
        else
            concluir()
        end
    end
end

local function abrir(jogador: Player)
    local agora = workspace:GetServerTimeNow()
    if sessoes[jogador] or agora - (ultimasAberturas[jogador] or -math.huge) < 0.5 then
        return
    end
    ultimasAberturas[jogador] = agora

    local personagem = jogador.Character
    local humanoide = personagem and personagem:FindFirstChildOfClass("Humanoid")
    local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
    local disponivelEm = tonumber(jogador:GetAttribute("InventarioDisponivelEm")) or 0
    local restante = Regras.TempoRestante(agora, disponivelEm)
    local permitido = humanoide
        and raiz
        and Regras.PodeAbrir({
            Vivo = humanoide.Health > 0,
            NoChao = humanoide.FloorMaterial ~= Enum.Material.Air,
            Acao = jogador:GetAttribute("CombatAction") or "Idle",
            Impedido = humanoide.Sit
                or humanoide.PlatformStand
                or jogador:GetAttribute("Ragdoll")
                or jogador:GetAttribute("Atordoado")
                or jogador:GetAttribute("AgarradoElemental")
                or jogador:GetAttribute("RecuperandoAtaque")
                or jogador:GetAttribute("RecuperandoCombo"),
            Carregando = jogador:GetAttribute("CarryingVulnerableCargo") == true,
            Agora = agora,
            DisponivelEm = disponivelEm,
        })
    if not permitido then
        remoto:FireClient(
            jogador,
            "AberturaRecusada",
            if restante > 0
                then string.format("Aguarde %ds sem combater para abrir a mochila.", restante)
                else "Não é possível abrir a mochila agora."
        )
        return
    end

    local visual: any
    local sucesso, erro = pcall(function()
        visual = Visual.Criar(personagem :: Model)
        Visual.Reproduzir(visual, "AbrirMochila", false)
    end)
    if not sucesso then
        if visual then
            Visual.Destruir(visual)
        end
        warn("[Inventário] Falha de apresentação: " .. tostring(erro))
        remoto:FireClient(jogador, "AberturaRecusada", "A mochila ainda não está disponível.")
        return
    end

    versoes[jogador] = (versoes[jogador] or 0) + 1
    local sessao = {
        Versao = versoes[jogador],
        Visual = visual,
        Humanoide = humanoide :: Humanoid,
        Personagem = personagem,
        Raiz = raiz :: BasePart,
        Posicao = (raiz :: BasePart).Position,
        RotacaoAnterior = (humanoide :: Humanoid).AutoRotate,
        Fechando = false,
        Pronto = false,
        UltimaDemonstracao = -math.huge,
    }
    sessoes[jogador] = sessao
    jogador:SetAttribute("AtaqueMantido", false)
    jogador:SetAttribute("CorridaSolicitada", false)
    jogador:SetAttribute("InventarioAberto", true)
    sessao.Humanoide:UnequipTools()
    sessao.Humanoide.AutoRotate = false
    sessao.Raiz.AssemblyLinearVelocity = Vector3.zero
    combate:AtualizarMovimento(jogador)
    remoto:FireClient(jogador, "AberturaAutorizada", sessao.Versao)

    task.delay(Configuracao.DuracaoAbertura, function()
        if sessoes[jogador] == sessao and not sessao.Fechando then
            sessao.Pronto = true
            Visual.MoverMochila(visual, false)
            Visual.AbrirTampa(visual, true)
            local reproduziu = pcall(Visual.Reproduzir, visual, "ProcurarMochila", true)
            if not reproduziu then
                Servico.Encerrar(jogador, true)
            end
        end
    end)
end

function Servico.Processar(jogador: Player, acao: any, identificador: any, versao: any): boolean
    if acao == "AbrirInventario" then
        abrir(jogador)
        return true
    end
    if acao ~= "FecharInventario" and acao ~= "DemonstrarEspada" then
        return false
    end
    local sessao = sessoes[jogador]
    if not sessao or versao ~= sessao.Versao then
        return true
    end
    if acao == "FecharInventario" then
        Servico.Encerrar(jogador, false)
        return true
    end
    if sessao.Fechando or not sessao.Pronto or os.clock() - sessao.UltimaDemonstracao < 0.15 then
        return true
    end
    if identificador ~= nil then
        if typeof(identificador) ~= "string" or #identificador > 64 then
            return true
        end
        local colecao = dados:ObterEspadas(jogador)
        if not colecao[identificador] then
            return true
        end
    end
    sessao.UltimaDemonstracao = os.clock()
    local sucesso = pcall(Visual.Demonstrar, sessao.Visual, sessao.Personagem, identificador)
    if not sucesso then
        Servico.Encerrar(jogador, true)
    end
    return true
end

function Servico.SessaoValida(jogador: Player, versao: any): boolean
    local sessao = sessoes[jogador]
    return sessao ~= nil and sessao.Pronto and not sessao.Fechando and sessao.Versao == versao
end

function Servico.LiberarJogador(jogador: Player)
    Servico.Encerrar(jogador, true)
    for _, conexao in observacoes[jogador] or {} do
        conexao:Disconnect()
    end
    observacoes[jogador] = nil
    versoes[jogador] = nil
    ultimasAberturas[jogador] = nil
end

function Servico.RegistrarJogador(jogador: Player)
    Servico.LiberarJogador(jogador)
    local conexoes: { RBXScriptConnection } = {}
    local conexaoVida: RBXScriptConnection?
    observacoes[jogador] = conexoes

    local function observarPersonagem(personagem: Model)
        if conexaoVida then
            conexaoVida:Disconnect()
            local indice = table.find(conexoes, conexaoVida)
            if indice then
                table.remove(conexoes, indice)
            end
        end
        local humanoide = personagem:WaitForChild("Humanoid", 10) :: Humanoid?
        if not humanoide or jogador.Character ~= personagem or observacoes[jogador] ~= conexoes then
            return
        end
        local vidaAnterior = humanoide.Health
        conexaoVida = humanoide.HealthChanged:Connect(function(vida)
            if vida < vidaAnterior then
                Servico.Encerrar(jogador, true)
            end
            vidaAnterior = vida
        end)
        table.insert(conexoes, conexaoVida :: RBXScriptConnection)
    end

    table.insert(conexoes, jogador.CharacterAdded:Connect(observarPersonagem))
    table.insert(
        conexoes,
        jogador.CharacterRemoving:Connect(function()
            Servico.Encerrar(jogador, true)
        end)
    )
    table.insert(
        conexoes,
        jogador:GetAttributeChangedSignal("CombatAction"):Connect(function()
            local acao = jogador:GetAttribute("CombatAction")
            if acao ~= "Idle" then
                Servico.Encerrar(jogador, true)
            end
        end)
    )
    table.insert(
        conexoes,
        jogador:GetAttributeChangedSignal("InventarioDisponivelEm"):Connect(function()
            Servico.Encerrar(jogador, true)
        end)
    )
    if jogador.Character then
        task.defer(observarPersonagem, jogador.Character)
    end
end

function Servico.Inicializar(servicoCombate: any, servicoDados: any, evento: RemoteEvent)
    combate = servicoCombate
    dados = servicoDados
    remoto = evento
    local acumulado = 0
    Ciclo.Heartbeat:Connect(function(intervalo)
        acumulado += intervalo
        if acumulado < 0.1 then
            return
        end
        acumulado = 0
        for jogador, sessao in sessoes do
            if
                jogador.Character ~= sessao.Personagem
                or not sessao.Raiz.Parent
                or sessao.Humanoide.Health <= 0
                or sessao.Humanoide.PlatformStand
                or sessao.Humanoide.Sit
                or sessao.Visual.Modelo.Parent ~= sessao.Personagem
                or jogador:GetAttribute("Ragdoll")
                or jogador:GetAttribute("Atordoado")
                or jogador:GetAttribute("AgarradoElemental")
                or (sessao.Raiz.Position - sessao.Posicao).Magnitude > 8
            then
                Servico.Encerrar(jogador, true)
            end
        end
    end)
end

return Servico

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
local ConfiguracaoAnimacoes = require(Armazenamento.Shared.Config.AnimacoesJogador)
local remotos = Armazenamento:WaitForChild("Remotes")
local pedirAtaque = remotos:WaitForChild("RequestAttack") :: RemoteEvent
local pedirAcao = remotos:WaitForChild("RequestAbility") :: RemoteEvent
local Preparador = require(script.Parent.PreparadorAnimacoes)
local RegrasDash = require(Armazenamento.Shared.Combat.RegrasDash)

local WeaponController = {}
local iniciado = false
local solicitacaoAtaque = 0
local pendenteAtaque: number? = nil
local ferramentaAntecipada: Tool? = nil
local geracaoEntrada = 0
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

local tentarGolpe: (Tool, boolean?) -> boolean
tentarGolpe = function(ferramenta: Tool, antecipar: boolean?): boolean
    if not iniciado then
        return false
    end
    local jogador = Jogadores.LocalPlayer
    local personagem = jogador.Character
    local humanoide = if personagem then personagem:FindFirstChildOfClass("Humanoid") else nil
    if
        not Preparador.EstaPronto(personagem)
        or ferramenta.Parent ~= personagem
        or not humanoide
        or humanoide.Health <= 0
        or jogador:GetAttribute("RecuperandoCombo")
        or jogador:GetAttribute("Ragdoll")
        or jogador:GetAttribute("Atordoado")
        or jogador:GetAttribute("Bloqueando")
        or Entrada:GetFocusedTextBox()
        or jogador:GetAttribute("InventarioAberto")
        or jogador:GetAttribute("HabilidadeEspadaAtiva")
        or jogador:GetAttribute("CapturadoHabilidade")
    then
        return false
    end
    local restante = math.max(
        Ataques.ObterTempoRestante(),
        if Esquiva.PermiteAtaque() then 0 else Esquiva.ObterTempoRestante()
    )
    if restante > 0 then
        if
            antecipar ~= false
            and restante <= ConfiguracaoAnimacoes.JanelaAntecipacao
            and not ferramentaAntecipada
        then
            ferramentaAntecipada = ferramenta
            local geracaoAtual = geracaoEntrada
            task.delay(restante + 0.005, function()
                if ferramentaAntecipada ~= ferramenta or geracaoEntrada ~= geracaoAtual then
                    return
                end
                ferramentaAntecipada = nil
                tentarGolpe(ferramenta)
            end)
        end
        return false
    end
    if pendenteAtaque then
        return false
    end
    local acao = jogador:GetAttribute("CombatAction")
    local permitido =
        RegrasDash.PermiteEntradaAtaque(acao, Esquiva.EstaOcupado(), Esquiva.PermiteAtaque())
    if not permitido then
        return false
    end
    local definicao = obterDefinicao(ferramenta)
    if definicao and Ataques.Reproduzir(personagem, definicao, solicitacaoAtaque + 1) then
        solicitacaoAtaque += 1
        pendenteAtaque = solicitacaoAtaque
        Esquiva.ReiniciarCombo()
        pedirAtaque:FireServer(obterDirecaoMira(), solicitacaoAtaque)
        local identificador = solicitacaoAtaque
        task.delay(2, function()
            if pendenteAtaque == identificador then
                pendenteAtaque = nil
                Ataques.Rejeitar(identificador)
            end
        end)
        return true
    end
    return false
end

repetidor = RepetidorAtaques.novo({
    EstaValido = function(ferramenta: Tool): boolean
        local jogador = Jogadores.LocalPlayer
        local humanoide = if jogador.Character
            then jogador.Character:FindFirstChildOfClass("Humanoid")
            else nil
        return iniciado
            and Preparador.EstaPronto(jogador.Character)
            and ferramenta.Parent == jogador.Character
            and humanoide ~= nil
            and humanoide.Health > 0
            and not jogador:GetAttribute("Ragdoll")
            and not jogador:GetAttribute("Atordoado")
            and not jogador:GetAttribute("Bloqueando")
            and Entrada:GetFocusedTextBox() == nil
    end,
    TentarGolpe = tentarGolpe,
    AoMudar = function(mantido: boolean)
        EstadoEntrada.DefinirAtaqueMantido(mantido)
        pedirAcao:FireServer("DefinirAtaqueMantido", mantido)
    end,
})

local function desconectarFerramenta(ferramenta: Tool)
    if repetidor:ObterFerramenta() == ferramenta then
        encerrarRepeticao()
    end
    local lista = ferramentas[ferramenta]
    if lista then
        for _, conexao in lista do
            conexao:Disconnect()
        end
        ferramentas[ferramenta] = nil
    end
end

local function conectarFerramenta(objeto: Instance)
    if
        not objeto:IsA("Tool")
        or objeto:GetAttribute("ItemType") ~= "Weapon"
        or ferramentas[objeto]
    then
        return
    end
    local ferramenta = objeto
    ferramentas[ferramenta] = {
        ferramenta.Activated:Connect(function()
            repetidor:Iniciar(ferramenta)
        end),
        ferramenta.Deactivated:Connect(function()
            if repetidor:ObterFerramenta() == ferramenta then
                encerrarRepeticao()
            end
        end),
        ferramenta.Unequipped:Connect(function()
            if repetidor:ObterFerramenta() == ferramenta then
                encerrarRepeticao()
            end
            geracaoEntrada += 1
            ferramentaAntecipada = nil
            pendenteAtaque = nil
            Ataques.Parar()
        end),
        ferramenta.Destroying:Connect(function()
            desconectarFerramenta(ferramenta)
        end),
        ferramenta.AncestryChanged:Connect(function()
            local jogador = Jogadores.LocalPlayer
            if
                repetidor:ObterFerramenta() == ferramenta
                and ferramenta.Parent ~= jogador.Character
            then
                encerrarRepeticao()
            end
            local mochila = jogador:FindFirstChildOfClass("Backpack")
            if ferramenta.Parent ~= jogador.Character and ferramenta.Parent ~= mochila then
                desconectarFerramenta(ferramenta)
            end
        end),
    }
end

local function observarPersonagem(personagem: Model)
    encerrarRepeticao()
    Ataques.Parar()
    for _, conexao in conexoesPersonagem do
        conexao:Disconnect()
    end
    table.clear(conexoesPersonagem)
    task.spawn(AnimadorMovimento.Iniciar, personagem)
    for _, objeto in personagem:GetChildren() do
        conectarFerramenta(objeto)
    end
    table.insert(conexoesPersonagem, personagem.ChildAdded:Connect(conectarFerramenta))
    local humanoide = personagem:FindFirstChildOfClass("Humanoid")
    if humanoide then
        table.insert(
            conexoesPersonagem,
            humanoide.Died:Connect(function()
                geracaoEntrada += 1
                ferramentaAntecipada = nil
                pendenteAtaque = nil
                encerrarRepeticao()
                Ataques.Parar()
                Esquiva.Parar(personagem)
            end)
        )
    end
end

function WeaponController.Iniciar(_notificacao: ManipuladorNotificacao)
    if iniciado then
        return
    end
    iniciado = true
    local jogador = Jogadores.LocalPlayer
    table.insert(
        conexoes,
        pedirAcao.OnClientEvent:Connect(
            function(acao, dado, _variante, _inicio, _direcao, identificador)
                local resposta = if acao == "AtaqueConfirmado"
                    then identificador
                    else if acao == "AtaqueRejeitado" then dado else nil
                if resposta and resposta == pendenteAtaque then
                    pendenteAtaque = nil
                end
            end
        )
    )
    local mochila = jogador:WaitForChild("Backpack")
    for _, objeto in mochila:GetChildren() do
        conectarFerramenta(objeto)
    end
    table.insert(conexoes, mochila.ChildAdded:Connect(conectarFerramenta))
    table.insert(conexoes, jogador.CharacterAdded:Connect(observarPersonagem))
    table.insert(
        conexoes,
        jogador.CharacterRemoving:Connect(function()
            geracaoEntrada += 1
            ferramentaAntecipada = nil
            pendenteAtaque = nil
            encerrarRepeticao()
            Ataques.Parar()
            AnimadorMovimento.Parar()
        end)
    )
    table.insert(conexoes, Entrada.WindowFocusReleased:Connect(encerrarRepeticao))
    table.insert(conexoes, Entrada.TextBoxFocused:Connect(encerrarRepeticao))
    for _, atributo in
        {
            "Ragdoll",
            "Atordoado",
            "Bloqueando",
            "InventarioAberto",
            "HabilidadeEspadaAtiva",
            "CapturadoHabilidade",
        }
    do
        table.insert(
            conexoes,
            jogador:GetAttributeChangedSignal(atributo):Connect(function()
                if jogador:GetAttribute(atributo) then
                    geracaoEntrada += 1
                    ferramentaAntecipada = nil
                    pendenteAtaque = nil
                    encerrarRepeticao()
                    Ataques.Parar()
                end
            end)
        )
    end
    if jogador.Character then
        observarPersonagem(jogador.Character)
    end
end

function WeaponController.Parar()
    if not iniciado then
        return
    end
    iniciado = false
    geracaoEntrada += 1
    ferramentaAntecipada = nil
    pendenteAtaque = nil
    encerrarRepeticao()
    for _, conexao in conexoes do
        conexao:Disconnect()
    end
    for _, conexao in conexoesPersonagem do
        conexao:Disconnect()
    end
    table.clear(conexoes)
    table.clear(conexoesPersonagem)
    local lista = {}
    for ferramenta in ferramentas do
        table.insert(lista, ferramenta)
    end
    for _, ferramenta in lista do
        desconectarFerramenta(ferramenta)
    end
    Ataques.Parar()
    AnimadorMovimento.Parar()
end

return WeaponController

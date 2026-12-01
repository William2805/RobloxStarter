--!strict

local CollectionService = game:GetService("CollectionService")
local DungeonConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DungeonConfig)

-- Confere continuidade de piso/teto, os chefes e a ausência de comportamento externo nos adereços.

return function()
    local caverna = workspace.RUM_MVP.CaveSector
    local mina = caverna:FindFirstChild("MinaAbandonada")
    assert(mina and mina:GetAttribute("VersaoMina") == 1, "Mina ausente")
    local origem = caverna.MainGallery.GalleryFloor.CFrame * CFrame.new(0, 1, 156)
    local fachada = caverna:FindFirstChild("MinimalDetails")
    -- Aceita a peça original ou as fatias de Dev/AjusteEntradaCaverna (mesmo nome, atributo
    -- AjusteEntradaNovo = true, criadas como descendentes da fachada).
    local function temPecaFachada(nome: string): boolean
        if not fachada then
            return false
        end
        if fachada:FindFirstChild(nome) then
            return true
        end
        for _, objeto in fachada:GetDescendants() do
            if objeto.Name == nome and objeto:GetAttribute("AjusteEntradaNovo") == true then
                return true
            end
        end
        return false
    end
    assert(
        temPecaFachada("RockCheek") and temPecaFachada("EntryVault"),
        "Rochas da fachada original ausentes"
    )
    assert(
        fachada:FindFirstChild("PortalPillar")
            and fachada:FindFirstChild("PortalLintel")
            and fachada:FindFirstChild("QuietRune"),
        "Portal original ausente"
    )
    for _, objeto in mina.GaleriaMineracao:GetChildren() do
        if objeto:IsA("BasePart") then
            assert(
                origem:PointToObjectSpace(objeto.Position).Z <= -45,
                "Expansão invadiu a fachada"
            )
        end
    end
    local parametros = RaycastParams.new()
    parametros.FilterType = Enum.RaycastFilterType.Include
    parametros.FilterDescendantsInstances = { caverna }
    parametros.RespectCanCollide = true
    local pontos = {
        Vector3.new(0, 0, -266),
        Vector3.new(0, -1, -272),
        Vector3.new(0, -6, -286),
        Vector3.new(0, -12, -308),
        Vector3.new(0, -12, -317),
        Vector3.new(20, -12, -317),
        Vector3.new(40, -12, -317),
        Vector3.new(66, -12, -317),
        Vector3.new(66, -16, -342),
        Vector3.new(66, -24, -370),
        Vector3.new(66, -24, -420),
    }
    for _, ponto in pontos do
        local posicao = origem * (ponto + Vector3.new(0, 4, 0))
        assert(
            workspace:Raycast(posicao, -origem.UpVector * 8, parametros),
            "Piso ausente: " .. tostring(ponto)
        )
        assert(
            workspace:Raycast(posicao, origem.UpVector * 30, parametros),
            "Teto ausente: " .. tostring(ponto)
        )
    end
    local pontosEncontro: { [string]: BasePart } = {}
    local quantidade = 0
    for _, ponto in CollectionService:GetTagged("EncounterSocket") do
        if ponto:IsA("BasePart") and ponto:IsDescendantOf(caverna) then
            local id = ponto:GetAttribute("SocketId") :: string
            assert(not pontosEncontro[id], "Socket duplicado")
            pontosEncontro[id] = ponto
            quantidade += 1
        end
    end
    -- ActiveEncounters é o mínimo; o mapa pode ter mais sockets (Dev/NovasSalasChefe).
    assert(quantidade >= DungeonConfig.ActiveEncounters, "A mina precisa de pelo menos cinco encontros")
    assert(
        pontosEncontro.Encounter_04:GetAttribute("IdInimigoFixo") == "StoneBrute",
        "Chefe da fornalha ausente"
    )
    assert(
        pontosEncontro.Encounter_05:GetAttribute("IdInimigoFixo") == "CaveGuardian",
        "Guardião do santuário ausente"
    )
    for _, objeto in mina:GetDescendants() do
        assert(not objeto:IsA("LuaSourceContainer"), "Código externo na mina")
        if objeto:IsA("BasePart") then
            assert(objeto.Anchored, "Adereço solto")
        end
    end
    for _, nome in { "EscadariaFornalha", "EscadariaSantuario" } do
        local escada = mina.CorredoresProfundos:FindFirstChild(nome)
        assert(escada, "Escadaria ausente")
        local anterior: BasePart? = nil
        for indice = 1, 18 do
            local degrau = escada:FindFirstChild("Degrau_" .. indice) :: BasePart
            assert(degrau and degrau.CanCollide, "Degrau sem colisão")
            if anterior then
                local desnivel = math.abs(origem.UpVector:Dot(degrau.Position - anterior.Position))
                assert(desnivel <= 0.7, "Degrau alto demais")
            end
            anterior = degrau
        end
    end
end

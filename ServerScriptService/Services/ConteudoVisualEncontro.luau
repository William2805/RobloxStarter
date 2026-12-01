--!strict

local Conteudo = {}

function Conteudo.CorrigirMascarasInvalidas(modelo: Instance): number
    assert(
        not game:GetService("RunService"):IsRunning(),
        "Mapas PBR so podem ser editados no editor"
    )
    local quantidade = 0
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("SurfaceAppearance") then
            local identificador = objeto.EmissiveMaskContent.Uri
            if identificador == "rbxassetid://4" or identificador == "rbxassetid://0" then
                objeto.EmissiveMaskContent = Content.none
                quantidade += 1
            end
        end
    end
    return quantidade
end

function Conteudo.RegistrarMapas(modelo: Instance)
    assert(not game:GetService("RunService"):IsRunning(), "Registro dos mapas somente em edicao")
    for _, objeto in modelo:GetDescendants() do
        if objeto:IsA("SurfaceAppearance") then
            objeto:SetAttribute("MapaCor", objeto.ColorMap)
            objeto:SetAttribute("MapaNormal", objeto.NormalMap)
            objeto:SetAttribute("MapaRugosidade", objeto.RoughnessMap)
            objeto:SetAttribute("MapaMetal", objeto.MetalnessMap)
            objeto:SetAttribute("MapaEmissao", objeto.EmissiveMaskContent.Uri or "")
            objeto:SetAttribute("MapasRegistrados", true)
        end
    end
end

function Conteudo.Obter(raizes: { Instance }): { any }
    local manifesto = {}
    local conhecidos: { [string]: boolean } = {}

    local function adicionar(item: any)
        local chave = game:GetService("HttpService"):JSONEncode(item)
        if not conhecidos[chave] then
            conhecidos[chave] = true
            table.insert(manifesto, item)
        end
    end

    local function registrar(objeto: Instance)
        if objeto:IsA("Model") and objeto:GetAttribute("IAElemental") == true then
            local catalogo = require(game.ReplicatedStorage.Shared.Config.CatalogoElemental)
            for nome in catalogo.Duracoes do
                adicionar({ Tipo = "Animacao", Animacao = catalogo.Identificadores[nome] })
            end
        end
        if objeto:IsA("MeshPart") or objeto:IsA("SpecialMesh") then
            local textura = if objeto:IsA("MeshPart") then objeto.TextureID else objeto.TextureId
            adicionar({ Tipo = "Malha", Malha = objeto.MeshId, Textura = textura })
        elseif objeto:IsA("SurfaceAppearance") then
            assert(
                objeto:GetAttribute("MapasRegistrados"),
                "Mapas PBR precisam ser registrados no editor: " .. objeto:GetFullName()
            )
            adicionar({
                Tipo = "Superficie",
                Cor = objeto:GetAttribute("MapaCor"),
                Normal = objeto:GetAttribute("MapaNormal"),
                Rugosidade = objeto:GetAttribute("MapaRugosidade"),
                Metal = objeto:GetAttribute("MapaMetal"),
                Emissao = objeto:GetAttribute("MapaEmissao"),
            })
        elseif
            objeto:IsA("Decal")
            or objeto:IsA("Texture")
            or objeto:IsA("ParticleEmitter")
            or objeto:IsA("Beam")
            or objeto:IsA("Trail")
        then
            -- Fumaça da porta é cosmética: não bloqueia a pré-carga da arena (carrega ao aparecer).
            local fumaca = objeto:IsA("ParticleEmitter") and string.sub(objeto.Name, 1, 6) == "Fumaca"
            if objeto.Texture ~= "" and not fumaca then
                adicionar({ Tipo = "Imagem", Textura = objeto.Texture })
            end
        end
    end
    for _, raiz in raizes do
        registrar(raiz)
        for _, objeto in raiz:GetDescendants() do
            registrar(objeto)
        end
    end
    return manifesto
end

return Conteudo

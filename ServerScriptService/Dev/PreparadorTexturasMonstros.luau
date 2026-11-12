--!strict

local Conteudo = require(script.Parent.Parent.Services.ConteudoVisualEncontro)

local Preparador = {}

function Preparador.UsarTexturaDeCor(malha: MeshPart): boolean
    local superficie = malha:FindFirstChildOfClass("SurfaceAppearance")
    if not superficie then
        return false
    end
    local textura = superficie:GetAttribute("MapaCor")
    assert(typeof(textura) == "string" and textura ~= "", "Mapa de cor nao registrado")
    malha.TextureID = textura
    malha:SetAttribute("TexturaCorOriginal", textura)
    malha:SetAttribute("MaterialCorDireta", true)
    superficie:Destroy()
    return true
end

function Preparador.Aplicar(): number
    assert(not game:GetService("RunService"):IsRunning(), "Preparacao somente em edicao")
    local deposito = game:GetService("ServerStorage")
    local arquivo = Instance.new("Folder")
    arquivo.Name = "BackupMateriaisMonstros_" .. os.time()
    local total = 0
    for _, modelo in deposito.Content.Props.Creatures:GetChildren() do
        local copia = modelo:Clone()
        local quantidade = Conteudo.CorrigirMascarasInvalidas(modelo)
        Conteudo.RegistrarMapas(modelo)
        for _, superficie in modelo:GetDescendants() do
            if superficie:IsA("SurfaceAppearance") then
                local malha = superficie.Parent
                if
                    modelo.Name == "CaveGuardian"
                    and malha
                    and malha:IsA("MeshPart")
                    and superficie.NormalMap == ""
                    and superficie.RoughnessMap == ""
                    and superficie.MetalnessMap == ""
                    and superficie.EmissiveMaskContent == Content.none
                then
                    -- Sem mapas fisicos, o mapa original funciona diretamente na malha.
                    -- Evita depender da montagem de um TexturePack PBR so para exibir cor.
                    Preparador.UsarTexturaDeCor(malha)
                    quantidade += 1
                end
            end
        end
        if quantidade > 0 then
            copia.Parent = arquivo
        else
            copia:Destroy()
        end
        total += quantidade
    end
    if total > 0 then
        arquivo.Parent = deposito
    else
        arquivo:Destroy()
    end
    Conteudo.RegistrarMapas(deposito.Content)
    return total
end

return Preparador

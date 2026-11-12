--!strict

local Conteudo = game:GetService("ContentProvider")

local Preparador = {}

function Preparador.CriarObjetos(manifesto: { any }): { Instance }
    local objetos = {}
    for _, item in manifesto do
        if item.Tipo == "Animacao" then
            local animacao = Instance.new("Animation")
            animacao.AnimationId = item.Animacao
            table.insert(objetos, animacao)
        elseif item.Tipo == "Malha" then
            local malha = Instance.new("SpecialMesh")
            malha.MeshId, malha.TextureId = item.Malha, item.Textura
            table.insert(objetos, malha)
        elseif item.Tipo == "Superficie" then
            -- SurfaceAppearance tem propriedades restritas ao editor. Em runtime,
            -- referencias de imagem carregam os mapas registrados sem escrever nelas.
            for _, identificador in
                { item.Cor, item.Normal, item.Rugosidade, item.Metal, item.Emissao }
            do
                if identificador ~= "" then
                    local imagem = Instance.new("Decal")
                    imagem.Texture = identificador
                    table.insert(objetos, imagem)
                end
            end
        elseif item.Tipo == "Imagem" then
            local imagem = Instance.new("Decal")
            imagem.Texture = item.Textura
            table.insert(objetos, imagem)
        end
    end
    return objetos
end

-- O prazo e a vigencia impedem confirmacoes tardias apos cancelamento ou morte.
function Preparador.Carregar(
    manifesto: { any },
    prazo: number,
    vigente: () -> boolean,
    provedor: any?
): (boolean, string?)
    local objetos = Preparador.CriarObjetos(manifesto)
    local concluido, aprovado, encerrado = false, false, false
    local motivo: string? = nil
    local carregador = provedor or Conteudo
    task.spawn(function()
        for tentativa = 1, 2 do
            if encerrado or not vigente() or os.clock() >= prazo then
                break
            end
            local falhou = false
            local sucesso, erro = pcall(function()
                carregador:PreloadAsync(
                    objetos,
                    function(identificador: string, estado: Enum.AssetFetchStatus)
                        if estado ~= Enum.AssetFetchStatus.Success then
                            falhou = true
                            motivo = identificador .. ": " .. estado.Name
                        end
                    end
                )
            end)
            if encerrado then
                break
            end
            if sucesso and not falhou then
                aprovado = true
                break
            end
            if not sucesso then
                motivo = tostring(erro)
            end
            if tentativa == 1 then
                task.wait(0.1)
            end
        end
        for _, objeto in objetos do
            objeto:Destroy()
        end
        concluido = true
    end)
    while not concluido and vigente() and os.clock() < prazo do
        task.wait(0.03)
    end
    encerrado = true
    if not vigente() then
        return false, "Carregamento cancelado"
    end
    if not concluido then
        return false, "Prazo de carregamento excedido"
    end
    return aprovado, if aprovado then nil else motivo or "Conteudo indisponivel"
end

return Preparador

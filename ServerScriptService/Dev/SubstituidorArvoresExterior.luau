--!strict

local armazenamento = game:GetService("ServerStorage")

local SubstituidorArvoresExterior = {}

function SubstituidorArvoresExterior.CriarArvore(
    pai: Instance,
    origem: CFrame,
    posicao: Vector3,
    altura: number,
    giro: number,
    nome: string,
    indice: number,
    recursoFornecido: number?
): Model
    local recurso = recursoFornecido or (if indice % 2 == 1 then 580221169 else 10707210767)
    local frondosa = recurso == 580221169
    local nomeReferencia = if recurso == 4893246329
        then "ArvoreAdicionalReferencia"
        elseif frondosa then "ArvoreFrondosaReferencia"
        else "ArvoreEstilizadaReferencia"
    local fonte = armazenamento:FindFirstChild(nomeReferencia)
    assert(fonte and fonte:IsA("Model"), "Referencia de arvore ausente: " .. nomeReferencia)
    local copia = fonte:Clone()
    copia.Name = nome
    copia:SetAttribute("IdentificadorRecursoOrigem", recurso)
    for _, objeto in copia:GetDescendants() do
        if
            objeto:IsA("LuaSourceContainer")
            or objeto:IsA("Camera")
            or objeto:IsA("PackageLink")
        then
            objeto:Destroy()
        elseif objeto:IsA("BasePart") then
            objeto.Anchored, objeto.CanCollide, objeto.CanTouch, objeto.CanQuery =
                true, false, false, false
        end
    end
    local _, tamanho = copia:GetBoundingBox()
    local alturaAlvo = math.clamp(altura, 24, if frondosa then 32 else 37)
    copia:ScaleTo(copia:GetScale() * alturaAlvo / tamanho.Y)
    copia:PivotTo(origem * CFrame.Angles(0, giro, 0))
    -- Mede a caixa na orientacao da origem para manter copas dentro da borda.
    local minimo, maximo =
        Vector3.new(math.huge, math.huge, math.huge),
        Vector3.new(-math.huge, -math.huge, -math.huge)
    for _, objeto in copia:GetDescendants() do
        if objeto:IsA("BasePart") then
            for _, x in { -1, 1 } do
                for _, y in { -1, 1 } do
                    for _, z in { -1, 1 } do
                        local canto = origem:PointToObjectSpace(
                            objeto.CFrame:PointToWorldSpace(objeto.Size * Vector3.new(x, y, z) / 2)
                        )
                        minimo = minimo:Min(canto)
                        maximo = maximo:Max(canto)
                    end
                end
            end
        end
    end
    local centro = (minimo + maximo) / 2
    local metade = (maximo - minimo) / 2
    local destino = Vector3.new(
        math.clamp(posicao.X, -201 + metade.X, 197 - metade.X),
        0,
        math.clamp(posicao.Z, -169 + metade.Z, 208 - metade.Z)
    )
    local deslocamento = Vector3.new(destino.X - centro.X, -minimo.Y - 0.06, destino.Z - centro.Z)
    copia:PivotTo(copia:GetPivot() + origem:VectorToWorldSpace(deslocamento))
    copia.Parent = pai
    return copia
end

-- Substitui somente as arvores existentes; preserva os ajustes dos demais elementos no editor.
function SubstituidorArvoresExterior.Aplicar()
    assert(not game:GetService("RunService"):IsRunning(), "Substitua as arvores somente no editor")
    assert(
        armazenamento:FindFirstChild("ArvoreFrondosaReferencia")
            and armazenamento:FindFirstChild("ArvoreEstilizadaReferencia"),
        "Importe as duas referencias de arvores"
    )
    local mundo = workspace.RUM_MVP
    local origem = require(script.Parent.HubLayout).ResolverOrigem(mundo)
    local vegetacao = mundo.ExteriorPaisagismo.Vegetacao
    local arvores = {}
    for _, objeto in vegetacao:GetChildren() do
        if objeto:IsA("Model") and objeto.Name:match("^Arvore_") then
            table.insert(arvores, objeto)
        end
    end
    table.sort(arvores, function(primeira, segunda)
        return (tonumber(primeira.Name:match("%d+$")) or 0)
            < (tonumber(segunda.Name:match("%d+$")) or 0)
    end)
    local aleatorio = Random.new(580221169)
    local frondosas, estilizadas = 0, 0
    for indice, anterior in arvores do
        local quadro, tamanho = anterior:GetBoundingBox()
        local posicao = origem:PointToObjectSpace(quadro.Position)
        SubstituidorArvoresExterior.CriarArvore(
            vegetacao,
            origem,
            posicao,
            tamanho.Y,
            aleatorio:NextNumber(0, math.pi * 2),
            anterior.Name,
            indice
        )
        anterior:Destroy()
        if indice % 2 == 1 then
            frondosas += 1
        else
            estilizadas += 1
        end
        if indice % 5 == 0 then
            task.wait()
        end
    end
    return { Arvores = #arvores, Frondosas = frondosas, Estilizadas = estilizadas }
end

function SubstituidorArvoresExterior.AdicionarArvores(
    mundoFornecido: Model?,
    origemFornecida: CFrame?
)
    assert(not game:GetService("RunService"):IsRunning(), "Adicione as arvores somente no editor")
    assert(armazenamento:FindFirstChild("ArvoreAdicionalReferencia"), "Importe a arvore 4893246329")
    local mundo = mundoFornecido or workspace.RUM_MVP
    local origem = origemFornecida or require(script.Parent.HubLayout).ResolverOrigem(mundo)
    local vegetacao = mundo.ExteriorPaisagismo.Vegetacao
    local anterior = vegetacao:FindFirstChild("ArvoresAdicionais")
    local pasta = Instance.new("Folder")
    pasta.Name = "ArvoresAdicionaisNovas"
    pasta.Parent = vegetacao
    local aleatorio = Random.new(489324)
    local quantidade = 0
    for _, lado in { -1, 1 } do
        for _, z in { -148, -73, 5, 83, 155 } do
            quantidade += 1
            SubstituidorArvoresExterior.CriarArvore(
                pasta,
                origem,
                Vector3.new(lado * 110, 0, z),
                aleatorio:NextNumber(25, 32),
                aleatorio:NextNumber(0, math.pi * 2),
                "ArvoreNova_" .. quantidade,
                quantidade,
                4893246329
            )
        end
        task.wait()
    end
    if anterior then
        anterior:Destroy()
    end
    pasta.Name = "ArvoresAdicionais"
    return { ArvoresAdicionadas = quantidade, Recurso = 4893246329 }
end

return SubstituidorArvoresExterior

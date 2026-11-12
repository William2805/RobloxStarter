--!strict

local CacheAnimacoes = {}
type Registro = { Trilhas: { [string]: AnimationTrack }, Animacoes: { [string]: Animation } }
local registros: { [Animator]: Registro } = {}

function CacheAnimacoes.Liberar(animador: Animator)
    local registro = registros[animador]
    if not registro then
        return
    end
    registros[animador] = nil
    for _, trilha in registro.Trilhas do
        trilha:Destroy()
    end
    for _, animacao in registro.Animacoes do
        animacao:Destroy()
    end
end

function CacheAnimacoes.Obter(
    animador: Animator,
    identificador: string,
    nome: string
): AnimationTrack
    local registro = registros[animador]
    if not registro then
        registro = { Trilhas = {}, Animacoes = {} }
        registros[animador] = registro
        animador.Destroying:Once(function()
            CacheAnimacoes.Liberar(animador)
        end)
    end
    local existente = registro.Trilhas[identificador]
    if existente then
        return existente
    end
    local animacao = Instance.new("Animation")
    animacao.Name = nome
    animacao.AnimationId = identificador
    local sucesso, resultado = pcall(function()
        return animador:LoadAnimation(animacao)
    end)
    if not sucesso then
        animacao:Destroy()
        error(tostring(resultado))
    end
    registro.Animacoes[identificador] = animacao
    registro.Trilhas[identificador] = resultado
    return resultado
end

return CacheAnimacoes

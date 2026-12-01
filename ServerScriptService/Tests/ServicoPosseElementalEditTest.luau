--!strict

-- ServicoPosseElemental sem ocupante: o servidor executa o plano por velocidade horizontal,
-- nunca por CFrame, encerra no fim do plano e encerra quando o elemental morre.
-- Violação com dono real (snap, MaxViolacoes) exige um Player e fica em RagdollJogadorPlayTest
-- e na validação manual em Play; aqui não há como fabricar um Player.
local Apoio = require(script.Parent.ApoioMovimentoElemental)

local function criarPlano(origem: Vector3, velocidade: number, duracao: number, instante: number): any
    local pontos = {}
    for indice = 0, math.ceil(duracao * 30) do
        table.insert(pontos, origem + Vector3.new(velocidade * indice / 30, 0, 0))
    end
    return {
        Identificador = 1,
        Tipo = "Avanco",
        Instante = instante,
        Duracao = duracao,
        Pontos = pontos,
        Olhar = Vector3.xAxis,
    }
end

return function()
    local Posse = require(script.Parent.Parent.Services.Criaturas.ServicoPosseElemental)
    local pasta = Apoio.PastaMundo("TestePosseElemental")
    local criadoPeloTeste: Model? = nil
    local sucesso, erro = pcall(function()
        local modelo, raiz, humanoide = Apoio.Criatura(pasta, Vector3.new(0, 3, 0), false)
        criadoPeloTeste = modelo
        local vivo = true
        local controle: any = {
            Modelo = modelo,
            Movimento = {
                Raiz = raiz,
                Humanoide = humanoide,
                PlanoAtivo = false,
                PosseCliente = false,
            },
            EstaVivo = function()
                return vivo
            end,
        }

        -- Sem EstadoEncontro não há ocupante: o servidor assume o plano.
        local plano = criarPlano(raiz.Position, 20, 1, game:GetService("Workspace"):GetServerTimeNow())
        Posse.Iniciar(controle, plano)
        assert(Posse.Ativo(modelo), "Plano válido deve ficar registrado")
        assert(Posse.Modo(modelo) == "Servidor", "Sem ocupante a posse é do servidor")
        assert(Posse.ObterPlano(modelo) == plano, "O plano registrado é o recebido")
        assert(controle.Movimento.PlanoAtivo and not controle.Movimento.PosseCliente)
        assert(not Posse.Travado(modelo), "Sem violações o elemental não fica travado")

        -- Execução por velocidade: a raiz anda para a frente sem teleporte.
        task.wait(0.2)
        local vx = raiz.AssemblyLinearVelocity.X
        assert(vx > 5 and vx <= 20 * 1.25 + 2 + 0.01, "Servidor executa por velocidade dentro do limite")
        local andou = raiz.Position.X
        assert(andou > 1 and andou < 7, "Movimento deve ser gradual, não um teleporte (X=" .. andou .. ")")

        -- Fim do plano: posse devolvida, velocidade zerada no plano e posição final alinhada.
        task.wait(1.4)
        assert(not Posse.Ativo(modelo), "Após o fim do plano a posse volta ao estado livre")
        assert(not controle.Movimento.PlanoAtivo, "PlanoAtivo deve ser limpo ao encerrar")
        assert(math.abs(raiz.Position.X - 20) <= 3, "Posição final deve estar no fim do plano")

        -- Elemental morto durante o plano: encerra sem alinhar nem manter o plano.
        vivo = true
        Posse.Iniciar(controle, criarPlano(raiz.Position, 20, 1, game:GetService("Workspace"):GetServerTimeNow()))
        assert(Posse.Ativo(modelo))
        vivo = false
        task.wait(0.15)
        assert(not Posse.Ativo(modelo), "Elemental morto encerra o plano")
        vivo = true

        -- Ragdoll do elemental: nunca entrega a posse ao cliente, mesmo sem ocupante válido.
        modelo:SetAttribute("Ragdoll", true)
        Posse.Iniciar(controle, criarPlano(raiz.Position, 10, 0.5, game:GetService("Workspace"):GetServerTimeNow()))
        assert(Posse.Modo(modelo) == "Servidor", "Ragdoll mantém a posse no servidor")
        Posse.Encerrar(modelo, false)
        modelo:SetAttribute("Ragdoll", nil)

        -- Planos inválidos não registram nada: duração zero ou um único ponto.
        local agora = game:GetService("Workspace"):GetServerTimeNow()
        Posse.Iniciar(controle, criarPlano(raiz.Position, 10, 0, agora))
        assert(not Posse.Ativo(modelo), "Duração zero não registra plano")
        local unico: any = criarPlano(raiz.Position, 10, 1, agora)
        unico.Pontos = { raiz.Position }
        Posse.Iniciar(controle, unico)
        assert(not Posse.Ativo(modelo), "Plano com um ponto não registra plano")

        -- Encerramento manual é idempotente e limpa o estado.
        Posse.Iniciar(controle, criarPlano(raiz.Position, 10, 1, agora))
        Posse.Encerrar(modelo, false)
        Posse.Encerrar(modelo, false)
        assert(not Posse.Ativo(modelo) and Posse.Modo(modelo) == nil)
    end)
    if criadoPeloTeste then
        Posse.Encerrar(criadoPeloTeste, false)
    end
    pasta:Destroy()
    assert(sucesso, tostring(erro))
end

--!strict

local ValidarSolicitacao = require(game:GetService("ReplicatedStorage").Shared.Utils.ValidarSolicitacao)

-- Confirma o número de sequência enviado pelo cliente: inteiro finito em [1, 1e9) e anti-replay estritamente crescente.

local NAN = 0 / 0

return function()
    -- Entradas inválidas: tipo, NaN, infinitos, fracionário, zero, negativo e o próprio limite superior (exclusivo).
    assert(not ValidarSolicitacao.ehValida(nil), "nil deve ser inválido")
    assert(not ValidarSolicitacao.ehValida("1"), "string deve ser inválida")
    assert(not ValidarSolicitacao.ehValida(true), "booleano deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(NAN), "NaN deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(math.huge), "infinito positivo deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(-math.huge), "infinito negativo deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(1.5), "não inteiro deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(0), "zero deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(-1), "negativo deve ser inválido")
    assert(not ValidarSolicitacao.ehValida(1e9), "1e9 é limite superior exclusivo")
    assert(not ValidarSolicitacao.ehValida(1e9 + 1), "acima de 1e9 deve ser inválido")

    -- Entradas válidas: menor valor aceito, último inteiro abaixo de 1e9 e um inteiro comum.
    assert(ValidarSolicitacao.ehValida(1), "1 deve ser válido")
    assert(ValidarSolicitacao.ehValida(1e9 - 1), "1e9 - 1 deve ser válido")
    assert(ValidarSolicitacao.ehValida(123456), "inteiro comum deve ser válido")

    -- Anti-replay: sem último aceito vale qualquer válido; depois disso só valores estritamente maiores.
    assert(ValidarSolicitacao.ehNova(1, nil), "primeiro pedido deve ser nova")
    assert(ValidarSolicitacao.ehNova(1, 0), "1 deve ser nova após 0")
    assert(ValidarSolicitacao.ehNova(6, 5), "valor maior que o último aceito deve ser nova")
    assert(not ValidarSolicitacao.ehNova(5, 5), "valor igual ao último aceito deve ser repetido")
    assert(not ValidarSolicitacao.ehNova(4, 5), "valor menor que o último aceito deve ser rejeitado")
    assert(not ValidarSolicitacao.ehNova(nil, 5), "nil nunca é nova")
    assert(not ValidarSolicitacao.ehNova(NAN, nil), "NaN nunca é nova")
    assert(not ValidarSolicitacao.ehNova(1e9, 5), "valor no limite superior nunca é nova")
end

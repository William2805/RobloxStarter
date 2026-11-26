--!strict

return function()
    local Executor = require(script.Parent.Parent.Services.Criaturas.ExecutorAcoesCriatura)
    local alvo = Instance.new("Model")
    local humanoide = Instance.new("Humanoid")
    humanoide.Parent = alvo
    local raiz = Instance.new("Part")
    raiz.Name = "HumanoidRootPart"
    raiz.Position = Vector3.new(0, 0, -6)
    raiz.Parent = alvo
    local modelo = Instance.new("Model")
    local minhaRaiz = Instance.new("Part")
    minhaRaiz.Name = "HumanoidRootPart"
    minhaRaiz.Parent = modelo
    local valido = true
    local visivel = true
    local vivo = true
    local combos = 0
    local parados = 0
    local controle: any = {
        Modelo = modelo,
        AtordoadoAte = 0,
        ProximoCombo = 0,
        Estado = "Dash",
        EstaVivo = function()
            return vivo
        end,
        Dependencias = {
            ValidarAlvo = function()
                return valido
            end,
        },
        PararMovimento = function() end,
        Movimento = {
            Raiz = minhaRaiz,
            Parar = function() end,
            TemVisao = function()
                return visivel
            end,
        },
        Animador = {
            CancelarClipes = function() end,
            ReproduzirClipe = function()
                parados += 1
            end,
        },
    }
    local executor = Executor.Novo(controle)
    executor.ComboM = function()
        combos += 1
    end
    executor:FinalizarDash(alvo)
    assert(combos == 1 and parados == 0, "Dash deve encadear imediatamente no combo")
    visivel = false
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    visivel = true
    valido = false
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    valido = true
    controle.ProximoCombo = math.huge
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    controle.ProximoCombo = 0
    controle.AtordoadoAte = math.huge
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    controle.AtordoadoAte = 0
    raiz.Position = Vector3.new(0, 0, -30)
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    raiz.Position = Vector3.new(0, 0, -6)
    humanoide.Health = 0
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    vivo = false
    executor:FinalizarDash(alvo)
    assert(combos == 1)
    assert(controle.ProximaDecisao == 0, "Sem golpe válido, deve reavaliar sem espera adicional")
    modelo:Destroy()
    alvo:Destroy()
end

--!strict

return function()
    local modulo = Instance.new("ModuleScript")
    local fonte = script.Parent.Parent.Services.ServicoBonecoTreino.Source
    fonte = fonte:gsub("local Ciclo = [^\n]+", "local Ciclo = ambiente.Ciclo")
    modulo.Source = "return function(ambiente)\n" .. fonte .. "\nend"
    modulo.Parent = game.ServerStorage
    local pasta = Instance.new("Folder")
    pasta.Parent = game.ServerStorage
    local servico: any = nil
    local sucesso, erro = pcall(function()
        local retornos: { any } = {}
        local ataques = 0
        local bloqueios = 0
        local combate: any = {
            RegistrarBonecoTreino = function() end,
            LiberarBonecoTreino = function() end,
            TentarAtaqueBoneco = function(_combate: any, modelo: Model)
                assert(modelo.Name == "BonecoCombo")
                ataques += 1
            end,
            DefinirBloqueio = function(_combate: any, modelo: Model, mantido: boolean)
                assert(modelo.Name == "BonecoBloqueio")
                modelo:SetAttribute("Bloqueando", mantido)
                if mantido then
                    bloqueios += 1
                end
            end,
        }
        servico = require(modulo)({
            Ciclo = {
                IsRunning = function()
                    return true
                end,
                Heartbeat = {
                    Connect = function(_evento: any, retorno: any)
                        local registro = { Retorno = retorno, Ativo = true }
                        table.insert(retornos, registro)
                        return {
                            Disconnect = function()
                                registro.Ativo = false
                            end,
                        }
                    end,
                },
            },
        })
        servico.Inicializar(combate, {
            Pasta = pasta,
            Modelo = game.StarterPlayer.StarterCharacter,
            ObterQuadro = function()
                return CFrame.new(0, 10000, 0)
            end,
        })
        local atacante = assert(servico.ObterModelo("BonecoCombo"))
        local defensor = assert(servico.ObterModelo("BonecoBloqueio"))
        local quadro = atacante:GetPivot()

        local function avancar()
            for _, registro in retornos do
                if registro.Ativo then
                    registro.Retorno(0.1)
                end
            end
        end
        avancar()
        avancar()
        assert(ataques == 2 and bloqueios == 1 and defensor:GetAttribute("Bloqueando"))
        assert(atacante:GetPivot() == quadro, "Dummy atacante nao persegue nem desloca o modelo")
        defensor:SetAttribute("Bloqueando", false)
        defensor:SetAttribute("Ragdoll", true)
        avancar()
        assert(bloqueios == 1, "Nao reativa defesa durante ragdoll")
        defensor:SetAttribute("Ragdoll", false)
        defensor:SetAttribute("Atordoado", true)
        avancar()
        assert(bloqueios == 1)
        defensor:SetAttribute("Atordoado", false)
        avancar()
        assert(bloqueios == 2, "Retoma block depois da interrupcao")
        servico.Parar()
        local anterior = ataques
        avancar()
        assert(ataques == anterior and #pasta:GetChildren() == 0)
    end)
    if servico then
        servico.Parar()
    end
    pasta:Destroy()
    modulo:Destroy()
    assert(sucesso, erro)
end

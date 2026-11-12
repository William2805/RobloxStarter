local exigirOriginal = require
local function exigirModulo(modulo)
 local recipiente = game.ServerStorage:FindFirstChild("ValidacaoSalasChefe")
 if recipiente and typeof(modulo) == "Instance" then
  for _, par in {
   {game.ReplicatedStorage.Shared, recipiente.Shared},
   {game.ReplicatedStorage.Client, recipiente.Client},
   {game.ServerScriptService.Services, recipiente.Services},
  } do
   if modulo:IsDescendantOf(par[1]) then
    local nomes = {}
    local atual = modulo
    while atual ~= par[1] do table.insert(nomes,1,atual.Name); atual=atual.Parent end
    modulo=par[2]
    for _, nome in nomes do modulo=modulo[nome] end
    break
   end
  end
 end
 return exigirOriginal(modulo)
end
local require = exigirModulo
--!strict
local Configuracao = require(script.Parent.Parent.Config.ConfiguracaoImpactos)
local ConfiguracaoDash = require(script.Parent.Parent.Config.ConfiguracaoDash)
local RegrasImpacto = {}
function RegrasImpacto.Bloqueia(frente: Vector3, defensor: Vector3, origem: Vector3): boolean
 local direcao=Vector3.new(origem.X-defensor.X,0,origem.Z-defensor.Z)
 local horizontal=Vector3.new(frente.X,0,frente.Z)
 return direcao.Magnitude>0.001 and horizontal.Magnitude>0.001
  and horizontal.Unit:Dot(direcao.Unit)>=math.cos(math.rad(Configuracao.AberturaBloqueio/2))-0.000001
end
function RegrasImpacto.ObterVariante(etapa: number, espaco: boolean, mantido: boolean, saltoValido: boolean, noChao: boolean?): string
 if etapa~=4 then return "Normal" end
 if saltoValido then return "Downslam" end
 return if espaco and mantido and noChao~=false then "Uppercut" else "Normal"
end
function RegrasImpacto.PodeAtingir(ragdoll: boolean, ataqueRagdoll: boolean, invulneravel: boolean): boolean
 return not invulneravel and (not ragdoll or ataqueRagdoll)
end
function RegrasImpacto.ObterImpulso(variante: string, direcao: Vector3, gravidade: number?): Vector3
 local horizontal=Vector3.new(direcao.X,0,direcao.Z)
 horizontal=if horizontal.Magnitude>0.001 then horizontal.Unit else Vector3.new(0,0,-1)
 if variante=="Uppercut" then return Vector3.new(0,math.sqrt(2*math.max(0,gravidade or workspace.Gravity)*Configuracao.AlturaUppercut),0) end
 if variante=="Downslam" then return horizontal*Configuracao.LimiteHorizontalVertical+Vector3.new(0,Configuracao.ImpulsoDownslam,0) end
 return horizontal*ConfiguracaoDash.VelocidadeLateral
end
return table.freeze(RegrasImpacto)

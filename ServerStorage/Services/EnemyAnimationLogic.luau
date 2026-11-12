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

local EnemyAnimationLogic = {}

export type AnimationState = "Idle" | "Walk" | "Attack" | "Death"
export type AnimationSet = {
	FolderName: string,
	Idle: string,
	Walk: string,
	Attack: string,
	Death: string,
	AttackHitTime: number,
	DeathDuration: number,
}

EnemyAnimationLogic.RequiredClips = table.freeze({ "Idle", "Walk", "Attack", "Death" })

-- Resolve o estado visual prioritário do inimigo a partir de vida, ataque e deslocamento, mantendo morte acima dos demais.
function EnemyAnimationLogic.SelecionarEstadoLocomocao(
	alive: boolean,
	attacking: boolean,
	moving: boolean
): AnimationState
	if not alive then
		return "Death"
	end
	if attacking then
		return "Attack"
	end
	return if moving then "Walk" else "Idle"
end

-- Decide se o impacto do ataque deve ocorrer agora, usando primeiro o marcador da animação e depois o tempo como fallback.
-- Impede disparos repetidos quando o mesmo ataque já produziu seu impacto.
function EnemyAnimationLogic.DeveDispararImpacto(
	alreadyFired: boolean,
	markerReached: boolean,
	elapsed: number,
	fallbackTime: number
): boolean
	return not alreadyFired and (markerReached or elapsed >= math.max(0, fallbackTime))
end

-- Verifica se uma definição de animações contém IDs e parâmetros válidos para todos os estados exigidos pelo inimigo.
function EnemyAnimationLogic.ValidarDefinicao(animationSet: AnimationSet): (boolean, string?)
	if animationSet.FolderName == "" then
		return false, "FolderName vazio"
	end
	for _, clipName in EnemyAnimationLogic.RequiredClips do
		local assetName = (animationSet :: any)[clipName]
		if type(assetName) ~= "string" or assetName == "" then
			return false, `{clipName} ausente`
		end
	end
	if animationSet.AttackHitTime < 0 then
		return false, "AttackHitTime negativo"
	end
	if animationSet.DeathDuration <= 0 then
		return false, "DeathDuration inválido"
	end
	return true, nil
end

-- Confirma que o catálogo possui as animações referenciadas e que a própria definição respeita o contrato esperado.
function EnemyAnimationLogic.ValidarCatalogo(
	monstersFolder: Instance,
	animationSet: AnimationSet
): (boolean, string?)
	local valid, reason = EnemyAnimationLogic.ValidarDefinicao(animationSet)
	if not valid then
		return false, reason
	end
	local folder = monstersFolder:FindFirstChild(animationSet.FolderName)
	if not folder or not folder:IsA("Folder") then
		return false, `pasta {animationSet.FolderName} ausente`
	end
	for _, clipName in EnemyAnimationLogic.RequiredClips do
		local assetName = (animationSet :: any)[clipName] :: string
		local asset = folder:FindFirstChild(assetName)
		if not asset or not asset:IsA("Animation") then
			return false, `{animationSet.FolderName}/{assetName} precisa ser Animation`
		end
	end
	return true, nil
end

return table.freeze(EnemyAnimationLogic)

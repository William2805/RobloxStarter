# Importação das animações de monstros

Cada monstro possui um FBX de modelo na pasta acima e quatro FBXs de animação nesta pasta: `Idle`, `Walk`, `Attack` e `Death`.

1. Importe primeiro o FBX de modelo com a escala automática do Roblox e confirme que o root recebido se chama `HumanoidRootPart`.
2. Importe os quatro clips usando o mesmo avatar/armature e publique-os para o criador proprietário da experiência.
3. Em Edit mode, execute `require(game.ServerScriptService.Dev.WorldBuilder).EnsureAnimationCatalog()`.
4. Preencha os IDs publicados nos objetos `Animation` em `ReplicatedStorage.Shared.Animations.Monsters/<Monster>`.
5. Mantenha os cristais como `Neon`, sem colisão; corpo, rosto e cristais devem permanecer vinculados ao mesmo rig.

O marcador `Hit` existe nas ações de ataque do Blender. O servidor também usa `AttackHitTime` como fallback, portanto um marcador perdido durante a publicação não impede o dano autoritativo.

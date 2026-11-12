# Cave remake — Blender e acabamento no Studio

As 11 malhas do FBX foram importadas pelo usuário com IDs de assets válidos. O acabamento e a integração foram feitos no **modo Edit**, com análise e execução pelo Astra. O Play desta versão fica a cargo do usuário.

## Arquivos e objetos

- `CaveRemake.blend`: fonte editável low poly.
- `CaveRemake.fbx`: 11 malhas consolidadas, 3.050 triângulos na geometria de base.
- `build_cave.py`: gerador reproduzível no Blender, seed 73.
- `geometry.json` e `validation.json`: geometria de referência e contagens do export.
- `studio_finish_manifest.json`: registro dos 80 BaseParts do template acabado, incluindo IDs das 11 malhas, transforms, cores, materiais e 11 luzes locais.
- `ServerStorage.Content.Props.Cave.CaveRemakeGeometry`: template final com malhas importadas, materiais, luzes e colisores.
- `Workspace.RUM_MVP.CaveSector.CaveRemake`: modelo aplicado no mapa.
- `ServerStorage.CaveRemakePreviews.CaveRemake_OriginalImport`: import original preservado.
- `ServerStorage.CaveRemakeOriginals`: decoração substituída, com atributos indicando os pais anteriores.

## Design e acabamento

Galeria com abóbada facetada, grupos de rochas/cristais e câmara final alargada com dois caminhos ao redor de uma formação central. A paleta usa azul-ardósia, teal e âmbar; o acabamento é realizado com cores e materiais do Studio e iluminação local. Foram adicionados 25 detalhes leves, incluindo três lanternas, incrustações no piso e núcleos dos pilares do santuário. Não há pacote de texturas de imagem/PBR incluído no FBX.

Os conectores continuam à esquerda em Z=-85/-165 e à direita em Z=-125. As coordenadas de design são relativas ao topo do piso da galeria: X/Y/Z do Roblox correspondem a X/-Z/Y no Blender. O trecho novo vai de Z=-45 a -280; o piso da câmara final tem 66 studs de largura. A importação desta sessão chegou cerca de 8,98 vezes maior e com X/Z invertidos; os transforms finais foram ajustados em relação à geometria de referência. Não use a escala inicial do import como tamanho de gameplay.

## Integração persistente

`ServerScriptService.Dev.CaveRemake.Apply(world)` clona o template, alinha seu pivô ao topo atual de `MainGallery.GalleryFloor` e arquiva a decoração antiga. `VisualExpansion.ApplyWorld` chama esse módulo, portanto futuros builds usam o template acabado quando ele está presente.

O módulo exige MeshIds válidos antes de substituir a galeria. O piso existente acompanha a cor/material de `Floor_Main`. Os prefixos `Floor_`, `Spire_` e `Collider_` definem colisão por padrão; os atributos booleanos `CaveRemakeSolid` e `CaveRemakeCanQuery` permitem exceções explícitas. Mantenha o template nas coordenadas de design com `WorldPivot` na origem. Para editar o visual permanentemente, ajuste também o template; mudanças feitas somente na cópia em Workspace não serão incorporadas a um rebuild.

## Validação e histórico

O acabamento final é conferido por inspeção de propriedades e imagens no modo Edit. Não se executa Play nesta etapa, por instrução do usuário. Teste movimentação, os três encontros, as duas rotas da câmara, colisões e aparência no cliente antes de publicar; salve o mapa pelo Studio.

A tentativa anterior de transferir EditableMesh diretamente pelo MCP não se replicou ao cliente. Ela foi revertida e substituída pela importação real do FBX. Os previews antigos em ServerStorage são apenas histórico, não templates publicados.

No teste anterior ao acabamento final, 13 testes passaram e quatro falharam em módulos de espadas/monstros não alterados por esta tarefa (`SwordEntityTest`, `WeaponDefinitionsTest`, `StoneGuardianBlueStyleTest`, `StoneBruteAnimationRigTest`). Essas falhas não foram diagnosticadas nesta tarefa. Nenhuma publicação do jogo foi realizada.

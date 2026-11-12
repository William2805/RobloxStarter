# Mineral Crawler — rig e animações

## Integração realizada no Roblox — 08/10/2026

O rig foi publicado por Open Cloud como asset `74721478802050` e integrado em
`ServerStorage/Content/Props/Creatures/CaveCrawler`. Os identificadores dos encontros,
loot e balanceamento foram preservados. O modelo anterior e seu catálogo estão em
`ServerStorage/BackupMineralCrawler_<timestamp>`; o pacote original fica em
`ServerStorage/MineralCrawlerImportado`.

| Clipe | AnimationId publicado |
|---|---|
| Idle | 129739489959810 |
| Walk | 89829219448641 |
| Attack | 101680450035522 |
| Death | 78284595207569 |

As Actions do `.blend` animado foram amostradas a 30 fps por
`converter_animacoes_roblox.py`. A transformação de coordenadas foi calculada a
partir das posições de referência dos 22 bones realmente importados, com erro
máximo de 0,000006 unidade. Os `.rbxmx` resultantes foram publicados como Animation
e recuperados pelo Studio para verificar conteúdo e durações.

O template usa escala 0,65, uma malha com skinning, Motor6D ligando-a ao
HumanoidRootPart e Humanoid com Animator. O marcador `Hit` está no quadro 20
(19/30 s). A IA continua autoritativa no servidor. A duração de morte é 2,2 s.
O bloqueio locomotor do ataque considera também a duração da trilha carregada.

O rig de edição existente `Workspace/RUM_AnimationImportRigs/AnimationRig_CaveCrawler`
foi atualizado no mesmo local e vinculado às sequências em `RBX_ANIMSAVES`.
`ServerStorage/AnimacoesMineralCrawler` contém os clipes recuperados da API.

O teste `CaveCrawlerRigTest` foi atualizado para o novo contrato: física,
texturas, hierarquia e cobertura dos 22 bones em todos os 235 quadros, durações,
loop, prioridades e impacto único. Passou em modo Edit. As quatro trilhas
carregaram no Animator com suas durações corretas. A pose de impacto foi
inspecionada visualmente, e a pose de referência foi restaurada.

Não foi iniciado Play nem executada compilação. Perseguição, colisão em movimento,
combate e percepção visual durante a partida ainda exigem teste em Play.
Salve o lugar no Studio para preservar os modelos: Script Sync sincroniza os
scripts, mas não esses objetos do Data Model.

Para reinstalar em uma cópia do lugar que ainda não contenha a integração,
execute em Edit após sincronizar os scripts:

```luau
require(game.ServerScriptService.Dev.ImportadorMineralCrawler).Instalar()
```

O importador reutiliza os assets publicados e não usa a chave de API. Ele recusa
uma segunda instalação sobre um template já integrado. O pacote original é
preservado; apenas a cópia de runtime perde o PackageLink e troca o
AnimationController pelo Humanoid exigido pela IA, evitando dois controladores.

Abra **MineralCrawler_Animated.blend**. A cena ativa é `Mineral Crawler | Animated`.
O modelo estático original está preservado na outra cena e no arquivo anterior.
A prévia permanece em modo sólido leve, com cores por vértice.

## Animações

| Action / FBX | Quadros a 30 fps | Duração | Loop | Movimento |
|---|---|---|---|---|
| Idle | 1–91 | 3,0 s | Sim | Oscilação sutil do corpo e olhar curioso; pés apoiados. |
| Walk | 1–37 | 1,2 s | Sim | Passada alternada em dois grupos de três patas, no lugar. |
| Attack | 1–40 | 1,3 s | Não | Preparação, elevação das patas dianteiras, avanço e impacto. |
| Death | 1–67 | 2,2 s | Não | Reação inicial, corpo cedendo, patas abertas e pose final mantida. |

O impacto ocorre no quadro **20**, a **0,633 s** do início de Attack.
Death mantém a pose a partir do quadro 49. Os marcadores no Blender são referências;
crie o marcador de evento correspondente no Studio se for sincronizar dano/efeitos.
Os GIFs de Attack/Death repetem apenas para comparação; os clipes não são cíclicos.

No Blender, selecione `MineralCrawlerRig`, escolha a Action na lista do Action Editor
e ajuste o intervalo conforme a tabela. Pressione Espaço para reproduzir.
As quatro trilhas NLA estão silenciadas para impedir mistura involuntária de ações.
As pedras usam pesos rígidos, sem esticar. Há 22 bones: Root, Body, Head, Crown e
três bones por pata (Upper, Lower, Foot). Cada vértice recebe peso 1 de um único bone;
Root fica na origem e não recebe pesos. A malha tem 2.788 triângulos e UV preservado.

## Importação no Roblox Studio

1. Importe **MineralCrawler_Rig.fbx** pelo importador 3D, preservando o rig e skinning.
   Este é um rig customizado de criatura, não um personagem R15.
2. Selecione o modelo importado no Animation Editor / Clip Editor.
3. No menu `⋯`, use a opção de importar animação de arquivo FBX e selecione
   `MineralCrawler_Idle.fbx`, `MineralCrawler_Walk.fbx`, `MineralCrawler_Attack.fbx`
   ou `MineralCrawler_Death.fbx`. Salve/publique cada animação separadamente.
4. Configure Idle/Walk como cíclicos e Attack/Death sem repetição. Prioridades
   sugeridas: Idle, Movement, Action e Action2, respectivamente.
5. Para execução sem Humanoid, utilize um `AnimationController` com `Animator`.
   Configure o controlador do jogo para manter a pose final de morte ou trocar
   pelo estado de cadáver. Dano, deslocamento e transições pertencem ao jogo.

Todos os FBXs compartilham o mesmo esqueleto, nomes e escala. Comece pelo arquivo
Rig e mantenha a mesma escala nos clipes. A caminhada é no lugar: o jogo move o NPC.
Velocidade de autoria aproximada: 0,681 unidades Blender/s antes da escala de
importação. Ajuste a velocidade da animação à velocidade real do NPC.

Os mapas de cor e rugosidade estão incorporados no FBX e também incluídos no ZIP.
Configure o brilho emissivo dos cristais no destino, se desejado.

## Verificação

Os cinco FBXs foram reimportados no Blender: 22 bones preservados, UV presente,
vértices com pesos e exatamente uma Action por FBX animado. Poses de início, meio
e fim foram comparadas com a origem. O importador do Blender infere conexões
entre bones; na verificação, `use_connect` foi restaurado para falso, como no rig
original, permitindo avaliar corretamente as translações do corpo.
Os relatórios JSON trazem as medições. A importação e a integração no Roblox
Studio foram realizadas conforme o registro acima; a validação em partida
ainda está pendente.

Fontes oficiais:
- https://create.roblox.com/docs/art/modeling/specifications
- https://create.roblox.com/docs/art/modeling/export-requirements
- https://create.roblox.com/docs/resources/beyond-the-dark/custom-characters
- https://create.roblox.com/docs/animation/using

## Reprodução

Abra o Blender estático original e execute `build_animations.py`; isso salva um
arquivo animado separado. Execute `export_animations.py` em segundo plano nesse
arquivo para exportar, verificar e renderizar prévias. `package_previews.py` monta
os GIFs e o ZIP a partir das renderizações (Python com Pillow).

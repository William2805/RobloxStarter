# Mina do Veio Perdido — 08/10/2026

A caverna nativa existente foi expandida no Studio com identidade de mina
abandonada: madeira, ferragens, trilhos, vagonetas, caixas, lanternas, tochas,
pilastras de ruínas e cristais. A entrada, as bases do hub, os três sockets
originais e a zona de extração foram preservados.

## Percurso

- Entrada original preservada, com rochas, portal de pedra e runa.
- Galeria superior com trilhos, iluminação quente e materiais de mineração.
- Primeira escadaria: 18 degraus, descida de 12 studs.
- Patamar com acesso à fornalha e corredor transversal.
- Segunda escadaria: 18 degraus, mais 12 studs de descida.
- Galeria inferior com ruínas e acesso ao santuário dos cristais.

O caminho muda de direção e chega 24 studs abaixo da galeria original. Há cinco
encontros ativos: os três anteriores continuam sorteados; `Encounter_04` usa
`StoneBrute`/`StoneArena`, e `Encounter_05` usa `CaveGuardian`/`CrystalDen`.
Os atributos `IdInimigoFixo` e `ModeloSalaFixo` são interpretados e validados pelo
servidor. Os marcadores EnemyAnchor, LootAnchor, RoomBounds e ReturnPoint continuam
nos templates das salas; as salas aparecem quando DungeonService inicializa.

## Assets gratuitos da Creator Store

| Adereço | Criador | Referência |
|---|---|---|
| Wooden Crate | Quenty | https://create.roblox.com/store/asset/182451181 |
| Dynamically Lit Lantern | EndorsedModel | https://create.roblox.com/store/asset/285454336 |
| Mine Cart | CrocsDrip | https://create.roblox.com/store/asset/9751482347 |
| Wall Torch | poohler | https://create.roblox.com/store/asset/2602712685 |

Os imports originais ficam em `ServerStorage/TriagemCreatorStoreMina`. As cópias
revisadas ficam em `ServerStorage/Content/Props/Cave/AderecosMina`, ancoradas e sem
scripts, prompts, sons ou vínculos de pacote. Cada lanterna/tocha mantém uma luz
local, de alcance máximo 24 studs, sem sombras. A estrutura principal foi criada
em Luau para permitir ajustes de layout, sem importar uma dungeon inteira.

## Persistência e recuperação

`ServerScriptService/Dev/ExpansaoMina.luau` gera
`Workspace/RUM_MVP/CaveSector/MinaAbandonada` e decora os três templates existentes.
HubRebuild aplica a expansão depois de reconstruir a caverna quando encontra o
catálogo AderecosMina. Não é necessário reconstruir o hub para usar esta versão.

O antigo fundo da galeria e MinimalDetails foram movidos para
`ServerStorage/BackupMina_<timestamp>`. O protótipo intermediário da expansão foi
preservado como `ServerStorage/MinaPrototipoArquivada`, sem tags de gameplay.
Os templates de salas receberam decoração adicional em `IdentidadeMina` e cores
de mina. Salve o lugar pelo Studio; Script Sync não serializa esses modelos.

### Correção da fachada

A primeira aplicação arquivou indevidamente toda a pasta MinimalDetails, que
também continha a fachada. Após o relato do usuário, 16 componentes originais da
entrada foram restaurados do backup, preservando suas posições e propriedades.
Os escoramentos, lanternas adicionais da rampa e a placa introduzidos pela expansão
foram movidos para `ServerStorage/AdicoesFrenteMinaArquivadas`.

O gerador agora atua somente a partir de Z local -45 da galeria. Ele mantém
MinimalDetails e arquiva apenas seus detalhes interiores, preservando a fachada
em futuras reconstruções. `ExpansaoMina.RestaurarFrente(mundo)` permite reparar
a primeira versão já aplicada. O interior, as salas e seus assets não foram
alterados nesta correção. ExpansaoMinaTest também verifica a presença do portal
original e que a expansão não acrescenta peças à frente.

## Validação

Em Edit, ExpansaoMinaTest passou: cinco sockets únicos, os dois chefes definidos,
36 degraus com desnível máximo 0,67 stud, piso e teto em 11 pontos de percurso,
adereços ancorados e ausência de código externo.

Em Play, DungeonConfigTest, HubLayoutTest e ExpansaoMinaTest passaram. As cinco
salas foram geradas nos níveis corretos. O personagem percorreu as duas descidas,
o corredor transversal, entrou no santuário e voltou à galeria superior. O
guardião perseguiu e aplicou dano. As alterações temporárias no personagem de
teste foram descartadas ao encerrar Play.

Também foi verificada a integração anterior do MineralCrawler: a criatura se
deslocou 11,84 studs em direção ao personagem, carregou Attack e animou 20 bones
no servidor e no cliente. CaveCrawlerRigTest foi corrigido para consultar os IDs
de mapas de SurfaceAppearance apenas em Edit, pois esses campos exigem capacidade
de plugin. O teste corrigido passou em Play.

Na execução automática inicial, 20 testes passaram e cinco falharam. Após a
correção acima, a falha do CaveCrawlerRigTest foi resolvida em execução isolada.
Continuam quatro falhas já documentadas antes desta expansão: SwordEntityTest,
WeaponDefinitionsTest, StoneGuardianBlueStyleTest e StoneBruteAnimationRigTest.
Os problemas dos catálogos de outros monstros não impedem a IA ou o dano, mas
seus clipes de animação ainda precisam de manutenção. Nenhuma publicação do lugar
foi realizada. O Studio foi devolvido ao modo Edit.

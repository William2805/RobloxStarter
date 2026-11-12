# Mina do Veio Perdido — kit Blender e rede de exploração

Kit autoral modelado no Blender 5.2 em 08/10/2026. As imagens fornecidas
orientaram a alternância entre túneis e espaços abertos e a leitura dos caminhos.
A geometria e a planta são próprias deste projeto.

## Fonte e integração

- `KitMina.blend`: nove módulos editáveis; `KitMina.fbx`: export publicado
  como Model `75389940873908`.
- `KitMina_Revisao.png`: prancha; `geometria.json`: dimensões e triângulos.
  O kit tem 2.100 triângulos, antes de distribuir cópias no mapa.
- `gerar_kit.py`: geração reproduzível no Blender, sem alterar outros blends.
- `enviar_kit.py`: upload Open Cloud usando `.env.local` sem exibir a chave.
- `importacao.json`: operação concluída, evita duplicar o upload.

Original: `ServerStorage.KitMinaBlenderOriginal`. Catálogo normalizado:
`ServerStorage.Content.Props.Cave.KitBlenderMina`. Malhas ancoradas reutilizam
os mesmos MeshIds e não têm colisão. Pisos, paredes e rampas usam colisores
simples. Materiais e luzes são ajustados no Studio.

`ServerScriptService/Dev/DiversidadeMina.luau` monta
`Workspace.RUM_MVP.CaveSector.RedeExploracao`. HubRebuild inclui a rede quando
o catálogo está disponível. Aplicar retorna a montagem existente sem duplicar.
Não reconstrua o hub apenas para atualizar scripts.

## Três percursos

1. Principal: trilhos, salas de inimigos e escadarias anteriores.
2. Oeste: ruínas, câmara circular âmbar e ligação ao patamar inferior por uma
   curva ao sul da fornalha, sem atravessar a arena.
3. Leste: jardim turquesa, rotunda e rampa ligada diretamente à galeria do
   santuário, permitindo evitar a segunda escadaria.

As duas câmaras ligam-se lateralmente à galeria principal perto de Z local
-235, permitindo trocar de percurso. Os caminhos convergem antes da rampa
original; a fachada e a zona de extração continuam únicas.

Câmara das Ruínas: 68 studs de diâmetro. Jardim dos Cristais: 76. Ambos ficam
8 studs abaixo da galeria superior e têm 26 studs de altura, sem invadir o
terreno acima. Os marcos centrais permitem passagem pelos dois lados.

## Preservação

As 16 peças da fachada em MinimalDetails são preservadas. Caixas Quenty e
vagonetas Crocs existentes mantêm posição; quatro caixas do mesmo catálogo
foram acrescentadas. Os cinco sockets e marcadores das arenas não foram movidos.

Paredes das novas bocas, extremidades subterrâneas da rampa, um esteio que
bloqueava o atalho e cristais anteriores feitos com blocos foram arquivados
em `ServerStorage/BackupConexoesMina_<timestamp>`. Revisões intermediárias
também ficam no ServerStorage, fora do mapa ativo.

Salve o lugar pelo Studio: Script Sync preserva código, mas não serializa
as malhas, os catálogos nem a montagem do mapa.

## Verificação

DiversidadeMinaTest verifica piso e passagem livre nas três rotas, com amostras
a cada dois studs, props preservados e malhas sem colisão. ExpansaoMinaTest
confere fachada, encontros e escadarias. A revisão visual ajustou cristais,
tetos e bocas. HubLayoutTest limita a nova composição a 1.800 peças visíveis
e 64 luzes locais sem sombras; isso não certifica desempenho em celulares.

A revisão das conexões ampliou os pisos além das paredes, sobrepôs as
fundações e fechou laterais e tetos atrás das malhas. A checagem agora cobre
as bordas das rotas, grades nas bocas das câmaras e as entradas das arenas
ativas. Em Play, os três percursos foram atravessados até a entrada original;
840 amostras nas cinco entradas de arenas não encontraram falta de piso.
DiversidadeMinaTest, ExpansaoMinaTest, HubLayoutTest e DungeonConfigTest passaram.
Na suíte geral, 22 testes passaram e quatro falhas anteriores permanecem em
SwordEntityTest, WeaponDefinitionsTest, StoneGuardianBlueStyleTest e
StoneBruteAnimationRigTest. Não houve publicação do lugar.

## Acabamento das emendas — revisão de 08/10/2026

`Dev/AcabamentoConexoesMina.luau` fecha os cantos das transições entre escadas,
patamares e vestíbulo, arquiva paredes exatamente duplicadas e separa pisos
coplanares sobrepostos por incrementos de 0,025 stud. Na montagem atual,
25 pisos foram ajustados (incluindo os três templates de arenas), com
deslocamento máximo de 0,075 stud. A referência da galeria não foi movida.
Foram acrescentados 16 fechamentos e arquivadas duas paredes duplicadas.

A pasta `Workspace.PreviaSalasMina` mostra as cinco arenas no editor, sem
tags de gameplay. DungeonService remove essa pasta antes de criar as salas
reais; prévias e salas ativas nunca coexistem. As primeiras três prévias usam
SmallGrotto apenas para representar o volume; suas salas continuam sorteadas
no Play. As duas arenas fixas preservam os modelos configurados.

AcabamentoConexoesMinaTest verifica paredes em diferentes alturas nas
transições, separação dos pisos, ausência de paredes duplicadas e o ciclo das
prévias. Passou em Edit e Play, assim como os quatro testes existentes do mapa.
A suíte geral passou 23 testes; as mesmas quatro falhas anteriores permanecem.
As 16 peças originais da fachada continuam com posição, tamanho e cor iguais
ao backup. A aplicação repetida não acumula deslocamentos nos pisos.

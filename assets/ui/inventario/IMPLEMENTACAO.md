# Inventário imersivo — cards de couro e bronze

Implementação na pasta vinculada ao Script Sync:
`C:/Users/willi/Documents/RobloxProjects/RobloxStarter`.

## Apresentação

- Três cards independentes: Espadas, Materiais e Cargas. A roda inicial foi substituída
  conforme a revisão do usuário e não é usada no jogo.
- Os cards são projetados a partir de posições ao lado do personagem. O mais próximo
  é menor, e o mais distante é maior. A projeção mantém os cards voltados para a câmera
  e permite cliques/toques nativos, sem objetos físicos adicionais no mapa.
- Na revisão de 11/11, as escolhas passaram a três faixas horizontais empilhadas,
  paralelas e inclinadas em −6°, mantendo o tema neutro de couro e bronze.
- A moldura usa nove recortes da textura publicada de 1024 × 1024, preservando os cantos.
  Cabeçalho, navegação, coleção e detalhes compartilham uma área de 720 × 520 com
  margens internas. A escala do popup é uniforme e adapta a composição em retrato.
- Distância da câmera: 8 studs na abertura e 10 na categoria, com correção de colisão.
  Em retrato, a categoria usa 14,5 studs e foco elevado para deixar o personagem abaixo
  do popup. Os cards respeitam as bordas da tela e reservam espaço para o personagem.
- A mochila aparece ao abrir, é apoiada aos pés e desaparece ao ser guardada.
- Abrir e guardar levam aproximadamente 1 segundo. Os popups usam transições de 0,25s.
- Selecionar VER demonstra a espada. EQUIPAR confirma a seleção no servidor.
- A animação de busca continua nas categorias de materiais e cargas. Ao demonstrar
  espadas, o personagem solta as mãos e assume a pose própria da espada.
- Fechar recolhe cards ou popup em direção à mochila e restaura a câmera e os controles.

## Autoridade e interrupções

- O servidor controla o estado InventarioAberto e exige 30 segundos sem combater.
- Somente dano confirmado entre dois jogadores diferentes renova o prazo para ambos.
  Golpes no vazio, habilidades sem acerto, bloqueios sem dano, parry, monstros e bonecos
  de treino não renovam o prazo. Um jogador que ainda não combateu pode abrir imediatamente.
- Demonstração exige posse da espada e sessão vigente. Não altera dados persistidos.
- Equipamento exige sessão pronta e continua usando as validações anteriores do serviço.
- Cada abertura tem uma versão; mensagens antigas não afetam sessões seguintes.
- Dano, morte, incapacidade, remoção do personagem e deslocamentos de teleporte encerram
  a apresentação. O inventário não concede invulnerabilidade.
- Movimento e combate são bloqueados no servidor; câmera e mouse são controlados no cliente.
- O painel de aprendizado aparece somente com diagnóstico de um elemental vivo no
  encontro atual do jogador, e some ao sair da sala, morrer ou encerrar o encontro.

## Blender e publicação

Os arquivos editáveis e as exportações estão em `assets/blender/inventario/`:

- `MochilaAventureiro.blend` e `MochilaAventureiro.glb`.
- `AnimacoesInventarioR6.blend` e cinco sequências `.rbxmx`.
- Renders estáticos `previa-*.png`, manifesto geométrico e `publicacao.json` com todos os IDs.
- Scripts de autoria e renderização entregues em patches explícitos.

A mochila tem corpo, tampa e alça separados: 396 triângulos na origem, importados como
8 MeshParts. Dimensões verificadas: aproximadamente 1,70 × 1,37 × 1,065 studs.
Ela está em `ReplicatedStorage.MochilaInventario`, fora do mapa.

O importador preservou a escala, mas perdeu as cores. A cópia no Studio recebeu as cores
convertidas de linear para sRGB, centralização do pivot e configuração sem colisão.
O GLB publicado é um pacote: essas correções ficam na cópia do Studio. Ao reinserir ou
atualizar o pacote, reaplicar `PrepararMochilaInventario.Aplicar()` em Edit.

Foram criados 9 assets: um modelo, cinco animações e três imagens (uma delas é a roda
descartada). Os cinco clipes receberam uma segunda revisão nos mesmos IDs, após o ajuste
da postura das pernas. Nenhuma imagem adicional foi criada pelo importador do GLB.

## Verificação e pendências

- Geometria, cores, escala, transparência dos PNGs e marcadores das animações conferidos.
- Prévia estática dos cards observada no Studio; os objetos temporários foram removidos.
- Análise sintática e formatação feitas com StyLua, sem compilar o projeto.
- `RegrasInventarioTest` cobre o prazo de 30 segundos, limite exato, jogador sem combate
  anterior e condições impeditivas. O teste foi adicionado, mas não executado.
- Não foi iniciado Play nem executada a suíte de testes.
- Na revisão de 11/11, o Studio já estava em Play iniciado pelo usuário, com módulos
  anteriores carregados no cliente. A sessão foi preservada. A revisão visual dos
  novos recortes, inclinação e enquadramento fica pendente de uma nova sessão após sync.
- As medidas do popup foram conferidas em oito resoluções, de 390 × 844 a 1920 × 1080,
  incluindo paisagem com pouca altura. Nenhum popup ultrapassa os limites da tela.
  Cabeçalho, navegação, coleção e detalhes têm áreas internas separadas.
- O Studio foi fechado pelo usuário durante a revisão. A sincronização final destes
  nove scripts precisa ser conferida após reabrir o projeto; nenhuma fonte foi enviada
  diretamente ao Data Model durante esta revisão.
- Pendentes em uma sessão de jogo autorizada: sincronismo completo mãos/mochila,
  demonstração/equipamento das espadas, fechamento sob dano, restauração após respawn,
  navegação por toque e composição em telas estreitas.

Os prompts integrais das imagens geradas com `image_gen` estão em `prompts.md`.

O patch `revisao-inventario.patch` reúne a comparação dos scripts com a cópia anterior
em `OneDrive/Desktop/RobloxStarter`; ele é um artefato de revisão, não precisa ser aplicado
na pasta ativa. Os 18 scripts foram conferidos diretamente no Studio, sem divergências.

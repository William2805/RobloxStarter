# Roube uma Masmorra — MVP 0.1

Fatia vertical jogável em Roblox/Luau:

`receber base → explorar caverna → derrotar guardião → carregar tesouro → disputar → depositar → gerar dinheiro → construir oficina → melhorar arma`

## Chave local do Roblox Open Cloud

Preencha `ROBLOX_CHAVE_API` no arquivo `.env.local` da raiz do projeto. Para definir o proprietário dos assets, preencha apenas `ROBLOX_ID_USUARIO` ou `ROBLOX_ID_GRUPO`. O arquivo `.env.example` contém o modelo sem credenciais.

O `.env.local` já é ignorado pelo Git e fica fora das pastas do Data Model sincronizadas com o Studio. Ele armazena texto simples: não compartilhe esse arquivo nem o inclua em arquivos ZIP do projeto. Não coloque a chave em scripts Luau, atributos de instâncias ou `ReplicatedStorage`.

Este arquivo não cria uma variável global automaticamente. Ferramentas locais de upload devem carregar a configuração em memória e enviar a chave somente no cabeçalho `x-api-key` das requisições HTTPS ao Roblox Open Cloud, sem exibir seu valor em comandos, logs ou respostas do chat. Nenhuma ferramenta de upload foi adicionada nesta preparação.

A API de assets aceita modelos exportados em FBX, GLTF e GLB; o arquivo `.blend` precisa ser exportado antes do envio. O upload não substitui a validação de escala, materiais, rig e a integração do modelo no Studio. Referência: [guia oficial de assets](https://create.roblox.com/docs/cloud/guides/usage-assets).

## Executar no Studio

1. Abra o lugar no Roblox Studio e mantenha o Script Sync ativo para `ServerScriptService`, `ReplicatedStorage` e `StarterPlayerScripts`.
2. Confirme que `Workspace.RUM_MVP` existe. Se precisar reconstruí-lo, execute uma vez no modo Edit:

   ```luau
   require(game.ServerScriptService.Dev.WorldBuilder).Construir()
   ```

   O builder prepara os catálogos na criação inicial e aplica `HubRebuild` ao mundo existente. Essa operação reconstrói a caverna nativa e reorganiza o hub; execute-a somente quando quiser reconstruir o mapa, nunca para aplicar alterações de scripts.

3. Pressione Play. No Studio, os dados usam o adaptador `StudioMemory`; em servidor publicado usam `RUM_PlayerData_v1_dev`.
4. Controles PC: equipe a espada e clique para executar o combo; use `Q` para esquivar, `I` para materiais e `E` nos prompts. No controle, a esquiva usa `ButtonB`; no mobile, use `ESQUIVA` e os prompts touch.

O bootstrap cliente fica em `ReplicatedStorage/Client` porque o Script Sync cria um `Script` com `RunContext=Client`. Em `StarterPlayerScripts` esse formato seria executado duas vezes.

## Contrato dos props

A caverna agora inclui a Mina do Veio Perdido, com dois níveis inferiores e cinco
encontros. Consulte [layout, assets e validação da mina](assets/blender/cave_remake/MINA_ABANDONADA.md).
O interior também inclui [kit Blender, câmaras circulares e três rotas de retorno](assets/blender/mina_modular/README.md).

Substitua os placeholders em `ServerStorage/Content/Props/{Bases,Cave,Creatures,Treasures,Equipment}` preservando:

- nome do modelo esperado;
- `PrimaryPart`;
- attachments usados pelo modelo;
- tags e atributos do objeto colocado no mundo;
- nomes estruturais como `HumanoidRootPart`, `OwnerSpawn`, `WorkshopPad` e `Pedestal_01`–`Pedestal_06`.

Tags principais: `BaseSlot`, `SafeZone`, `PedestalSlot`, `WorkshopPad`, `EncounterSocket`, `EncounterRoom`, `RoomBounds`, `EnemyAnchor`, `LootAnchor`, `ReturnPoint` e `CaveExtractionZone`.

### Espadas, orientação e efeitos

- Edite a geometria original em `assets/blender/expansion/RUM_ExpansionAssets.blend` e exporte `RUM_StarterSword.fbx` ou `RUM_UpgradedSword.fbx` somente quando a malha precisar mudar.
- Os modelos usados em runtime ficam no Studio em `ServerStorage/Content/Props/Equipment/StarterSword` e `UpgradedSword`. Preserve o nome, um `PrimaryPart` válido e pelo menos um `BasePart`.
- Ajuste dano, alcance, cooldown, rotação na mão, Highlight, Trail, partículas e luz em `ReplicatedStorage/Shared/Definitions/WeaponDefinitions.luau`. A Espada Inicial usa `+90°` em Y; a aprimorada ativa `FlipGripLongAxis` e `GripAtOppositeLongAxisEnd`. O servi?o de montagem detecta o eixo dominante do FBX, inverte a orientação e encaixa na mão o extremo oposto ao pivô. `GripInset` controla o recuo da mão em studs.
- Os keyframes continuam no Data Model em `ReplicatedStorage/Shared/Animations/Player/SwordAttacks/SwordCombo`; a reprodução fica em `ReplicatedStorage/Client/Animators` e a entrada do jogador em `ReplicatedStorage/Client/Controllers`.

### Monstros e animações

- O gerador reproduzível fica em `assets/blender/build_monsters_v2.py`. Ele preserva os modelos anteriores em `RUM_Monsters_Legacy` e substitui somente a coleção gerada `RUM_Monsters_V2`.
- Os modelos V2 e seus rigs ficam em `assets/blender/expansion/RUM_ExpansionAssets.blend`. Os FBXs de modelo são `RUM_CaveCrawler.fbx`, `RUM_StoneBrute.fbx` e `RUM_CaveGuardian.fbx`; os clips separados ficam em `assets/blender/expansion/animations`.
- Importe cada modelo para `ServerStorage/Content/Props/Creatures`, preserve `HumanoidRootPart`, acrescente `Humanoid` e defina o modelo como `PrimaryPart`. Publique os quatro clips para o mesmo criador da experiência.
- Execute `require(game.ServerScriptService.Dev.WorldBuilder).GarantirCatalogoAnimacoes()` em Edit mode para criar/migrar `ReplicatedStorage/Shared/Animations/{Player,Monsters}` sem reconstruir o mapa. Preencha os `AnimationId` de `Idle`, `Walk`, `Attack` e `Death` após a publicação.

## Organização do código

- `Services/MontagemArmasService` monta a Tool de arma a partir de `WeaponDefinitions` e de um modelo privado, incluindo empunhadura, soldas e efeitos. Retorna a ferramenta sem atribuir Parent e não mantém estado por jogador. `InventoryService` administra entrega, reconciliação e destruição das armas.
- `ServerScriptService/Services` coordena os sistemas autoritativos do jogo.
- `Services/ServicoCargas` controla os drops, prioridade de coleta, transporte vulnerável, queda, expiração e extração. É o único responsável por conectar `RequestTreasureInteraction`; encaminha a ação `Pedestal` ao serviço de pedestais.
- `Services/ServicoPedestais` valida posse da base, alcance e slot; coordena depósito, retirada, restauração e abertura. Cancela os acompanhamentos ao sair e ao encerrar. `Services/VisualizadorTesouros` monta modelos, efeitos e painéis, sem alterar perfis ou concluir aberturas. Ele segue a mesma localização dos auxiliares existentes, como `EnemyAnimator`.
- `Shared/Data/TransferenciasTesouros` prepara as coleções de inventário e pedestais sem modificar a origem. `DataService` aplica as duas coleções em uma operação em memória, depois da validação, e continua responsável pela persistência.
- `ReplicatedStorage/Shared/Config` contém configurações tipadas por sistema: ambiente, dados, jogador, combate, tesouros, dungeon e upgrades.
- `ReplicatedStorage/Shared/Definitions` contém catálogos de armas, inimigos, tesouros, raridades, tabelas de loot, salas e materiais. Use `ObterPorId(id)` para consultar uma definição e `ObterTodos()` para iterar a lista. Uma consulta desconhecida retorna `nil`; raridades expõem também `ObterOrdem()`.
- `ReplicatedStorage/Shared/Combat`, `Loot` e `Data` contêm regras de domínio. `Loot/LootRoller` sorteia recompensas; `Loot/TreasureEconomy` calcula renda, abertura e desmontagem. Os módulos continuam compartilhados, mas o servidor decide os resultados das ações.
- `ReplicatedStorage/Shared/Utils` contém funções genéricas: `Cooldown`, `NumberFormat` e `DeepFreeze`. As novas configurações e definições são congeladas recursivamente; balanceamento deve ser editado nas fontes, nunca alterado durante a partida.
- `ReplicatedStorage/Shared/Types` mantém os contratos de dados, incluindo o perfil V4. A reorganização não muda IDs persistidos nem o schema.
- `ReplicatedStorage/Shared/Animations` armazena assets; `Client/Animators` reproduz animações e `Client/Controllers` coordena entrada e efeitos locais.

Os consumidores importam diretamente os módulos específicos. O antigo `Shared.Config` ModuleScript foi substituído por uma pasta e os módulos de regras foram movidos; não há aliases dos caminhos antigos. Ao sincronizar, confirme a ausência dos antigos ModuleScripts, preservando `ClientBootstrap` com `RunContext=Client`.

## Autoridade e dados

- Dano, postura, cooldown, mana, coleta, depósito, renda e upgrades são decididos no servidor.
- Os Remotes de entrada aceitam apenas intenção e são validados no servidor: `RequestAttack`, `RequestAbility`, `RequestTreasureInteraction`, `RequestUpgrade`, `EstadoSalaChefe` e `EstadoInventario`. `Notify` vai só do servidor para o cliente. Argumentos, validação e intervalos de cada Remote estão em [docs/remotes.md](docs/remotes.md).
- Perfis usam `UpdateAsync`, chave `Player_<UserId>`, lock por `JobId`, lease de 120s, autosave a cada 60s e save no encerramento.
- Uma carga vulnerável cai ao sair, morrer ou quebrar postura. Até 100 cargas extraídas ficam seguras e persistentes no perfil V4, incluindo a renda individual sorteada uma única vez.
- A coleta reserva a carga e o jogador durante a entrega. A queda prepara o modelo antes de retirar a posse; uma falha nessa preparação mantém a carga transportada. A extração exige personagem vivo, zona marcada no Workspace e raiz dentro do volume da zona, com a margem existente de dois studs.
- Depósito e retirada validam slot inteiro, capacidade, identidade e ausência de GUID duplicado antes de alterar as coleções. Depois do commit, uma falha de apresentação é registrada sem desfazer a propriedade persistida. `ObterCargaTransportada` devolve uma cópia do registro, não o estado interno do serviço.
- Baús depositados bloqueiam o pedestal até o timestamp de abertura; somente relíquias no estado `Displayed` geram renda. A oficina custa 1.000 cash e desmonta cargas seguras em cinco materiais persistentes.
- Renda offline é limitada a 30 dias nas faixas 100%, 50%, 25% e 1%.

## Testes

Os testes puros executam automaticamente em Studio e publicam o resumo no Output:

- curva de renda offline;
- postura e cone de ataque;
- cooldowns;
- formatação compacta localizada (`K`, `MI`, `BI`, `T` e superiores);
- definições, orientação, construção e efeitos das espadas;
- loot em duas etapas, sete raridades, `Secret`, Luck e pesos de encontro 50/35/15;
- integridade dos catálogos, ordenação pública, referências e imutabilidade de tabelas aninhadas;
- variação de renda, limites de abertura, desmontagem e conclusão offline;
- migração V3→V4, materiais, inventário seguro, capacidade de slots e bloqueio de GUID duplicado.
- transferências sem alteração da origem, rejeição de slots inválidos, inventário cheio e GUID substituído;
- reservas de coleta, falhas de entrega e queda, extração repetida, prioridade e expirações antigas;
- abertura única por slot, cancelamento na saída e no encerramento, e renderização sem alteração dos dados;
- commit de depósito e retirada preservado diante de falhas de replicação.

Os novos testes de serviços usam cópias dos módulos e dependências simuladas, com relógio controlado. Podem ser chamados em modo Edit; seus objetos temporários são removidos ao terminar. Eles não substituem o teste integrado com um jogador real. O bootstrap prepara dados, mundo e inventário; inicializa pedestais e cargas; depois conecta os consumidores de combate e encontros. Na saída, solta a carga e cancela as aberturas antes de liberar inventário, perfil e base.

`ServerScriptService/IntegrationRunner.server.luau` valida combate, drop, queda, extração pela zona, abertura, renda, oficina e desmontagem; é entregue com `ENABLED=false`. Nunca o ative em produção.

## Configuração manual antes de publicar

O MCP não controla estas configurações do Creator Dashboard/Studio:

1. Salve o lugar com `Ctrl+S` para persistir o mapa gerado.
2. Renomeie a experiência/lugar para **Roube uma Masmorra**.
3. Mantenha a experiência privada.
4. Defina **Max Players = 10**.
5. Para validar DataStore, publique em ambiente privado e teste duas sessões, autosave, shutdown e reconexão.

Não armazene tokens, senhas ou segredos neste repositório.

# Remotes

Os 7 RemoteEvents são criados em `ServerScriptService/Bootstrap.server.luau` dentro de `ReplicatedStorage/Remotes`. Todo pedido do cliente é tratado como intenção: o servidor valida tipo, faixa, permissão e intervalo antes de agir.

- Intervalos mínimos por jogador: `ReplicatedStorage/Shared/Config/LimitesRemotes.luau`. Pedidos dentro do intervalo são descartados em silêncio.
- Número de sequência (anti-replay): `ReplicatedStorage/Shared/Utils/ValidarSolicitacao.luau`. Aceita inteiro em `[1, 1e9)` e exige valor estritamente maior que o último aceito.

| Remote | Direção | Handler no servidor | Intervalo (`LimitesRemotes`) |
|---|---|---|---|
| `RequestAttack` | Cliente → servidor | `CombatService` | 0,08 s (teto anti-spam) e anti-replay |
| `RequestAbility` | Ambos | `CombatService` e serviços de habilidade | `Dodge` 0,1 s, `AjustarDash` 0,1 s, `AjustarMiraAtaque` 0,03 s, `DefinirCorrida`/`DefinirAtaqueMantido`/`DefinirEspaco`/`DefinirBloqueio` 0,05 s (`false` nunca descartado); demais ações sem intervalo |
| `RequestTreasureInteraction` | Cliente → servidor | `ServicoCargas` | 0,15 s |
| `RequestUpgrade` | Cliente → servidor | `Bootstrap` | 0,5 s |
| `Notify` | Servidor → cliente | — | — |
| `EstadoSalaChefe` | Ambos | `DungeonService` | `SolicitarSalas` 1 s; `SalaPronta`, `Pronto`, `FalhaCarregamento` 0,5 s cada, por sala |
| `EstadoInventario` | Ambos | `ServicoInventarioEspadas` e `ServicoApresentacaoInventario` | 0,2 s (`FecharInventario` nunca é descartado) |

## RequestAttack

- Cliente → servidor: `direction` (Vector3), `solicitacao` (número de sequência).
- Validação: intervalo `RequestAttack` (0,08 s, descarte silencioso); `ValidarSolicitacao.ehNova`; `direction` finito via `CombatRules.direcaoEhFinita` (Vector3, magnitude entre 0,1 e 100000). Depois, `TentarAtaqueBasico` confere personagem, ação e arma equipada.
- Rejeição: o servidor responde em `RequestAbility` com `"AtaqueRejeitado", solicitacao`.

## RequestAbility

Argumentos: `abilityId` (string), `direction`, `modalidade`, `solicitacao`, `identificadorHabilidade`. Ações desconhecidas ou com tipo errado são descartadas.

| `abilityId` | Argumentos úteis | Validação no servidor |
|---|---|---|
| `HabilidadeEspada` | `direction`, `modalidade`, `solicitacao`, `identificadorHabilidade` | `ValidarSolicitacao.ehNova` em `ServicoHabilidadesEspadas`; direção finita |
| `Dodge` | `direction`, `modalidade`, `solicitacao` | Intervalo `Dodge`; `ehNova`; `TentarEsquiva` recusa com inventário aberto e, no ramo de ragdoll, valida personagem, carga, recarga, direção horizontal e modalidade |
| `AjustarDash` | `direction`, `modalidade` | Intervalo `AjustarDash`; `ServicoDash.AjustarDirecao` |
| `AjustarMiraAtaque` | `direction`, geração | Intervalo 0,03 s; `ServicoMiraAtaque.AjustarDirecao`: direção horizontal e geração correspondente |
| `DefinirCorrida` | `direction` (boolean) | Tipo boolean; intervalo 0,05 s, `false` nunca descartado; ligar exige personagem vivo e sem `Ragdoll`, `Atordoado` ou `Bloqueando` |
| `DefinirAtaqueMantido` | `direction` (boolean) | Tipo boolean; intervalo 0,05 s, `false` nunca descartado; ligar exige `PodeAgir` e arma equipada |
| `DefinirEspaco` | `direction` (boolean) | Tipo boolean; intervalo 0,05 s, `false` nunca descartado |
| `DefinirBloqueio` | `direction` (boolean) | Tipo boolean; intervalo 0,05 s, `false` nunca descartado |

Servidor → cliente (exemplos): `AtaqueRejeitado(solicitacao)`, `DashResposta(jogador, modalidade, tempoServidor, solicitacao, aceito, personagem)`, `AtaqueInterrompido(personagem, geracao)`, `HabilidadeEspada`, `EfeitoCombate`.

## MovimentoElemental (evento de `RequestAbility`, servidor → todos)

- Disparado com `FireAllClients("MovimentoElemental", modelo, plano)` por `CerebroCriatura:ExecutarPlano` e `PararMovimento`. Não há `OnServerEvent`: o cliente não envia nada por este evento.
- Argumentos: `modelo` (Model do elemental) e `plano` (`Types.PlanoMovimentoElemental`: `Identificador`, `Tipo` ∈ `Avanco | Recuo | Dash | Parar`, `Instante` (`GetServerTimeNow`), `Duracao`, `Pontos` (amostras a 30 Hz, `Pontos[1]` é a origem), `Olhar?`).
- Quem executa: o ocupante da sala, se for o dono da posse de rede (`ServicoPosseElemental`); os demais só recebem para efeitos. Sem ocupante válido, o servidor executa o plano por `AssemblyLinearVelocity`.
- Validação no servidor (não confia no cliente): a cada `IntervaloValidacao` (0,1 s) compara a posição real com `PlanoMovimento.Violou` (desvio horizontal > `ToleranciaPosicao` 3 studs com janela de latência do dono, altura > 3x a tolerância, velocidade horizontal > `ToleranciaVelocidade` x velocidade do plano + 2 studs/s) e com a arena (`Movimento:Dentro`). Violação ou saída da arena: o servidor retoma a posse, alinha à posição esperada e conta uma violação. Em `MaxViolacoes` (3) a posse fica com o servidor até o fim do encontro.
- Parâmetros: `Configuracao.MovimentoCliente` (`ConfiguracaoElemental`). O plano é recortado pela arena e pelas colisões antes de ser enviado (`MovimentacaoCriatura:Planejar`).

## RequestTreasureInteraction

- Cliente → servidor: `acao` (string) e `alvo`.
  - `"Pickup"` com `alvo` string de até 64 caracteres (identificador da carga).
  - `"Pedestal"` com `alvo` BasePart.
- Validação: tipo de `acao`; intervalo por jogador; distância, posse, perfil e estado da carga são conferidos em `TentarColetar` e `InteragirComPedestal`.
- Feedback ao jogador: `Notify`.

## RequestUpgrade

- Cliente → servidor: `upgradeId` (string). Só `"Workshop"` é aceito.
- Validação: tipo e valor exato; intervalo de 0,5 s; `WorkshopPad` da base do próprio jogador. O custo é cobrado em `UpgradeService:TentarComprarOficina` (dono, distância e saldo).
- Feedback: `Notify`.

## Notify

- Servidor → cliente: tabela `{ Kind: string, Text: string, Amount: number? }`. Recebido por `HudController.ExibirNotificacao`.
- Não possui `OnServerEvent`: o cliente não envia nada por este Remote.

## EstadoSalaChefe

- Servidor → cliente:
  - `Preparar(identificador, posicao, { Sala, Versao })`
  - `Antecipar(identificador, posicao, { Versao, Conteudo })`
  - `Estado(identificador, fase, prazo)`
  - `Cancelar`, `Concluir`, `Retornar`, `Limpar` (cada um com `identificador`)
- Cliente → servidor:
  - `"SolicitarSalas"`: intervalo de 1 s. Responde ao próprio jogador com `Antecipar` para cada arena preparada.
  - `"SalaPronta"` com `identificador` (string) e `versao`: intervalo 0,5 s por sala (chave `"SalaPronta:" .. identificador`); aceito só se a sala existe e a versao coincide com a arena preparada. Só salas existentes geram chave de cooldown.
  - `"Pronto"` e `"FalhaCarregamento"` com `identificador`: intervalo 0,5 s cada, por sala (chaves `"Pronto:" .. identificador` e `"FalhaCarregamento:" .. identificador`); aceitos só se a transferência do jogador tem o mesmo identificador e o personagem atual. Confirmações de outras salas carregadas em sequência não são descartadas.
- Ações desconhecidas não têm efeito.

## EstadoInventario

- Servidor → cliente: `Colecao(espadas, nivel)`, `Recusado(mensagem)`, `AberturaAutorizada(versao)`, `AberturaRecusada(mensagem)`, `FecharInventario(versao, imediato)`, `InventarioEncerrado(versao, imediato)`.
- Cliente → servidor (todas passam pelo intervalo de 0,2 s, exceto `FecharInventario`):
  - `"Solicitar"`: reenvia `Colecao`.
  - `"Equipar"` com `identificador` (string até 64 caracteres) e `versao` de sessão válida (`SessaoValida`). Passa por `PodeTrocarArma` e `SelecionarEspada`. Recusa com `Recusado`.
  - `"AbrirInventario"`: checagens de vida, chão, ação atual, impedimentos e tempo desde o último combate (`Regras.PodeAbrir`).
  - `"FecharInventario"` com `versao`: só encerra se a versão coincidir com a sessão ativa.
  - `"DemonstrarEspada"` com `versao` e `identificador` opcional (string até 64 caracteres, que precisa existir na coleção do jogador): exige sessão pronta e intervalo de 0,15 s.

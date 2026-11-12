# Validação da reorganização de Shared

## Montagem de armas — 11 de outubro de 2026

`Services/MontagemArmasService.MontarArma` substitui a classe `Entities/Sword` e retorna diretamente uma `Tool` sem Parent. `InventoryService` mantém registros de ferramenta e definição; entrega, reconciliação, consulta e limpeza continuam sob sua responsabilidade. O módulo antigo e a pasta vazia foram retirados após a migração dos consumidores. Não foram alterados os catálogos, modelos ou parâmetros de combate.

Seis módulos passaram em **Edit**: `MontagemArmasServiceTest`, `InventoryServiceArmasTest`, `ServicoCargasTest`, `ServicoPedestaisTest`, `DataServiceTransferenciasTest` e `TransferenciasTesourosTest`. O Output foi conferido; os avisos de falha simulada pertencem aos cenários negativos dos testes de tesouros.

O teste de montagem substitui `SwordEntityTest`: valida os presets atuais, uma cópia da definição com trilha habilitada, proprietário, tags, soldas, empunhadura, fallback de PrimaryPart, modelos inválidos e preservação do modelo original. A duração da trilha é comparada com tolerância numérica devido à precisão da propriedade Roblox. O teste de inventário usa cópias dos serviços e um jogador simulado para conferir reconciliação idempotente, remoção de duplicatas, troca de nível, reconstrução de ferramenta removida, consulta autoritativa e limpeza repetida.

Não foram executados Play, compilação ou publicação. O teste integrado permanece desativado. A rodada foi restrita aos módulos relacionados à mudança; as demais divergências de presets e assets registradas abaixo não foram reavaliadas. Os resultados anteriores permanecem como histórico.

Data: 7 de outubro de 2026.

## Refatoração dos serviços de tesouros — validação atual

Implementados `Services/ServicoCargas`, `Services/ServicoPedestais`, `Services/VisualizadorTesouros` e `Shared/Data/TransferenciasTesouros`. Bootstrap, combate, inimigos e IntegrationRunner usam os novos módulos. O antigo TreasureService foi removido porque suas responsabilidades foram integralmente transferidas; não há fachada ou alias de compatibilidade.

Os módulos e consumidores foram atualizados no Data Model em **Edit**. A busca nos scripts ativos não encontrou referências ao módulo antigo, que também não existe mais no repositório. O bootstrap cliente mantém `RunContext=Client`, e o IntegrationRunner permanece com `ENABLED=false`.

Foram executados **23 módulos de teste em Edit: 19 aprovados e 4 reprovados**. Os quatro reprovados são as divergências preexistentes de SwordEntityTest, WeaponDefinitionsTest, StoneGuardianBlueStyleTest e StoneBruteAnimationRigTest descritas abaixo. HubLayoutTest não foi executado nesta rodada, pois depende do bootstrap da partida e da zona criada durante a inicialização.

Os quatro novos módulos passaram:

| Teste | Cobertura |
|---|---|
| TransferenciasTesourosTest | Preparação sem mutação da origem; slot inválido ou ocupado; GUID duplicado ou substituído; recompensa desconhecida; baú ainda abrindo; inventário cheio; preservação da renda. |
| ServicoCargasTest | Personagem morto ou derrubado; falha de entrega; reserva da carga e do jogador; cópia da consulta; falha na preparação da queda; bloqueio de coleta; zona inválida ou distante; extração recusada ou repetida; falha de apresentação após commit; prioridade; expiração antiga e encerramento; único vínculo remoto após reinicialização. |
| ServicoPedestaisTest | Depósito e retirada; slot inteiro e personagem válido; uma abertura por slot; identidade do GUID; cancelamento na saída e no encerramento; renderização no futuro sem concluir a abertura; preservação da renda. |
| DataServiceTransferenciasTest | Commit das duas coleções; rejeição sem mudança da origem; falha de replicação sem desfazer a transferência; retirada repetida recusada. |

Os testes de serviços usam cópias dos módulos, dependências simuladas, perfis de memória e um relógio controlado. Objetos temporários são removidos mesmo quando uma asserção falha. Avisos contendo “falha … simulada” são esperados: verificam que uma falha visual não perde nem duplica a propriedade da carga.

Nesta etapa **não foram executados Play nem comandos de compilação do projeto**. O fluxo com jogador real, física da extração, hotbar, HUD e teste integrado completo permanece pendente de Play. Esta execução não comprova esses comportamentos nem substitui a análise de tipos do Studio. Não foram modificados modelos, animações, balanceamento, schema V4 ou o mapa persistente.

As verificações de compilação e a execução anterior de Play nas seções seguintes pertencem à reorganização anterior de Shared.

## Verificações concluídas

- Os 90 arquivos Luau compilam sem erros de sintaxe com `luau-compile` 0.740. Essa verificação não substitui análise de tipos com as definições do Roblox nem testes de gameplay.
- Os testes existentes de cooldown e renda offline passaram no CLI Luau, sem iniciar Roblox Studio em Play.
- O congelamento profundo passou nos casos de tabela aninhada, pai já congelado, referências compartilhadas, ciclo, chamada repetida e rejeição de mutação.
- A comparação estática com o Config original confirmou a preservação das configurações de dados, jogador, combate, upgrades e tesouros; pesos de transporte; definições de inimigos e tesouros; raridades; pools de loot; salas e sua ordem. As raridades receberam somente o campo adicional `Id`.
- Os imports especializados apontam para arquivos existentes; não restaram imports dos antigos módulos de regras em Shared nem do Config agregado.
- O teste integrado permanece desativado (`ENABLED = false`). Não houve publicação ou alteração intencional de mapa, modelos ou balanceamento.

## Resultado da execução anterior no Studio

Antes da orientação para deixar o Play com o usuário, o runner registrou **15 testes aprovados e 5 falhas**. LootRollerTest e DefinitionCatalogTest passaram; servidor e cliente inicializaram. Esses resultados são anteriores aos últimos ajustes e não representam uma nova execução.

| Teste | Evidência e situação |
|---|---|
| SwordEntityTest | Exige SwordTrail, mas a definição atual da espada aprimorada tem TrailEnabled=false. O preset foi preservado. |
| WeaponDefinitionsTest | Exige rotação de +90° em X, enquanto a definição atual usa +90° em Y. O preset foi preservado. |
| StoneGuardianBlueStyleTest | Exige ChestGemRecess dentro do estilo do StoneBrute; o objeto não está presente no template inspecionado em Edit. |
| StoneBruteAnimationRigTest | Exige quatro sequências no contêiner referenciado por AnimSaves; esse contêiner está vazio na inspeção em Edit. |
| HubLayoutTest | A zona de extração não existe na cena em Edit e pode ser criada pelo bootstrap. O teste foi ajustado para aguardar RUM_Ready por até 15 segundos, evitando verificar as tags antes da inicialização. A correção ainda não foi executada em Play. |

Os presets e assets relacionados às quatro primeiras falhas não foram modificados para fazer os testes passarem. O ciclo integrado completo, a correção do teste do hub e a verificação visual dos controles continuam pendentes de execução no Studio.

## Como verificar no Studio

1. Confirme a sincronização: Shared.Config deve ser Folder, as regras devem estar em Combat/Loot/Data e ClientBootstrap deve manter RunContext=Client.
2. Inicie Play e confira o resumo `[RUM Test]` no Output. As quatro divergências de presets/assets acima ainda podem aparecer.
3. Para executar o teste integrado em uma sessão de desenvolvimento, habilite temporariamente o marcador ENABLED do IntegrationRunner. Ele movimenta o jogador e consome os itens usados na validação; execute com o perfil de memória do Studio.
4. Confira `[RUM Integration]` e restaure ENABLED=false após a validação. Não habilite esse teste em produção.

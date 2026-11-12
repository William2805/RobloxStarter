# Validação do aprendizado tático — 5 de novembro de 2026

Implementação na pasta sincronizada:
`C:\Users\willi\Documents\RobloxProjects\RobloxStarter`.

## Resultado

Foram aprovados **42 cenários novos e cinco suítes de regressão**, em Edit,
usando cópias isoladas dos módulos sincronizados. Os recipientes temporários
foram removidos depois de cada execução. Não houve Play, comando de compilação
do projeto, reprodução de animações ou reconstrução do mapa.

| Suíte nova | Cenários aprovados |
| --- | ---: |
| AprendizadoElementalTest | 10 |
| ObservadorElementalTest | 7 |
| EstrategiasElementalTest | 7 |
| DiagnosticoAprendizadoElementalTest | 4 |
| CerebroAprendizadoEditTest | 8 |
| ExecutorAprendizadoEditTest | 4 |
| SimulacaoAprendizadoElementalTest | 2 |

Regressões aprovadas: `ElementalRegrasTest`, `ElementalPosDashTest`,
`AtaquesElementalEditTest`, `ApresentacaoElementalEditTest` e `CicloChefeEditTest`.
O último teve sua preparação corrigida para simular a conclusão da pré-carga,
sem executar o carregamento real de animações.

Os cenários verificam desconto temporal, estados terminais, exploração, empates,
filtragem das opções, percepção atrasada, limpeza da memória, interrupções,
callbacks antigos, dano letal, resultados únicos por golpe, encadeamento do dash
e bloqueio de diagnóstico fora do Studio.

## Simulação determinística

O ambiente sintético disponibiliza quatro opções comuns aos controladores:
atacar, flanquear, guardar e reposicionar. A opção favorável recebe +1 e as
demais −1. Após 160 atualizações por fase, são avaliadas 80 decisões sem atualizar
Q. As duas políticas usam geradores independentes com a mesma semente de avaliação.
A memória Q é mantida entre as duas fases desta simulação para testar adaptação
à inversão dos resultados dentro de um mesmo encontro.

| Fase | Opção favorável | Semente | Escolhas favoráveis aprendidas | Escolhas favoráveis anteriores | Retorno aprendido | Retorno anterior |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Atacar | 528 | 74/80 | 32/80 | +68 | −16 |
| 2 | Flanquear | 529 | 73/80 | 17/80 | +66 | −46 |

Esses resultados demonstram atualização e adaptação de preferências no ambiente
controlado. Não medem a probabilidade de vitória contra jogadores nem provam o
balanceamento do combate real.

## Formatação e sincronização

- `stylua --check --verify .`: aprovado.
- As 19 fontes alteradas foram comparadas com o Data Model por tamanho e checksum,
  normalizando finais de linha e espaços finais: nenhuma divergência.
- O bootstrap permaneceu em `ReplicatedStorage/Client`, com `RunContext=Client`.
- O painel só é iniciado no Studio e o servidor limita os resumos a um envio a
  cada 0,5 s por controlador, exclusivamente ao ocupante.
- O diff completo está em `qlearning-elemental.patch`, na raiz do projeto.

O Output foi consultado. Ele contém mensagens anteriores de acesso a assets e o
registro da tentativa inicial de testes antes da retomada do Script Sync, quando
o módulo de apoio ainda não tinha sido recebido. A rodada final usou as fontes
sincronizadas e aprovou todas as suítes acima.

## Avaliação pendente

A aparência do painel em partida, a legibilidade durante o combate e o
balanceamento contra jogadores dependem de uma sessão de Play explicitamente
solicitada. Uma luta curta pode produzir poucas experiências para uma adaptação
visível. A memória não é compartilhada nem persistida entre encontros.

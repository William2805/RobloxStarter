# Funcionamento do cérebro do elemental

Este documento descreve o código implementado, incluindo os limites atuais. O
elemental usa Q-learning tabular para aprender o retorno de estratégias durante
cada luta. Movimento, animações e validações continuam organizados em estados.
Cada encontro começa sem preferências aprendidas e descarta a memória ao terminar.
Não há rede neural, treinamento externo ou aprendizado persistente.

A finalidade da IA é adaptar a escolha de estratégias aos resultados do combate
e ao comportamento recente observado do jogador. Q representa retorno esperado;
não representa uma porcentagem de sucesso. Consulte a seção 13 para o algoritmo,
as recompensas e o roteiro de demonstração acadêmica.

## 1. Quem faz o quê

### Apresentação e interrupção dos ataques

Cada golpe do elemental mantém uma aura branca no corpo inteiro; no m4, a aura
e os avisos das duas mãos ficam vermelhos. O cliente usa o efeito escolhido
`Workspace.ataque`, copiado sem modificar o mostruário para
`ReplicatedStorage.EfeitosCombateKit.AtaqueElemental`. O preparador
`ServerScriptService/Dev/PrepararAtaqueElemental.luau` faz essa cópia de maneira
idempotente e integra a instalação do elemental.

O aviso na mão dispara 0,5 s antes do impacto: em 7/30 s para m1–m3 e em 20/30 s
para m4. O flash dura 0,15 s e acompanha o centro dos quatro ossos da mão;
textura e tamanho do efeito escolhido são preservados. A esfera antiga foi
substituída pelo emissor. O realce de parry continua independente da aura.

O evento `EfeitoElemental` mantém seus argumentos anteriores e acrescenta o nome
do golpe e um identificador de apresentação. O horário absoluto do servidor
desconta o atraso de recepção; flashes vencidos e eventos duplicados não recriam
efeitos. `EncerrarAtaque` limpa apenas a apresentação correspondente. A limpeza
também ocorre no fim da etapa, na morte e na remoção do modelo.

Se o alvo ultrapassar os 8 studs de alcance durante um golpe, o servidor marca
o abandono do restante do combo. O golpe atual termina com sua animação, avanço
e hitbox normais; voltar ao alcance não desfaz a marca. Ao terminar, o executor
encerra efeitos e registros de parry, libera a decisão da IA e mantém a recarga
de 1 s para outro combo. Morte, remoção, ausência da raiz ou alvo inválido ainda
cancelam imediatamente. O alcance de dano não foi ampliado.

Testes isolados em Edit: `AtaquesElementalEditTest` e
`ApresentacaoElementalEditTest`. Eles usam relógio e atualização controlados,
sem iniciar Play ou reproduzir animações. A aparência em movimento permanece
pendente de validação com reprodução autorizada.

Os caminhos abaixo partem da raiz do projeto.

| Arquivo | Responsabilidade |
| --- | --- |
| `ServerScriptService/Services/EnemyService.luau` | Criar encontro, selecionar alvo autorizado, receber dano, morrer e entregar saque. Encaminha apenas CaveGuardian ao novo cérebro. |
| `Services/Criaturas/CerebroCriatura.luau` | Manter memória individual, observar o jogador, atualizar agressividade e coordenar ações. |
| `Services/Criaturas/AprendizadoElemental.luau` | Manter valores Q, escolher por epsilon-greedy e atualizar experiências. |
| `Services/Criaturas/ObservadorJogadorElemental.luau` | Classificar situações usando apenas observações atrasadas e histórico recente. |
| `Services/Criaturas/EstrategiasElemental.luau` | Coordenar etapas, duração e atribuição de recompensa a uma estratégia. |
| `Services/Criaturas/ConfiguracaoAprendizadoElemental.luau` | Configurar aprendizado, repertório e recompensas, somente no servidor. |
| `Services/Criaturas/DiagnosticoAprendizadoElemental.luau` | Restringir diagnóstico ao Studio e limitar os envios ao ocupante. |
| `Services/Criaturas/ComportamentoElemental.luau` | Preservar o controlador anterior para comparação e regressões; não decide a IA atual. |
| `Services/Criaturas/ExecutorAcoesCriatura.luau` | Executar combo e dash, controlar exclusividade, tempos, hitboxes e cancelamento. |
| `Services/Criaturas/MovimentacaoCriatura.luau` | Andar, orientar, avançar, impulsionar e avaliar flancos sem atravessar obstáculos. |
| `Services/Criaturas/ServicoParry.luau` | Guardar e consumir bônus por jogador, criatura e combo. |
| `Services/Criaturas/PreparadorModeloElemental.luau` | Normalizar a escala interna do FBX sem alterar o tamanho físico do chefe. |
| `Services/EnemyAnimator.luau` | Carregar clipes, definir prioridade e controlar reprodução. |
| `Services/CombatService.luau` | Validar impacto, invulnerabilidade, orientação, parry, bloqueio e dano efetivo. |
| `Services/ServicoHitboxes.luau` | Consultar volumes de acerto e impedir contato repetido no mesmo golpe. |
| `ReplicatedStorage/Shared/Combat/RegrasElemental.luau` | Cálculos puros de agressividade, perfil, escolha e bônus. |
| `ReplicatedStorage/Shared/Config/ConfiguracaoElemental.luau` | Valores de comportamento e combate que podem ser ajustados. |
| `ReplicatedStorage/Shared/Config/CatalogoElemental.luau` | IDs, durações, curvas de Root e posições autorais dos punhos em studs. |
| `ReplicatedStorage/Client/Controllers/ControladorElemental.luau` | Realces, luz nas mãos, pré-carga e indicação visual do bônus. |
| `ReplicatedStorage/Client/UI/PainelAprendizadoElemental.luau` | Mostrar diagnóstico recolhível exclusivo do Studio, sem comandos de aprendizado. |

Decisões, movimento e dano são do servidor. O cliente apresenta o resultado.

```mermaid
flowchart TD
    E[EnemyService: encontro e alvo] --> C[CerebroCriatura]
    O[Observações atrasadas do jogador] --> C
    R[Resultados confirmados do combate] --> C
    C --> OJ[Observador: situação e padrão recente]
    OJ --> Q[Aprendizado: valores Q por situação e estratégia]
    Q --> P[Estratégias: etapas e revalidação]
    R --> P
    P -->|experiência concluída| Q
    P --> X[ExecutorAcoesCriatura]
    P --> M[MovimentacaoCriatura]
    X --> M
    X --> A[EnemyAnimator]
    X --> H[ServicoHitboxes]
    H --> I[CombatService: impacto detalhado]
    I --> R
    X --> V[Cliente: apresentação]
```

## 2. Memória de uma criatura

`Cerebro.Novo(estado, dependencias)` cria um controlador para um único modelo.
Cada encontro tem suas próprias tabelas, gerador de sorteio e prazos.

| Campo | Significado |
| --- | --- |
| `EstadoEncontro` | Referência ao estado mantido pelo EnemyService: modelo, definição, ocupante, sala, vida e referências do encontro. |
| `Modelo`, `Definicao`, `Animador` | Modelo, parâmetros da criatura e controlador de animações. |
| `Dependencias` | `ObterAlvo`, `ValidarAlvo`, `Resolver` e remoto de apresentação injetados pelo servidor. |
| `Estado` | Nome da atividade atual. |
| `Agressividade` | Pontuação entre −1 e 1, inicialmente zero. |
| `Recompensa` | Soma temporária dos resultados ainda não aplicados à agressividade. Não é moeda nem saque. |
| `AtualizacaoRecompensa` | Instante da última atualização da pontuação. |
| `ProximoCombo`, `ProximoDash` | Instantes a partir dos quais as ações podem ser usadas. |
| `ProximaDecisao` | Campo legado de compatibilidade do executor; a duração das etapas é controlada por Estrategias. |
| `AtordoadoAte` | Prazo de stun. Novos danos fora do combo atualizam para agora + 1 s. |
| `Observador` | Amostras dos últimos quatro segundos, parries confirmados e defesa contínua observada. |
| `AlvoAprendizado`, `JogadorAprendizado` | Personagem e jogador associados à memória individual desta luta. |
| `Aprendiz`, `Estrategias` | Valores Q, últimas 20 atualizações e estratégia em execução. |
| `ContextoAtual` | Situação percebida, opções disponíveis e referências físicas válidas. |
| `Relogio` | Relógio do servidor, injetável nos testes determinísticos. |
| `Sorteio` | Gerador aleatório exclusivo desta instância. |
| `Escala`, `Trajetorias` | Conversão de autoria e posições dos punhos usadas nas hitboxes. |
| `Movimento`, `Executor` | Componentes que executam as decisões. |
| `Encerrado` | Torna a destruição idempotente. |

Os prazos de gameplay usam `os.clock()` no servidor. Os sinais enviados ao cliente
usam `Workspace:GetServerTimeNow()`. Esses dois relógios não devem ser misturados.

## 3. Ciclo de vida e estados

1. `EnemyService:CriarEncontro` clona CaveGuardian e normaliza sua escala canônica.
2. Preserva vida, dano, loot e contrato da sala; atribui a simulação ao servidor.
3. Cria `EnemyAnimator`, registra morte e inicia `ExecutarIA`.
4. Para CaveGuardian, `ExecutarIA` cria `Cerebro.Novo` e chama `Executar`.
5. O cérebro carrega os 20 clipes e aguarda pré-carga e durações válidas, com limite
   configurado de 20 s. Uma falha marca `FalhaAnimacoes` e impede a ativação normal.
6. Com os clipes prontos, marca `AnimacoesElementalProntas`. A ativação do encontro
   exige essa confirmação e a entrada autorizada do ocupante.
7. Reproduz `Inicio_Combate`, de 7 s. Um dano fora do combo pode interromper essa entrada.
8. Passa ao ciclo de observação e decisões até morrer ou encerrar o encontro.

| Estado | Comportamento |
| --- | --- |
| `Entrada` | Carregamento, espera do ocupante e clipe de apresentação. |
| `Observando` | Aguardando a próxima ação válida; também usado após dash sem ataque possível. |
| `Aproximando` | Caminha ou corre em direção ao alvo. |
| `Reposicionando` | Recua ou se desloca lateralmente enquanto olha para o jogador. |
| `Combo` | Executa m1 → m2 → m3 → m4 sem interrupção por dano. |
| `Bloqueando` | Para, olha para o alvo e mantém guarda frontal. |
| `Dash` | Percorre o flanco escolhido com impulso físico. |
| `Recuperacao` | Terminou o combo; não pode começar outro até `ProximoCombo`. Pode decidir outras ações permitidas. |
| `Atordoado` | Interrompe a ação e espera `AtordoadoAte`. |
| `Morto` | Controlador encerrado; a animação de morte é solicitada pelo EnemyService. |

Os nomes são campos de estado, não classes separadas. A exclusividade de combo e
dash é garantida por `Executor.Ativo`, conexões próprias e cancelamento.

## 4. Observação, reação e frequência

O laço observa aproximadamente a cada **0,1 s**. Ele seleciona um jogador vivo,
dentro da sala, fora de zona segura e compatível com o ocupante do encontro.

Cada observação guarda instante, jogador, personagem, distância, bloqueio e ataque
autorizado no servidor. O cérebro só usa amostras com pelo menos **0,2 s**. Parries
também só entram na classificação após esse atraso. Não lê entradas futuras do
jogador. Trocas ou perda de alvo descartam a experiência incompleta e toda a
memória aprendida, sem registrar vitória ou derrota.

Observação a 10 Hz não significa sortear uma ação nova em todos esses ciclos:
as etapas livres duram **0,6 s**, e ações exclusivas continuam até terminar ou
cancelar. A estratégia tem no máximo oito segundos e revalida suas etapas.
Observações continuam sendo coletadas durante combos e stun. Combo, deslocamento
do dash e hitboxes têm atualização por `Heartbeat`, separada desse laço.

Sem alvo válido, o elemental volta diretamente ao `EnemyAnchor` com caminhada ou
fica em Idle quando está próximo. Atualmente isso não usa busca de caminho com
`PathfindingService`; um obstáculo pode impedir o retorno direto.

## 5. Controlador anterior: referência de comparação

O módulo `ComportamentoElemental` continua disponível para os testes e a comparação
da simulação. O cérebro atual não chama `Comportamento.Decidir`. A seleção atual é
feita por `AprendizadoElemental` e `EstrategiasElemental`, descritos na seção 13.
As regras e tabelas desta seção documentam exclusivamente o controlador anterior.

Assinatura: `Decidir(valor, distancia, podeCombo, podeDash, sorteio)`.

1. `Regras.ObterPerfil` transforma a agressividade em perfil.
2. Obtém a distância ideal desse perfil.
3. Se a distância supera ideal + 3 studs, retorna `Aproximar` imediatamente.
4. Caso contrário, monta as ações disponíveis e usa `Regras.EscolherAcao`.

| Perfil | Condição | Distância ideal |
| --- | --- | --- |
| Agressiva | pontuação > 0,25 | 6 studs |
| Neutra | entre −0,25 e 0,25, inclusive | 9 studs |
| Defensiva | pontuação < −0,25 | 13 studs |

| Ação | Disponibilidade |
| --- | --- |
| Aproximar | Distância > 7,5 studs. |
| Combo | Recarga encerrada, visão válida e distância ≤ 8 studs. |
| Dash | Defesa observada suficiente, recarga do dash, combo disponível até a chegada e trajeto seguro. |
| Bloqueio | Disponível para uma decisão livre. |
| Reposicionar | Disponível para uma decisão livre. |

Pesos atuais:

| Perfil | Aproximar | Combo | Bloqueio | Reposicionar | Dash |
| --- | ---: | ---: | ---: | ---: | ---: |
| Agressiva | 5 | 7 | 1 | 2 | 5 |
| Neutra | 3 | 4 | 3 | 3 | 3 |
| Defensiva | 1 | 2 | 6 | 5 | 2 |

Peso não é porcentagem fixa. Ações indisponíveis saem da soma. `EscolherAcao`
ordena os nomes, soma pesos válidos e encontra o intervalo correspondente ao sorteio.
Isso permite testar as escolhas com números fixos, sem depender de aleatoriedade.

Exemplo: neutro, a 6 studs, com combo disponível e sem dash. Aproximar está fora
da lista. A soma é 4 + 3 + 3 = 10: combo 40%, bloqueio 30%, reposicionamento 30%.
Se o dash ficar disponível, a soma vira 13 e essas probabilidades mudam.

## 6. Agressividade legada e movimentação

Este acumulador permanece separado da recompensa do Q-learning. Ele influencia a
distância ideal e a apresentação da movimentação, sem determinar os pesos da
escolha tática. O aprendizado usa exclusivamente as recompensas da seção 13.

`RegistrarResultado` acumula dano causado, bloqueios provocados, parries sofridos
e golpes errados. `ReceberDano` acumula a perda real de vida do elemental.

| Resultado confirmado | Contribuição |
| --- | --- |
| Dano ao jogador | +2 × dano efetivo / vida máxima do jogador |
| Dano no elemental | −2 × dano efetivo / vida máxima do elemental |
| Golpe encontrou o bloqueio do jogador | +0,08 |
| Jogador fez parry | −0,12 |
| Golpe terminou sem acerto, bloqueio ou parry | −0,06 |

A cada segundo, `Regras.AtualizarAgressividade` calcula:

```text
variação = recompensa acumulada − agressividade × 0,04 × tempo decorrido
variação = limitar(variação, −0,25, +0,25)
nova agressividade = limitar(agressividade + variação, −1, +1)
```

Depois zera o acumulador. Por exemplo, causar 15 de dano em alguém com 100 de vida
gera +0,30 antes dos limites; perder 14 dos seus 140 de vida gera −0,20. O retorno
gradual aproxima a pontuação de zero quando não há resultados novos.

A pontuação muda o perfil de movimentação. A estratégia é escolhida pelos valores
Q e pela exploração. Tudo reinicia no novo encontro.

## 7. Funções de `CerebroCriatura`

| Função | Funcionamento |
| --- | --- |
| `Novo` | Cria a memória e os componentes de uma instância; recebe dependências do EnemyService. |
| `EstaVivo` | Confere encerramento, estado do encontro, presença do modelo e vida do Humanoid. |
| `Apresentar` | Envia tipo de efeito, modelo, mão, instante sincronizado e duração ao cliente. Não causa dano. |
| `RegistrarResultado` | Converte resultado confirmado em contribuição para o acumulador de agressividade. |
| `ReceberDano` | Registra perda real de vida. Durante combo não cancela nada; fora dele cancela a ação, para e aplica stun de 1 s. |
| `ObterPontoGolpe` | Consulta a curva autoral a 30 amostras/s e interpola duas amostras. Para `Ambas`, usa o centro entre as mãos. |
| `PrepararDano` | Impede fechar a experiência antes de registrar o dano efetivo quando Died ocorre dentro de TakeDamage. |
| `Atualizar` | Observa, monta a situação, revalida etapas, executa a estratégia e prepara diagnóstico. |
| `FinalizarAprendizado` | Registra uma única vitória ou derrota, emite resumo final e descarta valores Q. |
| `Destruir` | Cancela executor, libera bônus e limpa a memória. Encerramento administrativo não é derrota. |
| `Executar` | Faz pré-carga, entrada e o laço de observação, pontuação e escolha de ações. |

## 8. Funções de `ExecutorAcoesCriatura`

| Função | Funcionamento |
| --- | --- |
| `Novo` | Inicializa geração, exclusividade, número do combo, conexão e hitbox da instância. |
| `Cancelar` | Invalida a ação, desconecta Heartbeat, encerra hitbox, limpa guarda e invulnerabilidade do dash, para movimento e clipes. Se havia combo, inicia a expiração dos bônus. |
| `ComboM` | Executa as quatro etapas com prazos absolutos, orientação, avanço, sinalização, varredura e resultados confirmados. |
| `Dash` | Executa o trajeto escolhido e, ao final dos 0,5 s, chama `FinalizarDash`. |
| `FinalizarDash` | Cancela apenas a execução anterior e tenta iniciar imediatamente `ComboM`, sem novo sorteio e sem espera adicional de reação. |

`FinalizarDash` exige criatura viva, alvo autorizado e vivo, ausência de stun,
recarga do combo encerrada, alcance de até 8 studs e visão livre. Se o jogador
escapou, saiu da sala ou ficou atrás de uma parede, não inventa um acerto:
volta à observação com reavaliação livre. O cérebro evita escolher um dash ofensivo
quando a recarga do combo ainda estará ativa ao final dele.

### Tempos e contato dos socos

| Clipe | Mão | Duração | Começo da aceleração | Impacto autoral |
| --- | --- | ---: | ---: | ---: |
| m1 | Direita | 1 s | 0,5333 s | 0,7333 s |
| m2 | Esquerda | 1 s | 0,5333 s | 0,7333 s |
| m3 | Direita | 1 s | 0,5333 s | 0,7333 s |
| m4 | Ambas, descendente | 1,5 s | 0,9 s | 1,1667 s |

O combo completo dura nominalmente 4,5 s. A próxima etapa usa o prazo planejado,
evitando somar o atraso de cada frame. O descanso entre combos é de 1 s.

Na preparação acompanha o alvo; na aceleração fixa a direção. Avança até 0,8 stud
por golpe com uma curva exponencial, usando velocidade física e checando obstáculos.
A luz branca da mão começa na aceleração. A hitbox segue as mãos até impacto +
0,12 s, incluindo parte do arrasto. Ela pode tocar antes do marcador central,
conforme o alcance real do punho.

As funções locais `iniciarEtapa` e `terminarEtapa` trocam clipes, encerram a
varredura anterior e registram erro quando não houve contato válido. `ObterQuadros`
recupera amostras atravessadas entre frames. A tabela de atingidos do serviço impede
que bloqueio, parry ou várias partes do jogador produzam contatos repetidos.

O quarto golpe verifica invulnerabilidade e parry antes de romper bloqueio comum.
Sem proteção válida, aplica dano e o finalizador existente. O servidor continua
autorizando o alvo e checando visão; as posições do cliente não definem o dano.

## 9. Funções de movimentação e planejamento do flanco

| Função | Funcionamento |
| --- | --- |
| `Novo` | Obtém raiz e Humanoid, desliga AutoRotate, cria filtro de colisão e volume conservador a partir da malha. |
| `Dentro` | Converte um ponto ao espaço da caixa da arena e aplica margem horizontal para o tamanho da criatura. |
| `Permite` | Rejeita saída da arena e usa Blockcast para conferir o próximo deslocamento. |
| `Orientar` | Suaviza o giro horizontal com as regras compartilhadas do dash. |
| `Andar` | Define velocidade e direção horizontal do Humanoid, verificando espaço à frente. |
| `Parar` | Zera entrada de caminhada e velocidade horizontal, preservando a velocidade vertical. |
| `TemVisao` | Usa Raycast entre raízes e aceita caminho livre ou contato no próprio alvo. |
| `Avancar` | Converte o avanço daquele frame em velocidade física, limitado por `Permite`. |
| `Impulsionar` | Aplica velocidade de dash, suaviza mudanças de direção e verifica colisão a cada atualização. |
| `PlanejarFlanco` | Avalia curvas esquerda/direita ao redor da posição observada do jogador e retorna a melhor opção segura. |

O flanqueamento fica elegível após 0,8 s de defesa contínua observada. O planejador
aceita raios entre 3 e 12 studs, calcula o deslocamento disponível pela velocidade
e frenagem do jogador e limita o arco a até 145°. Se não couber pelo menos 100°,
recusa a opção. Cada lado tem oito segmentos checados contra obstáculos e arena.

A pontuação final é o produto escalar da direção radial final com o vetor traseiro
do alvo. Exige valor > 0,1 e escolhe a maior pontuação. O impulso dura 0,35 s;
o clipe e a ação de dash duram 0,5 s. Invulnerabilidade usa atraso de 0,115 s e
duração de 0,22 s. A recarga curta vem de `ConfiguracaoDash`.

Os pontos do trajeto são planejados no início. Durante o dash ele continua girando
para o alvo e verificando colisão, mas não recalcula uma perseguição perfeita ao
setor traseiro se o jogador girar ou correr. No término valida novamente a chance
de ataque. Os nomes autorais dos dashes usam a vista frontal; `ClipesDash` faz a
correspondência com os lados físicos do personagem após a conversão de eixos.

## 10. Parry, dano e bônus

`CombatService:DefinirBloqueio` registra `InicioDefesaServidor` somente em uma nova
ativação aceita. Repetir `true` enquanto já bloqueia não renova a janela. Soltar e
ativar de novo é necessário. `Regras.ParryValido` exige bloqueio, frente válida e
tempo transcorrido menor que 0,20 s, sem aceitar instantes anteriores ao início.

`ResolverImpactoDetalhado` retorna `Resultado` e `Dano`: `Acerto`, `Bloqueio`,
`Parry`, `Esquiva` ou `Rejeitado`. O caminho específico verifica identidade,
vida, alcance, visão, zona segura e proteções. PvP e outras criaturas continuam
no caminho anterior. `ResolverImpacto` conserva o retorno booleano antigo.

| Função do ServicoParry | Responsabilidade |
| --- | --- |
| `Registrar` | Soma um parry ao registro daquele jogador/modelo/combo, limitado a quatro. Um combo diferente começa nova contagem. |
| `Obter` | Retorna o bônus vigente e remove registros expirados. |
| `Consumir` | Remove o bônus daquele alvo após dano efetivo; atualiza a indicação do jogador. |
| `EncerrarCombo` | Define expiração em agora + 3 s e agenda limpeza protegida contra substituição por outro registro. |
| `LiberarCriatura` | Limpa bônus associados ao modelo ao morrer ou encerrar o encontro. |
| `LiberarJogador` | Limpa os registros ao sair ou morrer. |

Cada parry concede +10%, até +40%. O próximo dano efetivo do jogador contra aquela
criatura usa o multiplicador e consome o bônus. Erro, bloqueio e esquiva não o
consomem. Durante o combo não expira; após o fim há 3 s para usar. O bônus não é
compartilhado entre criaturas. `Regras.ObterBonus` calcula o percentual e
`BonusVigente` compara o prazo. O cliente exibe os atributos, sem conceder bônus.

## 11. Animações: reprodução, escala e diagnóstico

`EnemyAnimator:CarregarClipes` amplia o contrato antigo de Idle/Walk/Attack/Death.
`ClipesProntos` verifica durações carregadas. `ReproduzirClipe` mantém um clipe
contínuo quando já está ativo, ou interrompe os demais e inicia o novo com transição.
Locomoção usa prioridade Movement, golpes/dash Action2 e morte Action4.
`CancelarClipes` invalida callbacks e interrompe as trilhas.

O FBX havia deixado `Model:GetScale()` em aproximadamente **0,01257447**. Os clipes
já foram publicados em studs. O Roblox aplica a escala do modelo aos deslocamentos
animados, reduzindo novamente os movimentos e dando a impressão de idle permanente.
Referência: [Model e escala de animações](https://create.roblox.com/docs/reference/engine/classes/Model).

`PreparadorModeloElemental.NormalizarEscala` transfere os mesmos filhos, vínculos,
atributos e etiquetas para um Model novo com escala canônica 1. Conserva CFrames,
tamanhos e ossos; não amplia a criatura. O instalador corrige o template e o
EnemyService também normaliza clones antigos antes de montar o controlador.
`EscalaAutoria` continua sendo a conversão dos dados exportados, não a escala
canônica do Model. Esses números têm finalidades diferentes.

Para investigar, confira o estado do encontro, `AnimacoesElementalProntas`,
`FalhaAnimacoes`, `ComboAtivo`, `ComboElemental`, `EstadoCriatura`, `Agressividade`,
`Bloqueando` e os prazos de stun/dash. Verifique também a trilha ativa, peso,
prioridade e deslocamento dos ossos **no cliente**. Só confirmar `IsPlaying` ou
uma transformação diferente de zero não prova amplitude visual correta.

Testes de regressão: `ElementalEscalaEditTest`, `ElementalAssetsTest` e
`ElementalPosDashTest`. Os scripts `validar_visual_servidor.luau` e
`validar_visual_cliente.luau` são diagnósticos temporários para Play: percorrem
Walk, Running, m1–m4 e os dois dashes e medem a amplitude real avaliada no cliente.

## 12. Onde alterar e limites atuais

- Ajuste aprendizado, recompensas e estratégias em `ConfiguracaoAprendizadoElemental`.
- Ajuste distâncias, agressividade e janelas de combate em `ConfiguracaoElemental`.
- Ajuste dano e vida em `EnemyDefinitions`; o elemental usa atualmente 15 e 140.
- Ajuste propriedades compartilhadas do dash em `ConfiguracaoDash` e
  `CombatConfig.Dodge`, lembrando que isso também pode afetar o jogador.
- Mude elegibilidade no contexto do cérebro e nas etapas de `EstrategiasElemental`.
- Mude execução e encadeamentos no executor; não coloque dano no cliente.
- Quando mudar os clipes autorais, atualize publicação, tempos e trajetórias juntos.

Os três clipes aéreos estão importados, mas sua seleção não foi implementada nesta
etapa. Não há árvore de comportamento genérica, navegação global, treino externo,
memória entre encontros ou previsão de entradas. O descanso de combo, a manutenção
das decisões livres e o atraso de observação são mecanismos diferentes. Testes
simulados verificam regras; balanceamento, leitura dos sinais e latência precisam
também de sessões reais de gameplay.

## 13. Aprendizado tático por Q-learning

### Situação e repertório

São 18 situações: distância perto (até 8 studs), média (até 16) ou longe;
padrão defensivo, ofensivo ou misto; e vida do elemental alta ou baixa (até 40%).
O padrão usa quatro segundos de amostras atrasadas. Antes de um segundo de
histórico, ele é misto. Defesa em pelo menos 40% das amostras ou dois parries
confirmados tornam o padrão defensivo; ataques em pelo menos 35% tornam o padrão
ofensivo quando o critério defensivo não foi atendido.

| Estratégia | Etapas |
| --- | --- |
| Aproximar | Aproximação |
| Atacar | Combo completo |
| Guardar | Bloqueio |
| Reposicionar | Reposicionamento |
| Pressionar | Aproximação → combo |
| ContraAtacar | Bloqueio → aproximação → combo |
| Flanquear | Dash → combo |
| AtacarReposicionar | Combo → reposicionamento |

As etapas livres duram 0,6 s. `DashCombo` é uma única unidade de execução para a
estratégia Flanquear: o executor já encadeia o combo após o dash, e o coordenador
não dispara outro. Cada etapa verifica as ações disponíveis naquele instante.
Uma etapa inviável encerra a estratégia com os resultados observados até então.
O limite total é de oito segundos. Longe do alvo, somente aproximação inicia uma
estratégia; guarda e reposicionamento ficam disponíveis a até 16 studs.

### Escolha e atualização

Cada par situação/estratégia começa com Q igual a zero. A exploração começa em
35%, diminui um ponto percentual por atualização e para em 10%. Na exploração,
todas as estratégias disponíveis têm a mesma chance. Fora dela, vence o maior Q;
empates são sorteados uniformemente.

A probabilidade de seleção de cada opção disponível é:

```text
P(opção) = epsilon / quantidade disponível
           + (1 - epsilon) / quantidade empatada, se estiver entre as melhores
```

O valor Q é o retorno esperado, não uma probabilidade. Com estratégias de duração
variável, a atualização usa desconto por tempo real:

```text
Q ← Q + 0,3 × [R + 0,95^(duração / 0,6) × melhor Q seguinte − Q]
```

Somente opções disponíveis participam do máximo seguinte. Se nenhuma estiver
disponível, o termo futuro é zero. Em vitória ou derrota ele também é zero.
R soma eventos descontados pelo instante em que aconteceram; o custo de tempo
é integrado com o mesmo desconto, sem depender da frequência de frames.

| Evento confirmado | Recompensa |
| --- | ---: |
| Dano causado | +2 × dano efetivo / vida máxima do jogador |
| Dano recebido | −2 × dano efetivo / vida máxima do elemental |
| Parry sofrido | −0,08 |
| Golpe errado ou evitado por esquiva | −0,02 |
| Tempo | −0,01 por segundo |
| Vitória | +1 |
| Derrota | −1 |

Bloqueio não concede recompensa positiva. O identificador do combo e da etapa
impede duplicar o resultado de um golpe. Uma esquiva confirmada não gera outro
evento de erro ao terminar o golpe. O identificador da estratégia impede atribuir
callbacks antigos a uma decisão nova. Cancelamentos internos de troca de etapa
não encerram a experiência.

O EnemyService prepara o recebimento antes de `TakeDamage`, preserva a referência
ao cérebro e entrega o dano efetivo depois. Se `Died` disparar no meio desse fluxo,
o fechamento aguarda essa entrega. A derrota contabiliza o dano letal e a
penalidade terminal uma única vez. Desistência, troca de personagem e perda de
alvo descartam a experiência incompleta, sem vitória ou derrota.

### Diagnóstico e apresentação acadêmica

O painel recolhível aparece somente no Studio. Ele mostra a situação, o padrão
observado, a estratégia, a ação, a exploração, os valores Q, a probabilidade de
seleção, opções indisponíveis e as últimas 20 atualizações. O servidor envia um
resumo ao ocupante no máximo a cada 0,5 s. O resumo final pode aguardar esse prazo;
o painel rejeita resumos mais antigos que o último recebido.

Não há remoto para alterar Q ou enviar recompensas pelo cliente. Fora do Studio,
não são criados o painel nem as transmissões de diagnóstico. A memória de
aprendizado pertence ao encontro e não usa DataStore.

Roteiro sugerido:

1. Explicar a finalidade: aprender quais estratégias trazem vantagem contra o
   padrão recente do jogador, sem mudar as regras de combate.
2. Mostrar que Q começa neutro e identificar uma transição real de situação,
   estratégia, recompensa e novo valor no painel.
3. Explicar exploração, desconto temporal e a diferença entre Q e probabilidade.
4. Executar a simulação isolada: primeiro atacar é favorável; depois os resultados
   se invertem e flanquear passa a ser favorável. Comparar com o controlador antigo
   no mesmo ambiente de recompensas, com geradores de sorteio determinísticos.
5. Separar a evidência da simulação da avaliação em partida. O teste sintético
   verifica a capacidade de atualizar preferências, não prova equilíbrio do chefe
   ou vantagem contra todos os jogadores.

### Limitações e verificações

O repertório de sequências é definido pela equipe; seus valores são aprendidos.
Não há busca em árvore ou simulação de futuros antes da escolha. A classificação
compacta aproxima a situação de combate e não garante as hipóteses teóricas de
convergência de um ambiente Markoviano estacionário. Taxa constante e exploração
mínima favorecem adaptação, sem prometer convergência a uma política ótima.
Uma luta curta pode não gerar experiência suficiente para melhorar o desempenho.

Os testes novos cobrem aprendizado, observação, estratégias, executor, cérebro,
diagnóstico e simulação. Relógio e sorteio são controlados. As regressões de
combo, parry, dash e apresentação usam cópias isoladas em Edit, sem Play,
compilação do projeto, reprodução de animações ou reconstrução do mapa.

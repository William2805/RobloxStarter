# Movimento do Elemental (posse, validação e reações)

## O que faz

- O servidor planeja cada movimento do elemental da Caverna (avanço do combo, recuo de reação, dash) como um plano amostrado a 30 Hz. O plano é recortado pela arena e pelas colisões antes de sair.
- O plano é enviado a todos os clientes pelo evento `MovimentoElemental` (ver `docs/remotes.md`).
- Se houver um jogador ocupando a sala, ele simula o plano pela posse de rede. O servidor não confia: confere posição, altura, velocidade e arena a cada 0,1 s.
- Sem ocupante válido, em ragdoll ou após violações demais, o servidor executa o mesmo plano por velocidade horizontal (nunca por `CFrame +=`).
- Reação leve alterna Esquerda/Direita, não cancela o combo e não dá stun durante o combo.
- Golpe de habilidade (`SemReacaoLeve`) toca a reação completa, sem stun nem movimento.
- Imunidade a stun por M1 comum de 0,5 s (ver seção própria).

## Fluxo de posse e validação

1. `Movimento:Planejar(tipo, parametros)` gera o plano (`Identificador`, `Instante`, `Duracao`, `Pontos`, `Olhar`).
2. `Cerebro:ExecutarPlano(plano)` emite `MovimentoElemental` e chama `ServicoPosseElemental.Iniciar`.
3. `Iniciar` concede a posse ao ocupante (`SetNetworkOwner`) se: `MovimentoCliente.Habilitado`, sem `Travado`, sem atributo `Ragdoll`, ocupante Player vivo na sala. Caso contrário, a posse fica com o servidor.
4. Enquanto o plano dura (com folga de 0,15 s e a latência do dono, até 0,4 s):
   - Dono: a cada `IntervaloValidacao` (0,1 s) o servidor roda `PlanoMovimento.Violou` (desvio com janela de latência, altura, velocidade) e `Movimento:Dentro` (arena).
   - Violação: retoma a posse, alinha à posição esperada e incrementa a contagem. Em `MaxViolacoes` (3) o elemental fica travado com a posse no servidor até o fim do encontro.
   - Servidor: segue o plano por `AssemblyLinearVelocity`, limitada pela velocidade do plano.
5. `Encerrar` devolve a posse, zera a velocidade horizontal e alinha só se o desvio final passar da tolerância.

## Imunidade a stun por M1 comum

- `ConfiguracaoImpactos.ImunidadeStunBasico = 0.5` s. Só afeta M1 comum (`Basico`, não Finalizador).
- Dentro da janela, M1 comum vira reação visual (`ReagirGolpeSobreposto`): o dano aplica, sem stun e sem cancelar a ação.
- Finalizador (4º M1) sempre derruba. Habilidades (`Basico = false`) não são afetadas.
- Jogador (`CombatService`): a janela abre só ao voltar do ragdoll (callback de recuperação em `AplicarRagdoll`). Sair de stun normal (`Atordoar`) não abre janela, então combos de M1 seguem atordoando em sequência.
- Elemental (`CerebroCriatura:IniciarImunidadeStunBasico`): a janela abre só ao sair de stun forte (`ExecutorAcoesCriatura:ReagirGolpe` com `forte = true`) ou de ragdoll (`CerebroCriatura:Atualizar`). Stun leve não abre janela.
- `EnemyService` grava `ImuneStunBasicoAte` em monstros após ragdoll, mas nenhum caminho de monstro lê esse atributo (ver limitações).
- Ragdoll de jogador: `ConfiguracaoImpactos.DuracaoRagdollJogador = 2.5` s. Bonecos e monstros: `DuracaoRagdoll = 3` s.

## Reação leve e golpe de habilidade

- `Configuracao.Reacoes.Esquerda` e `Direita` são alternadas a cada golpe leve (`Cerebro:ReceberDano`). Golpe forte não alterna.
- Sem asset publicado para o lado, usa `Configuracao.Reacoes.Leve` (`Reacao_Golpe_Leve`) (`ExecutorAcoesCriatura`, `nomeReacaoLeve`).
- Durante o combo, a reação leve é sobreposta (`ReproduzirSobreposicao`, peso `ReacaoLeve.PesoDuranteCombo`).
- Golpe com `SemReacaoLeve` (habilidades) no elemental chama `Executor:ReagirGolpeHabilidade(lado)`: reação completa, sem stun e sem mover. Se houver ação própria em curso, só sobrepõe a reação. Monstros comuns tocam `ReagirImpacto(false)`, sem knockback.
- `Cerebro:SuspenderHabilidade` (captura por habilidade) preserva a reação em curso ou põe `Guarda_Combate`. Nunca Idle.
- `Executor:Cancelar` sempre zera `ReacaoForteAtiva`. `Cerebro:ReceberDano` só estende o stun pela reação forte se `Executor.Ativo`.

## Módulos

| Módulo | Papel |
|---|---|
| `ReplicatedStorage/Shared/Combat/PlanoMovimentoElemental` | Regras puras: amostragem, `PosicaoEsperada`, `Desvio`, `Violou`, curvas e integração. |
| `ServerScriptService/Services/Criaturas/MovimentacaoCriatura` | `Planejar` (recorte por arena e colisão), `Dentro`, `PermiteEntre`. |
| `ServerScriptService/Services/Criaturas/ServicoPosseElemental` | Posse de rede, validação periódica, snap, `MaxViolacoes` e execução pelo servidor. |
| `ServerScriptService/Services/Criaturas/ExecutorAcoesCriatura` | Combo M1 (hitbox usa `PosicaoEsperada` do avanço), reação leve/forte, recuo e reação de habilidade. |
| `ServerScriptService/Services/Criaturas/CerebroCriatura` | `ExecutarPlano`, `PararMovimento`, alternância de lado, imunidade do elemental, `SuspenderHabilidade`. |
| `ServerScriptService/Services/CombatService` | Imunidade e duração de ragdoll do jogador. |
| `ReplicatedStorage/Client/Controllers/MovimentoElementalLocal` | Recebe `MovimentoElemental` e simula o plano quando o jogador é o dono. Só exibe; não decide dano nem posição final. |

## Dados

- Nada é salvo. Planos, posse, contagem de violações e janelas de imunidade vivem só em memória do servidor, por encontro.

## Testes

- `PlanoMovimentoElementalTest`: amostragem, interpolação, desvio com latência, violação por posição, altura e velocidade, curvas.
- `MovimentoPlanejarElementalEditTest`: recorte por arena e colisão, dados inválidos, `Olhar` e identificadores.
- `ServicoPosseElementalEditTest`: sem ocupante executa por velocidade, fim do plano, elemental morto, ragdoll, planos inválidos. Movimento por velocidade exige física: passa em Play e falha em Edit.
- `ComboPlanoHitboxEditTest`: hitbox do M1 usa a posição planejada.
- `ReacaoLadoElementalEditTest`: alternância Esquerda/Direita, combo sem cancelamento, fallback para `Reacao_Golpe_Leve`.
- `TransicoesReacoesElementalEditTest`: reação forte só estende o stun com ação em curso (`Executor.Ativo`); golpe leve não corta o levantamento.
- `ImunidadeStunBasicoEditTest`: janela de 0,5 s; stun leve não abre; stun forte e ragdoll do elemental abrem uma vez; finalizador e habilidade na janela; `SemReacaoLeve` chama a reação de habilidade sem stun; `Cancelar` zera `ReacaoForteAtiva` e o próximo leve volta a atordoar; `SuspenderHabilidade` nunca põe Idle.
- `RagdollJogadorPlayTest` (só em Play, com Player real): ragdoll de 2,5 s, janela de 0,5 s após o ragdoll e stun normal que não abre janela.

## Limitações conhecidas

- Violação com dono real (snap, `MaxViolacoes`) não é coberta por teste automatizado: fabricar um `Player` não é possível em Edit nem em Play sem jogador. Validar manualmente em Play com dois clientes.
- Os testes de executor em Play não podem ler `.Source` (capability `PluginOrOpenCloud`). Por isso o executor é usado real, com hitbox e parry interceptados só para o modelo do teste.
- `RagdollJogadorPlayTest` usa o singleton do `CombatService`. Testes do runner que chamam `CombatService:Inicializar` com remotos falsos (`EstadosCombateEditTest`, `BonecoTreinoEditTest`, `CorridaServidorTest`) deixam `RemotoCombate` sem remoto real, e o teste falha no runner completo com `attempt to index nil with 'FireClient'`. Em Play, ele passou depois de reinicializar o serviço com remotos descartáveis. Corrigir isolando o estado do serviço (fora do escopo de Kevin).
- `CombatService:AplicarRagdoll` usa `DuracaoRagdollJogador` (2,5 s) para Player e `DuracaoRagdoll` (3 s) só para Model. O bug anterior (3 s no jogador) não ocorre mais; medido em Play em 2,5 s.
- Monstros: `EnemyService` grava `ImuneStunBasicoAte` após ragdoll, mas o caminho de monstro não consome o atributo.
- Golpe forte (finalizador) durante o combo do elemental cancela o combo e derruba. É o comportamento atual; confirmar com o CRIS se a regra "durante ComboAtivo não cancela" também vale para o forte.

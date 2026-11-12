# Habilidades da Espada Inicial

Pasta ativa: `C:/Users/willi/Documents/RobloxProjects/RobloxStarter`.

## Controles e regras

| Tecla | Habilidade | Dano | Recarga |
| --- | --- | --- | --- |
| M1 | Combo básico | 4 por golpe, 16 no total | Ritmo anterior |
| Z | Onda de Cortes | 5 × 4 = 20 | 12s desde a ativação |
| X | Corte Rápido | 5–12, proporcional à carga | 10s desde disparo/cancelamento |
| C | Corte de Vendaval | 7 por alvo | 8s desde a ativação |

O conjunto soma 55 por alvo com quatro M1s e X máximo. A Espada Aprimorada conserva
seus valores. O catálogo de habilidades é separado por identificador de espada.

- Z usa o perfil físico do frontdash: aproximadamente 20,55 studs em 0,46s, com
  LinearVelocity horizontal. Captura o primeiro alvo válido sem ragdoll. Os cinco
  cortes ocorrem a cada 0,2s. A conclusão aplica 1s de stun e restaura a etapa e o
  tempo restante do combo M1. Combo expirado não é restaurado.
- Bloquear Z impede o dano e a captura, impondo 1s de recuperação imóvel ao usuário.
  Desequipar a arma não permite escapar dessa recuperação.
- Durante a sequência Z, o usuário recebe dano, mas resiste ao stun de M1 e X.
  Finalizadores, C, agarrões e morte interrompem e liberam o alvo, sem stun final.
- X carrega parado até 2s e espera a tecla/toque ser solta. Permite mirar. Intensifica
  o destaque da espada e acende um brilho branco suave no corpo ao alcançar o máximo.
  O avanço percorre até 20,55 studs em 0,2s. Carga parcial é bloqueável; máxima quebra
  defesa. Ignora ragdoll, atinge cada alvo
  uma vez, aplica 1s de stun e permite começar uma nova sequência M1.
- C lança uma onda após 0,25s, viajando até 60 studs a 90 studs/s. A caixa mede
  8 × 6 × 2 studs. Atravessa inimigos, para em paredes, respeita bloqueio frontal e
  derruba por 3s com impulso horizontal de 65. Não renova ragdoll já existente.
- Dano, alvos, carga, movimento e recargas são determinados no servidor. Solicitações
  têm identificadores monotônicos; soltar X duas vezes não produz dois disparos.
- Captura e stun suspendem a IA, inclusive a do elemental, sem descartar sua memória
  de aprendizado. Reservas de sala, zonas seguras, invulnerabilidade e paredes são
  respeitadas. Bonecos de treino precisam estar registrados no serviço de combate.
- O inventário e a troca pela hotbar ficam bloqueados nas fases ocupadas. Dano confirmado
  entre jogadores continua sendo a única origem da recarga de combate do inventário.

## HUD e efeitos

Os indicadores Z/X/C usam o PNG neutro de couro e bronze, sem ícones. São empilhados
com tamanho 176 × 36, intervalo 8, margem direita 16 e inferior 20. Apenas tecla e nome
são textos nativos. A imagem escurecida é revelada da esquerda para a direita durante
a recarga, preservando o alpha dos cantos. Não há barras externas nem contador numérico.
A preparação do X ilumina o card. Toque usa alvos de 44 pixels acima do botão de salto.
Teclado, clique e toque compartilham a mesma validação no servidor.

Os efeitos são locais, comandados por eventos do servidor. Attachments, beam e quatro
emissores originais da Wooden_Sword foram restaurados e ajustados à escala da cópia
de jogo. Não é criado o antigo Trail genérico. C utiliza cópias sanitizadas de Slash-01
e Wind-01; os originais importados permanecem intactos. Os efeitos da carga X são
restaurados ao sair.
Não há alteração de câmera; a trava existente cede a orientação durante as habilidades.

## Blender e publicação

- `HabilidadesEspadaInicialR6.blend`: seis clipes inéditos criados no Blender 5.2.
- `AvancoOnda.rbxmx`: 0,46s; `SequenciaOnda.rbxmx`: 1s, cinco marcadores de corte.
- `RecuperacaoOnda.rbxmx`: 1s de recuperação após bloqueio.
- `PreparacaoRapida.rbxmx`: ciclo sustentado de 0,8s, independente dos 2s de carga.
- `DisparoRapido.rbxmx`: 0,35s, avanço de 0,2s e recuperação de 0,15s.
- `CorteVendaval.rbxmx`: 0,5s, com marcador de lançamento em 0,25s.
- 21 renders novos `previa-Nome-Quadro.png`; `manifesto.json` contém tempos e marcadores.
- `publicacao.json` preserva o registro anterior da revisão 2.
  `revisao-expressiva-publicacao.json` registra a revisão 3 aprovada nos mesmos seis IDs.
  Todos pertencem ao criador da experiência e os IDs estão no catálogo de habilidades.

O script de autoria é `../criar_habilidades_espada_inicial.py`. Os arquivos de origem
do inventário e do rigue foram preservados. Os seis clipes foram publicados sem criar
modelos adicionais no mapa. Os exports têm sete poses por quadro, incluindo a raiz.

## Verificação

- `HabilidadesEspadasTest` executado em Edit: carga, dano, preservação/expiração do
  combo, categorias de interrupção, ragdolls, recargas e soma de dano aprovados.
- `RevisaoHabilidadesEditTest`: varredura completa incluindo último trecho e alvos
  múltiplos, impulso planar, restauração dos emissores/beam e máscara da HUD aprovados.
- `verificar_exportacoes.py`: tempos, matrizes ortonormais, repetição e marcadores dos
  seis exports. Pode ser executado com Python, sem Blender nem Roblox.
- Análise sintática e formatação com StyLua; nenhuma compilação do projeto.
- Poses conferidas em renders estáticos do Blender. HUD conferida em prévia estática
  no Studio; todos os objetos da prévia foram removidos, preservando mapa e câmera.
- Nenhum Play iniciado. Movimento físico, sincronismo animado, captura em PvP,
  interrupções durante dano, navegação por toque e situações de latência exigem
  validação posterior em uma sessão de jogo solicitada pelo usuário.
- Script Sync restabelecido pelo usuário após erro de reconexão. Os 21 scripts
  alterados foram comparados por tamanho e checksum, normalizando finais de linha:
  nenhuma divergência entre disco e Studio. ReplicatedStorage e ServerScriptService
  confirmados como SyncedAsRoot.

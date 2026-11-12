# CaveGuardian — rig e animações

Abra `CaveGuardian_Animated.blend`. Selecione `CaveGuardianRig` e escolha uma
Action no Action Editor. A cena inicial usa Idle. Ajuste o intervalo da timeline
conforme a tabela. As trilhas NLA ficam silenciadas para evitar mistura de clipes.
O arquivo estático e as peças editáveis permanecem preservados.

A versão animada incorpora também os 23 ajustes de transformação encontrados
na sessão aberta (cabeça, gema/cavidade do peito e musgo). Eles estão registrados
em `session_adjustments.json` e são reaplicados pelo script de construção.
A sessão anterior completa foi preservada em `../session_backups/` antes da troca.

| Action / FBX | Quadros (30 fps) | Duração | Movimento |
|---|---|---|---|
| Idle | 1–121 | 4,0 s | Oscilação mínima do bloco corporal, pés apoiados, ciclo fechado. |
| Walk | 1–73 | 2,4 s | Passadas curtas alternadas, apoio prolongado e balanço contido dos braços. |
| Attack1 | 1–61 | 2,0 s | Preparação longa, golpe forte com o braço direito e ligação para Attack2. |
| Attack2 | 1–61 | 2,0 s | Recebe a pose anterior, golpeia com o esquerdo e prepara os dois braços. |
| Attack3 | 1–91 | 3,0 s | Eleva os dois punhos, golpeia o chão, recua pelo impacto e retorna ao Idle. |
| Death | 1–106 | 3,5 s | Perde o equilíbrio e tomba pesadamente para frente, terminando imóvel. |

Direita/esquerda são do personagem: visto de frente, Attack1 usa o braço à
esquerda da imagem. O eixo frontal é -Y e a direita anatômica é -X.
O recuo é uma animação dos braços/corpo. Não aplica impulso físico ao NPC ou a jogadores.

## Transições e impacto

As poses finais/iniciais de **Attack1 → Attack2 → Attack3 → Idle** coincidem
numericamente. Pequenas zonas de assentamento nas emendas permitem uma mistura
de aproximadamente 0,08 s sem cortar a preparação do golpe seguinte.
O combo completo dura 7 s antes de sobreposições de mistura.

- Attack1: `Impact` no quadro 34, a 1,100 s.
- Attack2: `Impact` no quadro 33, a 1,067 s.
- Attack3: `Impact` no quadro 47, a 1,533 s; `Recoil` no quadro 51, a 1,667 s.
- Death: `Hold` no quadro 67, a 2,200 s. A pose permanece igual até o fim.

Use `clips.json` como referência de nomes, prioridades, tempos e sequência.
Idle e Walk são cíclicos; ataques e Death não são. Os GIFs de ataques e morte
repetem somente para facilitar a revisão. `Combo.gif` mostra os três golpes em sequência.

No controlador do jogo, carregue os tracks uma vez por NPC. Faça a entrada em
Attack1 e a transição entre Idle/Walk com fade de aproximadamente 0,15 s.
Para o combo, inicie o próximo track cerca de 0,08 s antes do final do anterior,
subindo seu peso enquanto reduz o peso do anterior no mesmo intervalo. Não deixe
o Idle entrar entre os ataques. Ajuste os tempos se alterar a velocidade dos tracks.
Se o combo for cancelado após Attack1/2, faça uma mistura para Idle; esses dois
clipes terminam deliberadamente em poses de ligação, não na pose neutra.
Em Death, segure a pose a partir de `Hold` (velocidade zero no track) ou substitua
o NPC por um cadáver antes de o track acabar, para não retornar à pose de repouso.

## Importação no Roblox

1. Importe `CaveGuardian_Rig.fbx` no importador 3D, preservando rig e skinning.
   É um NPC com rig customizado, não um R15.
2. Selecione esse modelo no Animation Editor / Clip Editor. Importe cada
   `CaveGuardian_<Action>.fbx` como animação para o mesmo esqueleto.
3. Salve/publique cada animação na experiência/proprietário apropriado e use
   os IDs resultantes em objetos `Animation` carregados pelo `Animator`.
4. Configure loops e prioridades segundo `clips.json`. Para NPCs sem Humanoid,
   use `AnimationController` com `Animator`.
5. Recrie os eventos `Impact`, `Recoil` e `Hold` no Studio. Marcadores de pose do
   Blender não são tratados como eventos Roblox transportados pelo FBX.

Os arquivos compartilham hierarquia, nomes, escala e bind pose. A exportação
contém chaves de translação/rotação dos ossos, sem drivers, constraints, IK em
runtime ou leaf bones. O Root fica parado: o jogo controla a locomoção.

A caminhada corresponde a aproximadamente 0,417 unidades de autoria/s, antes
da escala de importação. Relacione a velocidade do track à velocidade real e à
escala do NPC para evitar pés deslizando. O Config atual do projeto e seu
controlador antigo, que prevê um único `Attack`, não são alterados por este pacote;
o combo precisa ser conectado aos novos IDs depois da importação. Dano e
knockback de combate devem continuar sendo validados e aplicados pelo servidor.

## Custo e validação

- Uma malha, um material, 10.194 triângulos e 15 ossos.
- Um único peso de valor 1 por vértice: pedras e runas não esticam.
- Mapas de cor e rugosidade de 1024 × 1024, incorporados no FBX e no Blender.
- Cores por vértice para uma prévia leve em modo Solid.
- Os seis FBXs animados e o rig são reimportados no Blender; a validação compara
  posições e direções dos ossos em **todos os quadros**, além de hierarquia, UV,
  pesos e quantidade de Actions.
- `rig_validation.json` registra ciclos, emendas, contato/recuo dos punhos e pose
  final de morte; `export_validation.json` registra o teste de reimportação.

O custo foi reduzido para uso em celulares, mas FPS em aparelhos reais depende
do número de NPCs e do restante da cena. A importação/publicação e a reprodução
no Roblox Studio ainda não foram verificadas. Nenhum ID publicado é incluído.

Referências oficiais utilizadas:
- [Personagens customizados e importação de animações](https://create.roblox.com/docs/resources/beyond-the-dark/custom-characters)
- [Configuração de exportação FBX](https://create.roblox.com/docs/art/characters/export-settings)
- [AnimationTrack e mistura por peso](https://create.roblox.com/docs/reference/engine/classes/AnimationTrack)

## Reprodução

Execute `build_animations.py` em uma instância Blender em segundo plano aberta
no `../CaveGuardian.blend`. Execute `export_animations.py` no arquivo animado
resultante. Depois rode `package_previews.py` com Python/Pillow para gerar os
GIFs, a folha de poses e o ZIP. Esses scripts substituem os arquivos gerados
desta pasta; preserve uma cópia antes de reconstruir animações editadas à mão.

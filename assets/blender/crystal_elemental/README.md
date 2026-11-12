# Elemental de Cristal — CrystalElemental

Terceiro monstro: chefe colossal de pedra grafite, coroa mineral assimétrica,
cristais violeta/magenta com pontas quentes, olhos rosados, núcleo facetado no
peito e antebraços de impacto. Geometria original, sem assets externos.

## Abrir e revisar

Abra **`animations/CrystalElemental_Animated.blend`**. O arquivo inicia no
Idle ajoelhado. Selecione `CrystalElementalRig` e escolha uma Action no Action
Editor. Ajuste o fim da timeline pela tabela abaixo. As trilhas NLA estão
silenciadas para evitar mistura involuntária. `CrystalElemental.blend` preserva
100 peças editáveis do modelo em pé, separadas por objeto e identificadas com
o atributo `Bone`.

`animations/Animation_Poses.png` reúne os momentos principais. Há um GIF por
clipe, `Combo.gif` com os quatro golpes e `Awakening.gif` com a sequência de
espera, despertar e postura de combate. GIFs repetem para revisão; somente
Idle, CombatIdle e Walk são loops no uso final.

## Animações — 30 fps

| Action | Quadros | Duração | Movimento |
|---|---|---|---|
| Idle | 1–121 | 4,0 s | Um joelho apoiado, outro pé à frente, mãos pesadas baixas, olhar fixo à frente e respiração mínima. |
| Rise | 1–121 | 4,0 s | Transfere o peso, ergue o corpo, bate as mãos com pequeno rebote e assume a postura de combate. |
| CombatIdle | 1–91 | 3,0 s | Espera em pé entre movimentos, com os punhos prontos. |
| Walk | 1–85 | 2,8 s | Passos curtos, apoio prolongado, peso alternado e balanço contido dos braços. |
| Attack1 | 1–55 | 1,8 s | Prepara pelo lado direito e cruza o punho diante do corpo. |
| Attack2 | 1–55 | 1,8 s | Recebe a pose anterior e devolve com o esquerdo. |
| Attack3 | 1–61 | 2,0 s | Terceiro cruzado direito, com torção maior, ligando ao golpe final. |
| Attack4 | 1–109 | 3,6 s | Carrega com pernas, cintura e ombros; segura a preparação e solta o corpo rapidamente para frente. |
| bean | 1–181 | 6,0 s | Cruza os braços, acumula energia tremendo por 3,5 s, abre os braços para trás e sustenta o disparo pelo peito. |
| Death | 1–181 | 6,0 s | Faz uma reverência, estende a mão direita à frente tentando alcançar algo, treme levemente, ergue o olhar e cai com as pernas cedendo e os cristais apagando. |

Direita/esquerda são anatômicas: de frente, o braço direito aparece à esquerda
da imagem. O eixo frontal é **-Y**, a vertical é Z e a origem está no chão.
O rig é customizado, com 17 ossos; não é um R15.

## Ritmo, transições e eventos

- Idle → Rise → CombatIdle têm poses de ligação iguais.
- Attack1 → Attack2 → Attack3 → Attack4 → CombatIdle também se conectam.
  O combo completo dura 9,2 s sem sobreposição. Não inserir o Idle ajoelhado
  entre os golpes. Para cancelar o combo, misturar para CombatIdle.
- `HandClap`: Rise, quadro 74 (2,433 s).
- `Impact`: Attack1/2, quadro 27 (0,867 s); Attack3, quadro 31 (1,000 s).
- Attack4 mantém a preparação até o quadro 58 (1,900 s), chega ao impacto
  no 65 (2,133 s) e entra no recuo no 70 (2,300 s). A translação visual do corpo
  chega a 0,48 unidade à frente e retorna durante a recuperação.
- `ChargeStart`: bean, quadro 1. `Release`: quadro 106, **exatamente 3,500 s**
  depois. `BeamEnd`: quadro 145 (4,800 s). A carga inclui o fechamento inicial
  dos braços. O corpo treme também enquanto sustenta o raio.
- Death: `Bow` no quadro 45; `LastLook` no 82; `FallImpact` no 117;
  `Hold` no 134; `CrystalsOff` no 147. O corpo fica imóvel a partir de Hold,
  mas o brilho continua caindo até CrystalsOff. A pose final deve ser mantida.

Use `animations/clips.json` para os tempos exatos, prioridades sugeridas e
curvas de energia. O Root permanece parado em todos os clipes. O avanço do
quarto golpe é movimento visual do corpo, sem impulso físico ou dano.
Walk é in-place; a velocidade de autoria é aproximadamente 0,346 unidade/s.
Ajuste a velocidade do track à velocidade e escala usadas no jogo.

## Energia e raio

No Blender animado, a propriedade `Energy` do rig controla emissão e
escurecimento dos cristais, olhos e fissuras. Death chega a zero e mantém
uma cor residual escura. `BeamPower` controla um raio de apresentação na
coleção **`VFX_PreviewOnly`**, preso ao movimento do peito, que aparece apenas
no disparo de bean. Essa coleção pode ser ocultada durante a edição.

O raio não faz parte da malha exportada. **FBX não transporta esses drivers de
material, a animação de brilho nem os marcadores como eventos Roblox.** Os
FBXs contêm o personagem e as animações do esqueleto. Em uma integração
futura, recrie a emissão, o apagamento, o raio e os eventos no Studio conforme
`clips.json`. O GIF da morte reproduz o escurecimento por cor para revisão.

## Arquivos e importação

- `CrystalElemental.blend`: fonte estática, pedras e cristais editáveis.
- `CrystalElemental_Hero.png`, `_Front.png`, `_Rear.png`: vistas do modelo.
- `CrystalElemental_Color.png`: atlas de cor 512 × 512, também incorporado
  no Blender e nos FBXs. UVs usam áreas de cor constante com margem.
- `animations/CrystalElemental_Animated.blend`: rig, dez Actions e VFX de prévia.
- `animations/CrystalElemental_Rig.fbx`: malha e esqueleto na bind pose.
- `animations/CrystalElemental_<Action>.fbx`: um clipe por arquivo.
- `CrystalElemental_Package.zip`: pacote completo, fontes, documentação e prévias.

Importe o Rig no importador 3D do Studio, preservando bones e skinning.
Depois importe cada FBX de animação no Animation Editor para esse mesmo rig
e publique sob o proprietário da experiência. Configure os loops e recrie
os marcadores de acordo com o manifesto. Para um NPC sem Humanoid, use
AnimationController com Animator. Materiais de pedra e energia usam o mesmo
atlas e permanecem separados por material; o importador pode dividir malhas
conforme os materiais, portanto confira a hierarquia após importar.

O pacote foi criado e verificado no Blender; **importação, publicação e
reprodução no Roblox Studio não foram executadas nesta entrega**. Não há IDs
de animações publicados. Scripts de gameplay, Config e mapa permanecem como
estavam, conforme o escopo solicitado de pacote Blender e animações.

Referências oficiais para a etapa futura:
[personagens customizados e animações](https://create.roblox.com/docs/resources/beyond-the-dark/custom-characters)
e [configuração de exportação](https://create.roblox.com/docs/art/characters/export-settings).

## Validação e reprodução

### Revisão dos ataques e da morte

Os quatro ataques e bean usam agora rotações encadeadas de braço e antebraço,
com um eixo de cotovelo estável. O tronco conduz o ombro do soco para frente;
os punhos não são mais orientados separadamente para alvos atrás do corpo.
Na morte, o gesto de alcance cresce entre os quadros 45 e 82, com tremor
suave até o início da queda. A partir do quadro 94, coxas e canelas cedem,
os pés giram e assentam no chão. A pose final não mantém as pernas em pé.

Foram adicionadas verificações de continuidade angular dos braços, apoio dos
dois pés na pose final e inclinação das canelas após a queda. A versão anterior
foi preservada em `revision_backups/before_attack_death_revision/` (fora do ZIP).

11.064 triângulos, 5.780 vértices, 17 ossos e duas atribuições de material.
Cada vértice tem exatamente um peso de valor 1; pedras e cristais não esticam.
Nenhum vértice sem peso, triângulo degenerado ou coordenada não finita.
Loops fechados, dez emendas de poses e a imobilidade final foram verificadas.
Os onze FBXs revisados foram reimportados no Blender, comparando posição e direção de
todos os ossos em todos os quadros. O erro máximo foi inferior a 0,000004.
Relatórios: `animations/rig_validation.json` e `animations/export_validation.json`.
O custo no jogo e FPS em dispositivos reais ainda dependem da integração.

Reproduza com Blender 5.2 em segundo plano, nesta ordem:

1. `build_crystal_elemental.py` em uma instância nova. Usa `geometry.py` local.
2. Abra o arquivo animado gerado e execute `add_presentation_vfx.py`.
3. Abra novamente o arquivo animado e execute `export_animations.py`.
4. Abra novamente o arquivo animado e execute `render_previews.py`.
5. Execute `package_previews.py` com Python e Pillow.

`--skip-renders` após `--` no builder pula as três vistas estáticas para
iterar somente rig/animação. Os scripts `prepare_builder.py` e
`prepare_exporter.py` registram a adaptação inicial de utilitários originais
do projeto; **não são necessários para reconstruir este pacote**.
Os geradores substituem somente os arquivos deste diretório. Preserve uma
cópia de alterações artísticas antes de reconstruir.

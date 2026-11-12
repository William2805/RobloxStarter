# CaveGuardian

Modelo original de golem de pedra criado no Blender a partir da referência fornecida.
Corpo compacto, antebraços monolíticos, espirais esculpidas, olhos ciano, gemas azuis
e musgo discreto nas junções. Nenhum asset externo foi utilizado.

- `CaveGuardian.blend`: modelo editável, separado por torso, cabeça, braços,
  pernas, cristais e musgo. Inclui câmeras e iluminação em `CG_STUDIO`.
- `CaveGuardian_Hero.png`, `CaveGuardian_Front.png`, `CaveGuardian_Rear.png`:
  renderizações para inspeção visual.
- `CaveGuardian.fbx`: modelo estático consolidado, triangulado, com UV e
  texturas incorporadas; não inclui chão, câmeras ou luzes.
- `CaveGuardian_Color.png`: atlas de cor de 2048 × 2048 pixels, sRGB.
- `CaveGuardian_Roughness.png`: atlas de rugosidade de 2048 × 2048 pixels.
- `validation.json`: geometria exportada e verificação de reimportação no Blender.

Frente: -Y. Vertical: Z. Origem do FBX: centro no chão. Dimensões de autoria
em metros; a escala no jogo deve ser ajustada na importação.

O asset é estático, sem rig ou animações. As peças separadas no Blender
permitem preparar posteriormente um esqueleto com articulações rígidas.
O brilho emissivo dos olhos e cristais pertence aos materiais do Blender;
o FBX transporta cor e rugosidade, e a emissão precisa ser configurada no destino.

A importação e a aparência no Roblox Studio ainda precisam ser verificadas.
Este trabalho não modifica scripts, configurações nem objetos do mapa.

Validação final no Blender 5.2: 143 peças de autoria, 10.194 triângulos e
5.451 vértices na malha exportada, nenhum triângulo degenerado. A reimportação
preservou a contagem de triângulos, o UV e as duas imagens de textura.

Para reproduzir, execute `build_cave_guardian.py` no Blender em uma instância
nova. Depois execute `export_cave_guardian.py` em segundo plano abrindo
`CaveGuardian.blend`. A exportação usa uma cena de trabalho isolada e não salva
alterações no arquivo de autoria. A reconstrução substitui os arquivos gerados
nesta pasta; preserve uma cópia antes de refazer um modelo editado manualmente.

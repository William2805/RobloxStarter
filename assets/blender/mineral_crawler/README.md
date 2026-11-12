# Mineral Crawler

Criatura original modelada no Blender a partir da referência fornecida: guardião
rastejante de pedra, seis membros, olhos de esmeralda e cristal central de rubi.

- **MineralCrawler.blend**: modelo editável, materiais, iluminação e câmeras.
  A cena de trabalho é `Mineral Crawler | Concept`. A cena inicial foi preservada.
- **MineralCrawler_Hero.png**: renderização principal.
- **MineralCrawler_Rear.png**: vista traseira para inspeção dos membros.
- **MineralCrawler.fbx**: versão estática, triangulada, consolidada em uma malha,
  com UV e texturas incorporadas. O cenário e as luzes não fazem parte do FBX.
- **MineralCrawler_Color.png**: atlas de cor, 2048 × 2048, sRGB.
- **MineralCrawler_Roughness.png**: atlas de rugosidade, 2048 × 2048, dados lineares.
- **validation.json**: contagens da malha e resultado da reimportação do FBX.

O arquivo Blender tem 45 peças de malha separadas, agrupadas em pedras, membros,
cristais e desgaste. Frente: -Y. Vertical: Z. Origem da exportação: centro no chão.
As dimensões de autoria estão em metros; ajuste a escala de importação ao jogo.

O modelo é estático e não contém esqueleto nem animações. Os materiais originais
do Blender incluem emissão nos cristais; o FBX leva os mapas de cor e rugosidade.
O brilho emissivo deve ser configurado no destino. A reimportação foi verificada
no Blender; a importação e a aparência no Roblox Studio ainda precisam de validação.

## Reprodução

Em um arquivo Blender novo, execute `build_mineral_crawler.py`. Ele cria o modelo
e executa automaticamente os passes `refine_mineral_crawler.py` e
`finalize_mineral_crawler.py` uma vez. Há uma proteção para não reconstruir sobre
uma coleção existente com o mesmo nome. Os passes de refinamento são cumulativos;
não os execute novamente sobre o modelo final.

`export_mineral_crawler.py` gera os mapas, exporta o FBX e verifica sua reimportação.
Execute-o em uma instância em segundo plano aberta a partir do arquivo final.
Ele não salva alterações sobre o arquivo Blender de autoria.

Nenhum asset externo foi usado. As texturas são procedurais, convertidas em mapas
para a exportação. Os scripts do jogo e os objetos do mapa permanecem independentes
deste asset.

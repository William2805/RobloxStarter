# Formatação e sincronização

A pasta vinculada ao Script Sync desta experiência é:

```text
C:\Users\willi\Documents\RobloxProjects\RobloxStarter
```

Abra essa pasta no IDE para que as próximas alterações sejam feitas na cópia
sincronizada. Existe outra cópia na Área de Trabalho do OneDrive; suas alterações
não são enviadas ao Studio por este vínculo.

## Padrão

- Quatro espaços por nível de indentação.
- Limite preferencial de 100 colunas, preservando textos literais e sintaxe.
- Uma instrução por linha, com corpos de funções, condicionais e laços expandidos.
- Linha em branco entre funções e suas declarações anteriores.
- Separação entre serviços, importações e a tabela principal do módulo.
- Preservação dos nomes, caminhos e ordem das importações do Script Sync.
- Novos identificadores do projeto em português do Brasil.

O StyLua usa `stylua.toml`. O Black usa `pyproject.toml`. As configurações do
VS Code recomendam a extensão StyLua e ativam a formatação de Luau ao salvar.

Verificações estáticas, sem iniciar Play ou executar as ferramentas de assets:

```powershell
stylua --check --verify .
python -m black --check .
```

## Revisão de 5 de novembro de 2026

Foram revisados 236 scripts Luau do jogo e dos testes, além de 32 ferramentas
Python. O conteúdo atual desta pasta foi usado como base: 26 arquivos tinham
diferenças em relação à cópia anterior da Área de Trabalho e foram formatados
preservando essas diferenças.

As cópias históricas, fontes de terceiros e módulos temporários de validação em
`ServerStorage`, os arquivos de `tmp` e as pastas de backups foram preservados.
A integridade de 375 arquivos excluídos foi conferida por SHA-256.

Três testes que substituem trechos da fonte pelo texto foram ajustados para
aceitar espaços e quebras de linha: `AtaquesElementalEditTest`,
`DungeonSalasChefeEditTest` e `EfeitosCombateEditTest`.

A verificação do StyLua 2.6.0 e do Black 26.10.1 foi aprovada. Após a sincronização,
os 236 scripts foram comparados com o Data Model do Studio por tamanho e checksum
do texto, normalizando finais de linha e espaços finais. Nenhuma divergência foi
encontrada. Essa comparação somente leu as fontes em Edit; não executou os
módulos do projeto, os testes de comportamento ou Play.

O patch explícito desta pasta está em `revisao-formatacao.patch` e já foi aplicado.
Ele permite revisar o antes e o depois sem substituir arquivos desta pasta por
versões potencialmente diferentes da cópia da Área de Trabalho.

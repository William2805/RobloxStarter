# Projeto Roblox — regras comuns a todos os agentes

As regras gerais do projeto estão em @AGENTS.md e valem para todos. Este arquivo acrescenta a divisão entre agentes.

## Sincronização
- O Roblox Studio Script Sync sincroniza o disco com o Studio. Edite só os arquivos.
- `X.server.luau` = Script, `X.client.luau` = LocalScript (RunContext=Client), `X.luau` = ModuleScript.
- O bootstrap do cliente fica em `ReplicatedStorage/Client/ClientBootstrap.client.luau`; não crie outro em `StarterPlayerScripts`.

## Donos das pastas
| Pasta | Dono |
|---|---|
| `ReplicatedStorage/Shared/Types.luau`, `Shared/Config/`, definição de Remotes | CRIS (contrato) |
| `ServerScriptService/` (exceto `Tests/`), `ServerStorage/` | Lilian |
| `ReplicatedStorage/Shared/Combat/`, `Loot/`, `Data/`, `Definitions/`, `Utils/` (regras puras) | Lilian |
| `ReplicatedStorage/Client/`, `StarterGui/`, `StarterPlayerScripts/`, `StarterCharacterScripts/`, `ReplicatedStorage/Shared/Ambiente/` | Ortobeval |
| `ServerScriptService/Tests/`, `docs/` | Kevin |

Ninguém edita a pasta de outro dono. Mudança no contrato (Types, Config, Remotes) é pedida ao CRIS.
`ServerScriptService/Dev/` são ferramentas de construção do mapa: só altere quando a tarefa pedir explicitamente.

## Regras de código
- Luau com `--!strict` em arquivos novos; preserve o estilo e a nomenclatura existentes (StyLua, 4 espaços).
- Servidor é a autoridade: todo Remote valida tipo, faixa, permissão e tem rate limit.
- Cliente só pede e exibe; nunca decide dinheiro, dano, inventário ou progresso.
- DataStore: `pcall`, retry com backoff, `UpdateAsync`, salvar em `PlayerRemoving` e `BindToClose`, seguir `Shared/Data/ProfileSchema.luau`.
- `task.wait`/`task.spawn`, nunca `wait`/`spawn`.

## Open Cloud / MCP
- Scripts só se editam pelos arquivos do disco (Script Sync). Nunca altere código pelo MCP `Roblox_Studio`: o Script Sync sobrescreveria a mudança.
- O MCP serve para assets e cena: publicar, inserir modelos, rodar testes e ler o Output.
- A API key fica em `.env.local` / config do MCP (ignorado pelo git). Nunca leia, copie ou exiba a chave.
- Publicar assets via MCP só quando a tarefa pedir; registrar o assetId em `Shared/Config/` (via CRIS).

## Economia
- Leia só os arquivos necessários para a tarefa.
- Respostas finais curtas: arquivos alterados, o que mudou, pendências.

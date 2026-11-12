# AGENTS.md

Este é um projeto Roblox escrito em Luau e sincronizado com o Roblox Studio por Script Sync.

- Use Luau e preserve a organização existente do Data Model.
- Separe claramente código de cliente, servidor e módulos compartilhados.
- Nunca confie no cliente para ações sensíveis; valide no servidor todos os dados recebidos por `RemoteEvent` e `RemoteFunction`.
- Prefira `ModuleScript` para sistemas reutilizáveis e evite código duplicado.
- Não insira assets externos nem altere objetos do mapa sem autorização ou necessidade explícita.
- Não apague scripts existentes sem explicar e justificar a remoção.
- Respeite os vínculos e as convenções de nomes do Script Sync.
- Scripts `.client.luau` sincronizados usam `RunContext=Client`; mantenha o bootstrap em `ReplicatedStorage/Client` para evitar execução duplicada em `StarterPlayerScripts`.
- Após mudanças relevantes, execute testes apropriados e verifique o Output do Studio.
- Nunca coloque segredos ou tokens em `ReplicatedStorage` ou em código acessível ao cliente.

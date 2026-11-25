# Changelog

Uma linha por feature, da mais recente para a mais antiga.

- 2026-11-23 — Espada Inicial: Z puxa o alvo capturado para 3,5 studs à frente do atacante (`Regras.DestinoCaptura`), X atravessa personagens durante o avanço (`ServicoGruposColisao`, grupo `AvancoAtravessaPersonagens`) e C aplica o knockback do Finalizador (`HabilidadesEspadasTest`, `ServicoGruposColisaoEditTest`).
- 2026-11-23 — Salas de chefe com ping alto: janela de antecipação do prompt (`AntecipacaoConclusaoInteracao` 0,75 s, `JanelaConclusaoInteracao` 1,25 s) e cooldown de `SalaPronta`/`Pronto`/`FalhaCarregamento` por sala; a entrada continua exigindo 2 s no relógio do servidor (`GestorSalaChefeEditTest`).
- 2026-11-23 — Testes de retry do save (`DataServiceRetryTest`, com store falso injetado) e intervalos de Remotes documentados e cobertos em `LimitesRemotesTest` (RequestAttack, estados liga/desliga, AjustarMiraAtaque e salas).
- 2026-11-23 — Validação de Remotes: intervalos por ação em `LimitesRemotes`, número de sequência anti-replay em `ValidarSolicitacao` e checagem de tipo nos handlers de upgrade, tesouros, salas, inventário, dash e esquiva (ver `docs/remotes.md`).
- 2026-11-23 — Persistência com retry: save do `DataService` com backoff (`DataConfig.SaveAttempts`, `SaveRetryBaseSeconds`), perfil removido da memória só após save concluído, `BindToClose` registra saves pendentes e autosave espalhado em `AutosaveSpreadSeconds`.
- 2026-11-23 — Limpeza de ServerStorage: removidas as pastas de backup `Backup*` (exceto `BackupCombate20261021`), `ServerStorage/Services` e `ValidacaoSalasChefe`.

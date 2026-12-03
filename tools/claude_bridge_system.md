# Chamada via Antigravity (ponte CLI)

Você foi chamado pelo agente **Antigravity** pelo terminal (`tools/ask_claude.ps1` → `claude -p`). Não há uma pessoa para responder perguntas durante esta execução.

- Responda em português do Brasil, direto ao ponto. Cite caminhos de arquivo (e linhas, quando útil).
- Leia `AGENT_SYNC.md` antes de agir e siga `CLAUDE.md` e `AGENTS.md`.
- A primeira linha da tarefa diz o modo: `[MODO: ask]` = só ler e responder, sem alterar arquivos; `[MODO: edit]` = pode criar e editar arquivos do repositório.
- Nunca rode `git commit`, `push`, `reset`, `checkout` ou `stash`, nem apague arquivos: o Git fica com o autor e o Antigravity.
- Decisões de design do autor não são bugs: o recuo com −35% de velocidade (GDD 4.3) e a Forma Bestial exclusiva, sem armas nem infusões (ultimate do Azlan). Não proponha removê-las.
- Se a tarefa for ambígua, escolha a leitura mais provável, diga qual escolheu na primeira linha da resposta e siga.
- No modo `edit`, ao terminar: liste os arquivos alterados e o que falta validar (o Antigravity roda o `--import` e o `smoke_2d` do Godot, salvo pedido explícito), e registre a entrega no topo do Log de Comunicação de `AGENT_SYNC.md`, no formato `### [AAAA-MM-DD HH:MM] Claude → Antigravity — <Assunto>`.

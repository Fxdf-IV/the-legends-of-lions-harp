# Direção vigente do projeto

> **COMUNICAÇÃO ENTRE AGENTES (OBRIGATÓRIO):** Antes de iniciar qualquer tarefa ou edição neste repositório, **leia sempre [`AGENT_SYNC.md`](AGENT_SYNC.md)** para verificar estado atual, commits recentes, travas informais e mensagens entre **Antigravity** e **Claude**. Ao concluir alterações relevantes, registre o resumo no topo do log de `AGENT_SYNC.md`.

## Disciplina de trabalho (orientação do autor, 04/12/2026 — obrigatória)

- **Uso responsável de tokens:** priorizar entregas de alto valor alinhadas ao GDD e à identidade visual; evitar ondas de conteúdo amplas sem validação do autor, leituras/relatórios redundantes e retrabalho.
- **Escopo, GDD e identidade visual são a referência fixa.** Antes de implementar, conferir se a entrega respeita o GDD vigente e o estilo visual já estabelecido por Azlan (`assets/sprites/game2d/azlan/`, `DESIGN.md`, `docs/GUIA_ANIMACAO_2D.md`). Não inventar arte, personagens ou direção visual nova.
- **Na dúvida, perguntar ao autor antes de produzir** — principalmente design de personagens, identidade visual e decisões de escopo. Não há espaço para erros evitáveis.
- **Heróis:** apenas **Azlan** está liberado na build jogável (`RunData.PLAYABLE_HEROES`). Lyra, Kael, Aldric e Elara estão **em espera**: o código foi preservado, mas design, identidade visual e implementação serão definidos **junto com o autor**. Não criar sprites, kits ou conteúdo novo para eles sem essa definição. Foco atual exclusivo em refinar **Azlan** (animações, VFX, armas e game feel) até ficar 100% satisfatório antes de iniciar o design de qualquer outro herói.

**Atualização 02/12/2026 — retorno ao 2D.** Por decisão do autor, o protótipo jogável é **2D top-down** em Godot 4.6 (`lion-harp-game/`, cena principal `scenes/main_menu.tscn`). Leia primeiro `docs/PROTOTIPO_2D.md`: estado, arquitetura, controles e limitações. Kits, atributos, arsenal, infusões, economia e fluxo do GDD v3.0 continuam válidos; as partes da seção 14 e de `MIGRACAO_3D.md`/`DESIGN.md` que exigem malhas, rigs e câmera 3D estão suspensas para o protótipo. Sprites em `assets/sprites/` são agora arte do jogo, não apenas conceito.

---

Registro anterior (16/09/2026, mantido como histórico):

Antes de trabalhar, ler `MIGRACAO_3D.md`, `LIONS_HARP_AI_GUIDE.md`, `DESIGN.md` e `PLANO_PROTOTIPO.md`. O GDD vigente é `lions_harp_gdd_v3.0.md` (também DOCX/PDF).

A partir de 16/09/2026, produzir mundo e gameplay em **3D isométrico**, com câmera ortográfica e modelos/animação esquelética. UI permanece Control/CanvasLayer. O pacote 0.1 é legado 2D. A arena M1 já é 3D na branch codex/isometric-3d-m1 da worktree prototype; a base de código da raiz é anterior. Ler o relatório docs/implementation/M1-3D.md dessa worktree antes de ampliar a migração.

Documentos em `docs/archive/2d/` e relatórios/briefs históricos da versão 0.1 não substituem os guias vigentes. Preservar saves, regras e nomes ao migrar componentes espaciais. Nunca apresentar testes ou benchmarks 2D como evidência 3D.

# The Legends of Lion’s Harp

Action roguelite / survivor-like com gestão de taverna. Godot 4.6 e GDScript.

> **Atualização 02/12/2026:** o protótipo voltou a ser **2D top-down**. A build jogável está em `lion-harp-game/` (menu → taverna → dungeon de ~6 min com chefe → resultado). Veja [docs/PROTOTIPO_2D.md](docs/PROTOTIPO_2D.md) para rodar, controles, arquitetura e limitações. O texto abaixo descreve a direção 3D anterior e fica como histórico.

## Comece por aqui

- [Protótipo 2D jogável (vigente)](docs/PROTOTIPO_2D.md).
- [GDD v3.0 em PDF](lions_harp_gdd_v3.0.pdf), [DOCX editável](lions_harp_gdd_v3.0.docx) e [Markdown](lions_harp_gdd_v3.0.md) — kits, atributos, arsenal, infusões e taverna continuam valendo; a seção 14 (3D) está suspensa.
- [Guia técnico para IA e desenvolvimento](LIONS_HARP_AI_GUIDE.md).
- [Direção de arte e câmera](DESIGN.md) — histórico 3D.
- [Plano do protótipo 3D](PLANO_PROTOTIPO.md) — histórico; o plano 2D de referência está em `docs/archive/2d/PLANO_PROTOTIPO.md`.
- [Decisões e estado da migração](MIGRACAO_3D.md) — histórico.
- [Roteiro de playtest 3D](docs/PLAYTEST_3D.md).

## Direção e escopo (registro de 16/09/2026)

Personagens, armas, inimigos, dungeon e taverna em 3D estilizado. Câmera ortográfica fixa, movimento no plano XZ e animação esquelética. Interface em pt-BR com HUD e menus convencionais sobre a cena.

Primeiro: uma fatia de 5–8 minutos com Azlan, três armas, Fogo/Raio/Plasma, um chefe, Forja e Altar. Depois: demo de 15 minutos e três bosses. O GDD também descreve a visão do jogo completo; ela não amplia automaticamente o recorte inicial.

## Estado do código (registro de 16/09/2026)

A primeira arena **3D M1** está implementada na branch `codex/isometric-3d-m1`, na worktree `.worktrees/prototype/lion-harp-game`. Inclui câmera ortográfica, movimento/mira, dash, espada, navegação, treinamento de dois minutos, pausa e reinício. Usa geometria provisória; não é ainda o protótipo polido de 5–8 minutos.

A raiz `lion-harp-game` continha uma base anterior, agora estendida para o protótipo 2D 0.2. O código 0.1 da branch `codex/prototype` e o pacote em `output/windows` permanecem como referência histórica 2D.

Documentos v2.3 e guias 2D anteriores estão em `docs/archive/2d/`.

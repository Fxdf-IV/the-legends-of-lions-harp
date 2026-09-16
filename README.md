# The Legends of Lion’s Harp

Action roguelite / survivor-like com gestão de taverna, agora com direção **3D isométrica**. Godot 4.6.1 e GDScript. Decisão vigente desde 16/09/2026.

## Comece por aqui

- [GDD v3.0 em PDF](lions_harp_gdd_v3.0.pdf), [DOCX editável](lions_harp_gdd_v3.0.docx) e [Markdown](lions_harp_gdd_v3.0.md).
- [Guia técnico para IA e desenvolvimento](LIONS_HARP_AI_GUIDE.md).
- [Direção de arte e câmera](DESIGN.md).
- [Plano do protótipo 3D](PLANO_PROTOTIPO.md).
- [Decisões e estado da migração](MIGRACAO_3D.md).
- [Roteiro de playtest 3D](docs/PLAYTEST_3D.md).

## Direção e escopo

Personagens, armas, inimigos, dungeon e taverna em 3D estilizado. Câmera ortográfica fixa, movimento no plano XZ e animação esquelética. Interface em pt-BR com HUD e menus convencionais sobre a cena.

Primeiro: uma fatia de 5–8 minutos com Azlan, três armas, Fogo/Raio/Plasma, um chefe, Forja e Altar. Depois: demo de 15 minutos e três bosses. O GDD também descreve a visão do jogo completo; ela não amplia automaticamente o recorte inicial.

## Estado do código

A primeira arena **3D M1** está implementada na branch `codex/isometric-3d-m1`, na worktree `.worktrees/prototype/lion-harp-game`. Inclui câmera ortográfica, movimento/mira, dash, espada, navegação, treinamento de dois minutos, pausa e reinício. Usa geometria provisória; não é ainda o protótipo polido de 5–8 minutos.

A raiz `lion-harp-game` contém uma base anterior. O código 0.1 da branch `codex/prototype` e o pacote em `output/windows` permanecem como referência histórica 2D. A cena principal da branch M1 já abre em 3D. O executável novo fica em `output/windows3d/LionsHarp-3D-M1.exe` na raiz de entrega; na worktree, use o mesmo caminho relativo após executar `tools/build_3d.ps1`.

Documentos v2.3 e guias 2D anteriores estão em `docs/archive/2d/`. Consulte os documentos v3.0 para novos trabalhos. O relatório M1 e suas limitações ficam em `.worktrees/prototype/docs/implementation/M1-3D.md` a partir da raiz editorial, ou em `docs/implementation/M1-3D.md` na worktree.

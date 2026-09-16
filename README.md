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

Esta revisão migra a documentação. O executável 0.1 e o código atual continuam **2D legados**. A implementação mais completa está na branch codex/prototype e na worktree `.worktrees/prototype/lion-harp-game`; a pasta `lion-harp-game` da raiz contém uma base anterior. Nenhuma build 3D está sendo anunciada aqui.

O pacote 0.1 em `output/windows` permanece como referência histórica de regras e fluxo. Seus testes e benchmarks não validam o futuro motor de combate 3D. Iniciar a migração pelo marco M0/M1 do plano atualizado, reaproveitando a lógica da versão completa.

Documentos v2.3 e guias 2D anteriores foram arquivados em `docs/archive/2d/`. Consulte os documentos v3.0 para novos trabalhos.

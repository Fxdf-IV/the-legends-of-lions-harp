# Análise Completa de Melhorias vs. GDD v3.0

**Data da auditoria:** 2026-12-03  
**Base avaliada:** `lion-harp-game/` (Protótipo 2D em Godot 4.6.1, snapshot `43 verificações / 0 falhas` no `smoke_2d.tscn`)  
**Referências normativas:** `lions_harp_gdd_v3.0.md`, `DESIGN.md`, `docs/PROTOTIPO_2D.md`, `docs/GUIA_ANIMACAO_2D.md`, `AGENTS.md`

Este documento consolida todas as lacunas técnicas, visuais e de game design identificadas na comparação direta entre o código atual e o GDD v3.0, servindo como backlog técnico compartilhado entre **Antigravity** e **Claude**.

---

## 1. Combate, Inimigos e *Game Feel*

### 1.1 Inimigos melee sem antecipação (telegraph) e sem pathfinding
- **Observado no código:**
  - `lion-harp-game/scripts/enemies/enemy.gd`: inimigos comuns, corredores e elites apenas avançam em linha reta em direção ao herói e aplicam dano passivo por **contato** a cada `0.8s`.
  - `lion-harp-game/scripts/dungeon/dungeon.gd` (linhas `144-150`): há 6 `_block_rects` internos formando quinas em L, além de pilares. Sem `NavigationAgent2D` ou *context steering*, inimigos travam facilmente nas quinas.
- **Melhorias recomendadas:**
  - Introduzir **estado de ataque melee com windup + telegraph curto** (`0.35s–0.5s` com flash/arco no chão) no lugar de dano puramente por contato — eleva a leitura espacial e recompensa o dash e o recuo.
  - Implementar **navegação por `NavigationRegion2D` + `NavigationAgent2D`** (com atualização escalonada entre inimigos para preservar FPS, conforme GDD §14.3) ou *steering* leve para eliminar travamentos em obstáculos.
  - Adicionar variedade prevista no GDD §3.1: inimigo **com escudo frontal** (exige flanqueio ou dash nas costas), **charger/investidor** (telegraph em linha) e **invocador/explosivo**.

### 1.2 Colisão de projéteis e interação com i-frames
- **Observado no código (`lion-harp-game/scripts/combat/projectile.gd`, linhas `63-74`):**
  - Checagem de parede e colisão com herói usa offset fixo `global_position + Vector2(0, 42)` e teste pontual (sem *segment/ray sweep* entre `prev_pos` e `pos`).
  - Quando Azlan está invulnerável (i-frames do dash ou Forma Bestial), o projétil ainda dispara colisão, chama `take_damage` (que ignora o dano) e **se autodestrói com `BurstFX`**, passando falsa sensação de impacto.
- **Melhorias recomendadas:**
  - Verificar se o herói está invulnerável antes de consumir o projétil (deixar o projétil atravessar limpo durante i-frames do dash).
  - Usar teste de segmento entre posição anterior e atual para evitar *tunneling* em paredes finas.

### 1.3 Efeitos de arma/espada e acabamento de animação
- **Observado no código/assets:**
  - Os sheets de `pixelfx` foram gerados originalmente em proporção de personagem menor (~38px); ao escalar para Azlan (104px em perspectiva 2.5D), os arcos de espada ficam sensíveis à escala e ângulo.
  - `walk_*.png` com armas ainda utiliza torso estático emendado sobre pernas (`tools/splice_walk.py`), com costura visível na cintura.
  - `idle` possui apenas 1 quadro estático; `dash` congela no quadro 1 de caminhada; `hurt` e `death` dependem apenas de squash/shader procedural em `CharacterRig2D`.
  - Inimigos (`enemy.gd`) e chefe (`boss_zombie_elite.gd`) ainda usam sprites únicos estáticos (`1dir_flip`, 1 frame), embora `CharacterRig2D` já aceite planilhas multi-frame.
- **Melhorias recomendadas:**
  - Implementar **trail/arco procedural por shader (ribbon)** ancorado na trajetória real de `tip` em `anim_anchors.json` para a Espada (combinado com faíscas `pixelfx` no impacto), garantindo encaixe perfeito em qualquer ângulo.
  - Produzir loops reais de **Idle (4 frames respirando em guarda)**, **Dash (2–3 frames)** e **Walk com arma integrado** (sem emenda na cintura) para Azlan.
  - Migrar inimigos e `BossZombieElite` para **spritesheets multi-frame básicos** (`walk`, `windup`, `attack`).
  - Diferenciar **Fogo, Raio e Plasma por forma e movimento** além da cor (GDD §14.6): chamas ascendentes vs. arcos elétricos quebrados vs. anel de distorção/vórtice no Plasma.

---

## 2. Sistemas RPG, Build e Progressão (vs. GDD §2, §6, §7, §8)

### 2.1 Atributos incompletos
- **Observado no código (`scripts/autoloads/run_data.gd`, `scripts/systems/level_up_system.gd`):**
  - Apenas `FOR`, `DEX` e `CON` são ofertados e entram nas fórmulas de combate.
  - `DEX` ainda não concede **Esquiva** (GDD §2.1).
  - `CON` ainda não concede **Tenacidade** (redução de duração de debuffs/slows/stuns).
  - `INT`, `WIS` e `CHA` permanecem zerados em `RunData.attributes` sem efeito prático.
  - Faltam **Infusões de Atributo ao atingir 20** (GDD §2.3) e a variante de oferta dividida **`+1/+1`** (GDD §6.1).
- **Melhorias recomendadas:**
  - Implementar Esquiva em `DEX` (com texto flutuante/VFX próprio `"ESQUIVA!"`) e Tenacidade em `CON`.
  - Dar uso real a `INT` (dano elemental/infusões), `WIS` (raio de coleta / ganho de XP ou carga de ult) e `CHA` (sorte de drops / raridade de ofertas / economia na taverna).
  - Planejar e implementar o marco de atributo 20 (Infusões de Atributo) e o teste da oferta `+1/+1`.

### 2.2 Evolução de Kit até Nível 3 inalcançável
- **Observado no código (`scripts/dungeon/dungeon.gd`):**
  - Existe apenas a escolha inicial do kit (`Nv 1 → Nv 2`, linhas `500-527`) e 1 chefe aos `5:30` (`BOSS_TIME = 330.0`) que encerra a run imediatamente.
  - **Consequência:** o **Nível 3** do kit (ex.: Dash Nv 3 com rastro de fogo / evolução visual + mecânica prevista no GDD §7) nunca é alcançado em partida normal e não possui diferenciação visual dedicada.
- **Melhorias recomendadas:**
  - Ao expandir para múltiplos chefes/minibosses (Demo 15 min), conceder evolução de Kit (`+1 nível`) por chefe derrotado, com upgrade mecânico e visual perceptível no Nv 3.

### 2.3 Arsenal, Baú e Política de 3 Slots
- **Observado no código (`scripts/dungeon/dungeon.gd`, linhas `555-561`):**
  - Existem apenas 3 armas (`WEAPON_SWORD`, `WEAPON_AXE`, `WEAPON_SPEAR`), 2 infusões (`fire`, `lightning`) e 1 Fusão Elite (`plasma`).
  - O baú da arena (`_on_chest`) é **hardcoded** para entregar a Lança (`WEAPON_SPEAR`) ou `12` de ouro se já estiver equipada — tornando o baú anticlimático se a Lança já veio por level-up.
  - Não existe fluxo/UI de **substituição quando os 3 slots estiverem cheios** nem regra implementada para **transferência ou perda de infusão** na troca (crítico para quando houver 4+ armas na Demo).
- **Melhorias recomendadas:**
  - Fazer o baú abrir uma **escolha relevante** (arma faltante, melhoria de infusão ou relíquia/bônus forte) em vez de falhar para 12 de ouro.
  - Definir e implementar a política de **substituição de arma com 3 slots cheios** (incluindo decisão sobre manter/transferir nível de infusão).
  - Expandir gradualmente rumo ao alvo da Demo (GDD §13.1): **4–6 armas** (ex.: Martelo Pesado, Adagas Duplas, Arco/Besta), **4–6 infusões** (Veneno, Gelo, Sangramento, Arcano) e **2ª Fusão Elite** (ex.: Ácido ou Tempestade Gélida).

---

## 3. Dungeon, Pacing, Exploração e Eventos (vs. GDD §3, §9)

- **Observado no código (`scripts/dungeon/dungeon.gd`):**
  - Arena única fixa (`2560×1664`, `seed = 1337`), sempre com os mesmos 6 blocos de parede, 8 pilares, 1 Fonte de Vitalidade (sudoeste) e 1 Baú (nordeste).
  - Não há eventos aleatórios durante a run nem variação espacial entre runs.
- **Melhorias recomendadas:**
  - Criar **3–4 presets arquitetônicos / layouts variados** (ou salas modulares) para mudar as rotas de *kiting* entre runs.
  - Implementar os **Eventos Aleatórios do GDD §9** para quebrar a monotonia entre o minuto 1 e o chefe:
    - **Cristal de Fuga:** decisão risco vs. recompensa para extrair antecipadamente com 100% do ouro/sucata acumulado.
    - **NPC Errante:** evento de resgate ou mercador temporário que aceita **ouro da própria run** (dando utilidade imediata ao ouro antes de voltar à taverna).
    - **Emboscada / Altar de Risco:** fecha um perímetro de combate intenso em troca de baú garantido ou infusão de nível elevado.
  - Para a **Demo de 15 min (GDD §13.1)**: estruturar ritmo em 3 atos/chefes (ex.: 5:00, 10:00, 15:00) com progressão de iluminação e música por fase.

---

## 4. Taverna e Meta-Progressão (vs. GDD §10)

- **Observado no código (`scripts/tavern/tavern.gd`, `scripts/autoloads/save_manager.gd`):**
  - Existem apenas **2 estações**: Forja (`forge_level` 0–3, `+10%` dano/nv) e Altar (`altar_level` 0–3, `+15` HP/nv) — totalizando **6 compras permanentes**. Um jogador esgota toda a meta-progressão em poucas runs e fica sem destino para ouro, sucata e XP.
- **Melhorias recomendadas:**
  - **Boneco de Treino (Training Dummy) na Taverna:** permite testar combos das armas, janelas de cancelamento, crítico de troca e DPS antes de entrar na dungeon (altíssimo retorno com baixo esforço).
  - **Novas estações (GDD §10):**
    - **Cozinha / Balcão:** venda de refeições/buffs consumíveis válidos para a próxima run (escoamento contínuo de ouro no *endgame*).
    - **Mural de Contratos / Missões:** objetivos opcionais por run (ex.: *"Ative Plasma"*, *"Derrote o chefe sem beber da Fonte"*) que concedem sucata extra e ensinam sistemas avançados.
    - **Arsenal / Armeiro:** desbloqueio de armas iniciais, rerolls de level-up e futura seleção de heróis.
  - **Taverna viva (GDD §10 & §14.5):** adicionar NPCs (Ferreiro, Taverneiro, Bardo tocando a Harpa do Leão), diálogos curtos reativos ao desfecho da última run e troféus de chefes expostos nas paredes.

---

## 5. UI, UX, Controles e Acessibilidade (vs. GDD §4, §12.2, §13.0, `DESIGN.md`)

- **Controles e Acessibilidade (lacuna direta vs. GDD §4.1 e §13.0):**
  - `scripts/ui/options_builder.gd` apenas lista os controles atuais via `controls_text()`; **não há remapeamento de teclas** nem persistência de *keybindings* em `save_manager.gd`.
  - **Sem suporte a Gamepad:** falta mapeamento completo para controle (movimento/mira nos analógicos, botões de ação/dash/troca e navegação por foco em todas as telas modais).
  - Melhorar acessibilidade: trocar/complementar checkbox de *screen shake* por **slider de intensidade (0–100%)**, pausa automática ao perder foco da janela (`NOTIFICATION_APPLICATION_FOCUS_OUT`), e cursor de mira de alto contraste.
- **Clareza tática no Level-Up (`scripts/ui/choice_screen.gd`):**
  - O fundo escurecido (`dim_rect(0.7)`) oculta o contexto do HUD durante a escolha de level-up; falta um **painel compacto com a build atual** (slots de armas, níveis de infusão, atributos), ícones visuais nas cartas e mecânica de **Reroll**.
- **Menu de Pausa (`scripts/ui/pause_menu.gd`):**
  - Atualmente mostra apenas opções e lista de teclas. Deveria exibir a **ficha completa da build da run** (atributos, multiplicadores derivados, armas, infusões, nível de kit e bônus de taverna).
- **Indicadores *off-screen* (`scripts/ui/hud.gd`):**
  - Além do minimapa (`154×96`), adicionar setas discretas nas bordas da tela apontando para Chefe, Baú, Fonte (quando HP baixo) e eventos ativos.
- **Tipografia empacotada (`scripts/ui/ui_kit.gd`, linhas `32-38`):**
  - `title_font()` recorre a `SystemFont` (`Cinzel`, `Trajan Pro`, `Georgia`...). Empacotar fontes `.ttf`/`.otf` em `res://assets/fonts/` garante consistência visual entre máquinas.
- **Tela de Resultado (`scripts/ui/result_screen.gd`):**
  - Incluir resumo da build final (armas/infusões usadas e breakdown básico de dano) para recompensar a leitura pós-run e apoiar playtests.

---

## 6. Áudio (`scripts/autoloads/audio_manager.gd`)

- **Pool round-robin cego:** o pool de 18 `AudioStreamPlayer` rotaciona sequencialmente (`_next = (_next + 1) % POOL_SIZE`). Em hordas densas, disparos rápidos (`hit`, `pickup`) podem **cortar abruptamente sons longos e prioritários** (`boss_roar`, `level_up`, `explosion`). Solução: separar canais ou reservar slots por prioridade (UI/Boss/Herói vs. Pool de combate).
- **Trilha sonora dinâmica:** hoje existem apenas 2 faixas (`music_tavern`, `music_dungeon`) trocadas com corte seco. Recomendado adicionar **crossfade suave**, **tema dedicado de Boss** (com camada intensificada na fase de Fúria) e filtro *low-pass* em pausa/level-up.
- **Buses e espacialização:** criar `default_bus_layout.tres` (`Master`, `Music`, `SFX`, `UI`) e usar `AudioStreamPlayer2D` para telegraphs e spawns de inimigos.

---

## 7. Arquitetura, Performance e Dívida Técnica

1. **Alocação por frame no HUD (`scripts/ui/hud.gd`, linhas `342-347`):**
   - `_portrait_frame.add_theme_stylebox_override("panel", UIKit.style_box(...))` instancia um novo `StyleBoxFlat` a **60Hz** porque não armazena o último estado (`_last_ult_on`).
   - `MiniRadar` também força `queue_redraw()` todo frame (pode atualizar a `15–20Hz`) e mantém `const ARENA_SIZE = Vector2(2560.0, 1664.0)` hardcoded (`hud.gd:51`) em vez de consultar a arena atual.
2. **God-script em `scripts/heroes/hero_azlan.gd` (`1.423` linhas):**
   - Concentra input, movimento/recuo, câmera/shake, resolução de hitbox, VFX, habilidades e código legado de `_weapon_pivot`.
   - Para viabilizar **novos personagens jogáveis** sem duplicar código, extrair `HeroBase` (movimento, câmera, rig, i-frames, interação, dano/morte) + componentes dedicados (`HeroCombatController`, `HeroCameraRig`), deixando em `HeroAzlan` apenas seu kit e especificidades.
3. **Ausência de Object Pooling:**
   - Inimigos, projéteis, pickups (até `260` ativos), números de dano e `BurstFX`/`PixelFX` usam `new()` + `queue_free()` contínuos. Essencial introduzir pooling antes de escalar densidade/duração para 15 minutos.
4. **Leaks no encerramento headless e arquivos legados:**
   - O `smoke_2d.tscn` finaliza com avisos de `ObjectDB instances leaked` / recursos em uso no exit (provavelmente caches estáticos em `MapBuilder._tex_cache`, `PixelFX`, `Pickup._tex_cache`, `Ambience._decal_cache` ou `UIKit._title_font` segurando `Resource` no shutdown).
   - Limpar arquivos legados não utilizados na cena principal: `scripts/enemies/enemy_zombie.gd`, `scenes/enemies/enemy_zombie.tscn`, `lion-harp-game/character_body_2d.gd` e código residual de `_weapon_pivot` em `hero_azlan.gd`.
5. **Save sem migração estrutural (`scripts/autoloads/save_manager.gd`):**
   - Preparar migração `v1 → v2` (para keybindings, novas estações, heróis e contratos) e suporte futuro a múltiplos slots.
6. **Cobertura de testes de gameplay/balanceamento (`scripts/tests/smoke_2d.gd`):**
   - Expandir além do teste estrutural de 43 checks para incluir suíte headless de **DPS por arma, TTK de inimigos/boss, curva de XP aos 5:30 e stress test de FPS** (80 inimigos + 200 pickups + Plasma).

---

## 8. Decisão Estratégica Definida (03/12/2026)

- **Demo de 15 minutos oficialmente em HD-2D:** definido pelo autor em 03/12/2026 e registrado em `lions_harp_gdd_v3.0.md` §13 (`CharacterRig2D`, normal maps, shaders e PixelFX). A seção 14 (3D isométrico) fica como direção opcional pós-demo.
- **Arsenal mantido em 3 armas por enquanto:** Espada Longa, Machado Pesado e Lança permanecem como arsenal completo neste ciclo; expansão para 4–6 armas e política de troca nos 3 slots ficam postergadas para depois da validação da Demo HD-2D.

---

## Roadmap Priorizado

### Fase 1 — Polimento de Combate, UX e Saúde Técnica (*Concluída em 03/12/2026 · 54/54 SMOKE OK*)
1. [x] Correção de alocações no `hud.gd` (StyleBoxFlat cacheado + MiniRadar dinâmico ~18Hz), `projectile.gd` (sweep em segmento + i-frames), remoção de legados (`enemy_zombie`, `character_body_2d`, `_weapon_pivot`) e `clear_cache()`.
2. [x] Inimigos com **windup/telegraph melee** e **desvio de obstáculos** (`enemy.gd`).
3. [x] **Trail procedural por shader (`BladeTrailFX`)** na lâmina de espada/machado diferenciado por elemento. *(Loops extras de `idle`/`dash` e spritesheets multi-frame para inimigos seguem abertos para o próximo passe de arte.)*
4. [x] UI/Controles/Áudio: resumo de build na Pausa/Level-Up/Resultado, `OffscreenIndicators`, canais prioritários + crossfade + boss tension no `AudioManager`, **remapeamento de teclas + Gamepad + auto-pause**, slider de tremor e **Boneco de Treino com DPS na Taverna**.
5. [x] Refatoração de `hero_azlan.gd` extraindo `HeroBase` (`scripts/heroes/hero_base.gd`).

### Fase 2 — Conteúdo e Loop da Demo de 15 Minutos (*Concluída em 03/12/2026 · 74/74 SMOKE OK*)
1. [x] **Esquiva (`DEX`)**, **Tenacidade (`CON`)**, utilidade de `INT`/`WIS`/`CHA` e **baú com escolha** — mantendo as 3 armas físicas neste ciclo.
2. [x] **4 infusões** (`fire`, `lightning`, `ice`, `poison`) e **3 Fusões Elite** (`Plasma`, `Gelo-Trovão`, `Veneno Ácido`) com diferenciação no `blade_trail.gdshader`.
3. [x] Dungeon com modo **Demo 15 min / 3 chefes** (`zombie_elite`, `armored_knight`, `plague_lord`), **Kit Nv 3** com evolução visual + mecânica, **2 novos arquétipos** (`shielded`, `charger`), **Eventos Aleatórios** (NPC Mercador Errante + Invasão Elite) e **3 layouts de arena**.
4. [x] Taverna expandida: **Cozinha** (refeições temporárias), **Mural de Contratos** (`SaveManager` v3) e **NPCs vivos** (`Borin`, `Garrett`).
5. [x] **Object Pooling** em `Pickup` e `Projectile` + suíte de 74 verificações no `smoke_2d.gd`.

### Fase 3 — Escala para Jogo Completo
1. 2º e 3º heróis jogáveis sobre `HeroBase` + `CharacterRig2D`, e expansão para 4–6+ armas com regra de substituição nos 3 slots.
2. [x] Infusões de Atributo (nível 20), variante `+1/+1` no level-up, Cristal de Fuga / Portal de Extração, Fragmentos de Lore, Crônica na Taverna (`Bestiário` / `Lore` / `Histórico` em `SaveManager` v4), buses `Master`/`Music`/`SFX`/`UI` (`default_bus_layout.tres`), `AudioManager.stop_all()` e stress test headless (`88/88 SMOKE OK · 2.10 ms/frame`).
3. [x] **Demo HD-2D 0.5:** tema dedicado `music_boss.wav` + 5 SFX (`shield_block`, `ice_hit`, `poison_hit`, `dodge`, `portal_open`), `HazardZone` persistente, mecânicas exclusivas para `Cavaleiro Couraçado` e `Lorde da Peste`, diegética de escudo/marcas no `enemy.gd`, Altar de Maldição, 3 Armadilhas Rúnicas (`WIS`), `AimReticle` de alto contraste e `ChoiceScreen` com ícones + foco de Gamepad (**`98/98 SMOKE OK`**, stress `2.56 ms/frame`).
4. [x] **Demo HD-2D 0.6 (Auditoria Cirúrgica resolvida em paralelo com Claude Code):** pathfinding `AStarGrid2D` (`ArenaGridNav`), IA de chefes sensível à distância + tracking tardio de slam, pool espacial `AudioStreamPlayer2D` (`AudioManager.play_at`), shader tilt-shift HD-2D (`hd2d_tilt_shift.gdshader` + checkbox em Opções), linha de visão `Combat.has_line_of_sight` no relâmpago/explosões Elite e extração de `WeaponHitResolver` fora de `hero_azlan.gd` (**`106/106 SMOKE OK`**, stress `2.61 ms/frame`).
5. [x] **Demo HD-2D 0.7 (Onda 7 em paralelo com Claude Code):** Object Pooling em `FloatText` e `BurstFX`, câmera *look-ahead* em `HeroBase` + checkbox em Opções, toggle imediato de `hd2d_dof`, áudio espacial `play_at` em `Combat`/`Pickup`, **3 Save Slots** com seletor no Menu Principal, Parede de Troféus + diálogos reativos de Borin e Garrett na Taverna e evento cronometrado **Contrato de Caçador** na dungeon com pill no HUD (**`115/115 SMOKE OK`**, stress `2.69 ms/frame`).
6. [x] **Demo HD-2D 0.8 (Onda 8 em paralelo com Claude Code):** **2º Herói jogável — Lyra, a Arcanista** (`HeroMage` sobre `HeroBase`, `Cajado Arcano`, `Tomo de Chamas`, `Orbe Voltaico`, `HeroProjectile` com pooling, `INT`/`WIS`/`CHA` + `apex_int`/`apex_wis`/`apex_cha`, **Quarto do Herói** na Taverna), spritesheets **4-quadros (`walk` + `attack`)** para inimigos e chefes (`tools/gen_enemy_sheets.py`), **Breakdown de Dano** no `ResultScreen` e **telemetria de DPS/TTK** em `smoke_2d.gd` (**`130/130 SMOKE OK`**, stress `2.72 ms/frame`).
7. [x] **Demo HD-2D 0.9 (Onda 9 em paralelo com Claude Code):** **3º Herói jogável — Kael, Assassino de Sombras** (`HeroRogue` sobre `HeroBase`, `Adagas Duplas`, `Arco Curto`, `Besta Pesada`, **Passo de Sombra** multi-carga, **Oportunista**, **Bomba de Fumaça** com **Stealth** em `Enemy`/`BossZombieElite`, **X-Strike**), **Mercado de Caravana** rotativo (`CARAVAN_STOCK`), **Bardo Orfeo** na Taverna, e extração modular de `AzlanAnimData` (`-164` linhas em `hero_azlan.gd`) (**`142/142 SMOKE OK`**, **9 armas** na telemetria).
8. [x] **Demo HD-2D 1.0 (Onda 10 em paralelo com Claude Code):** **4º Herói jogável — Aldric, Bastião Sagrado** (`HeroPaladin` sobre `HeroBase`, `Maça Sagrada`, `Martelo da Aurora`, `Lança do Bastião`, **Escudo de Absorção** em `HeroBase`, **Investida de Escudo**, **Aura Retributiva**, **Julgamento** e **Santuário Inviolável**), **3 Biomas Visuais** (`Cripta Sombria`, `Salão das Colunas Gélidas`, `Catacumbas da Peste`), **Portal de Desafio** com recompensas de **Relíquias** (`SaveManager.relics`), `peak_dps`/`crit_hits` no Boneco de Treino e música dinâmica em fúria de chefes (`AudioManager.set_boss_enraged`) (**`156/156 SMOKE OK`**, **12 armas** na telemetria).
9. [x] **Demo HD-2D 1.1 (Onda 11 em paralelo com Claude Code):** **Relicário da Harpa & 4 Glifos** (`Vanguarda`, `Alquimista`, `Ceifador`, `Bastião` em `SaveManager`, `tavern.gd`, `run_data.gd`, `dungeon.gd`), **Reforja de slot + Transferência de Infusão** em baús com 3 slots cheios (`level_up_system.gd`, `choice_screen.gd`), novos arquétipos **Necromante** (`summoner`) e **Esporo Explosivo** (`bomber`) (`enemy.gd`), minimapa com título dinâmico de bioma e marcador do Portal de Desafio (`hud.gd`, `pause_menu.gd`, `result_screen.gd`) (**`166/166 SMOKE OK`**, stress `2.69 ms/frame`).
10. [x] **Demo HD-2D 1.2 (Onda 12 em paralelo com Claude Code):** **5º Herói jogável — Elara, Clériga / Oráculo de Luz** (`HeroCleric` sobre `HeroBase`, `Chama Sagrada`, `Raio Guiado`, `Maça do Oráculo`, **Passo Etéreo**, **Conduíte Divino**, **Chama Guia** e **Intervenção Divina**), fechando **5/5 heróis do GDD v3.0** e **15 armas** calibradas; transição de Fase 2 dos chefes com onda de choque (`boss_zombie_elite.gd`) e recompensa extra de Relíquia em `plague_lord` (**`173/173 SMOKE OK`**, `0` warnings, stress `2.79 ms/frame`).
11. [x] **Demo HD-2D 1.3 (Onda 13 em paralelo com Claude Code):** **Modo Infinito** (chefes em ciclos crescentes sem encerrar a run), **8 Conquistas Permanentes** (aba na Crônica + pós-run), spritesheets 4-quadros dedicados para `Necromante` e `Esporo Explosivo` (`tools/gen_wave13_enemies.py`), `RunData.HERO_META` + rótulos neutros em Opções/Contratos/Dungeon/Taverna e rastreio completo de `active_skill_hits` nos 5 heróis (**`180/180 SMOKE OK`**, stress `3.17 ms/frame`).
12. [x] **Demo HD-2D 1.4 (Onda 14 em paralelo com Claude Code):** refatoração modular de `DungeonBiomes` fora de `dungeon.gd`, perigos ambientais distintos e **Santuários de Bioma** exclusivos (`Chama`, `Glacial`, `Peste`), **Seletor de Bioma** na porta da Taverna (`SaveManager.preferred_biome`) e sistema de **Sequência de Abates / Killstreak** (`×10 / ×25 / ×50`) integrado a `RunData`, `Combat`, `HUD` e pós-run (**`187/187 SMOKE OK`**, stress `3.34 ms/frame`).
13. [x] **Demo HD-2D 1.5 (Onda 15 em paralelo com Claude Code):** **Dificuldades Escaláveis** (`Padrão`, `Veterano +25%`, `Pesadelo +50% + ✦1 Relíquia`), **Modo Alto Contraste** para daltonismo (`OptionsBuilder`, `Telegraph`, `HazardZone`), extração modular de `TavernPanels` (`-319` linhas em `tavern.gd`), 5ª aba **Compêndio** na Crônica da Harpa e **10 Conquistas permanentes** (**`194/194 SMOKE OK`**, stress `2.74 ms/frame`). *(Próximo foco Onda 16+: desacoplamento adicional de `dungeon.gd` / `hero_azlan.gd`, eventos ambientais climáticos ou salas/modificadores de desafio extra.)*

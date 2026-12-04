# Lion's Harp — protótipo 2D jogável (0.2)

Atualização de 03/12/2026. Por decisão do autor, o protótipo jogável é **2D top-down** em Godot 4.6.1, com spritesheets 2.5D integrados por golpe, VFX em PixelFX, combate travado no mouse com mecânica de recuo ("andar de costas") e HUD/Taverna/Arena polidos. Kits, atributos, armas, infusões, regras de derrota e o loop taverna → dungeon → resultado seguem o GDD v3.0; só a representação espacial (seção 14) permanece suspensa para o protótipo 2D.

## Como rodar

1. Faça um commit do estado atual. Copie o conteúdo do pacote (`the-legends-of-lions-harp/`) por cima da raiz do repositório. Arquivos novos são adicionados; os listados em "Arquivos substituídos" são sobrescritos, assim como `README.md` e `AGENTS.md`, que ganharam a nota da decisão 2D.
2. Abra o projeto no Godot 4.6 e espere a importação dos novos PNG/WAV.
3. F5 abre o menu principal. "Jogar" leva à taverna; "Run rápida" vai direto à dungeon. A cena `test_scene.tscn` (F6) também inicia uma run.

O save fica em `user://lions_harp_save.json` (no Windows: `%APPDATA%\Godot\app_userdata\The Legends of Lion's Harp\`), com backup `.bak` e gravação por arquivo temporário.

## O que está implementado

| Área | Conteúdo |
|---|---|
| Fluxo | Menu → Taverna → Dungeon → Resultado → Taverna/Nova run; pausa (Esc) com opções e controles; F11 tela cheia |
| Azlan | Movimento 8 direções (`WASD`) com **olhar e ataque sempre travados na direção do mouse** em combate; **andar de costas (recuo)** contra a mira reduz a velocidade em **35%** (`BACKPEDAL_SPEED_MULT = 0.65`), toca a passada em reverso, exibe chevron âmbar no chão e aviso `◀ RECUANDO (-35%)`. Dash com i-frames (`Espaço`); Ponteiro de Ferro (`Q` / botão direito) com Vulnerabilidade +30%; Maestria de Troca (trocar arma = próximo golpe crítico + empurrão); Desafiando a Morte (`R`): 6 s imortal, oculta arma, ativa **Forma Bestial (combo de 4 golpes em postura `raged`)** que cura por acerto |
| Arsenal | **Espada Longa** (3 golpes: Swing H, Swing V, Estocada frontal), **Machado Pesado** (3 golpes: Swing H, Slam V, Giro 360°) e **Lança** (baú; 5 golpes: Estocada lenta, 3 estocadas rápidas, Avanço final). Todos os ataques usam **spritesheets 2.5D integrados por golpe** (4 quadros em 3 direções `down`/`up`/`side`) pareados com **efeitos PixelFX calibrados** (`assets/vfx/pixelfx/`). Troca/dash/morte cancelam golpes pendentes |
| HUD & Escolha | Retrato dinâmico de Azlan (normal / `raged`), barra de XP contínua no topo, atributos `FOR · DEX · CON`, pills de estado (`★ CRÍTICO GARANTIDO`, `◀ RECUANDO (-35%)`), medalhão central de relógio/chefe, cartas de escolha por categoria (Dash/Passiva/Ativa) e **minimapa `ARENA TÁTICA`** em tempo real |
| Melhoria inicial | Escolha Dash II, Passiva II ou Ativa II antes da run |
| Level up | 3 ofertas elegíveis: atributo FOR/DEX/CON (+2), arma faltante ou proficiência, infusão Fogo/Raio (I–III) em arma identificada; fallbacks úteis; XP excedente gera vários níveis |
| Infusões | Fogo: queimadura. Raio: salta para 1–3 inimigos. Fogo III + Raio III em armas diferentes: **Plasma** (Fogo marca, Raio detona em área) |
| Inimigos | Zumbi (perseguidor), Esqueleto Ágil (rápido), Arauto Sombrio (atira e mantém distância), Zumbi Couraçado (elite, resiste a empurrão) |
| Chefe | Zumbi Elite aos 5:30: Investida, Anel de Almas, Túmulos Abertos; antecipação no chão = área real; recuperação com dano extra; fúria abaixo de 50% invoca zumbis |
| Arena | Paredes com estandartes/grades, blocos e pilares com chanfro superior em 3 px, barris de canto, iluminação 2D, **Praça Central** em pedra com 4 braseiros acesos (`PixelFX`), **Santuário azul** na Fonte de Vitalidade (cura 40%, recarrega em 90 s) e **Alcova arenosa** no Baú de arma |
| Taverna | Cômodo navegável: parede norte em enxaimel variado, janelas altas iluminadas, balcão ao noroeste, tapete carmesim até a porta da dungeon, partículas douradas de poeira, Forja em lareira de pedra (+10% dano/nível, sucata+ouro), Altar em dais azul (+15 HP/nível, XP) e resumo de progressão permanente no painel |
| Economia | Vitória entrega tudo; derrota mantém 40% da sucata e 50% do XP, sem ouro (GDD 13.0). Resultado aplicado uma única vez por run |
| Áudio | 26 efeitos e 2 trilhas em loop, sintetizados proceduralmente (sem licenças de terceiros) |

## Passada visual e motor de animação de 03/12/2026 (0.2 → base oficial)

- **Motor unificado (`scripts/animation/`):** `CharacterAnimProfile` + `CharacterRig2D` padronizam sombra, `AnimatedSprite2D`, âncoras por quadro (`anim_anchors.json` gerado por `tools/normalize_spritesheets.py` para eliminar saltos de pivô em armas longas), histerese de direção 2.5D, molas amortecidas (`squash`, `recoil`, `lean`), `shudder`, `smear` direcional no shader, rastro `ghost` e animações de morte. Documentação de referência em `docs/GUIA_ANIMACAO_2D.md`.
- **Shader `entity_fx.gdshader`:** contorno 8-direções sem serrilhado, clamp de UV por quadro (`frame_uv_bounds`) para evitar vazamento entre quadros, *motion smear* direcional em golpes/dash e micro-*sway* orgânico acima da cintura.
- **Combate híbrido (`ComboSystem` + `.tres`):** execução determinística por frame com janela de cancelamento antecipado (`can_cancel_after_frame`). Espada Longa, Lança e Garras Bestiais com encadeamento ágil estilo *Hades*; Machado Pesado cadenciado com maior antecipação, *hitstop*, tremor e poeira de impacto.
- **Inimigos e Chefe no mesmo rig:** `Enemy` e `BossZombieElite` usam `CharacterRig2D` com perfis por arquétipo (incluindo antecipação visual de disparo no Arauto Sombrio, *smear* na investida e fôlego na recuperação do chefe).
- **Game feel & Ambientação:** tremor suave + empurrão direcional + zoom de impacto na câmera (com intensidade configurável `0–100%`); **trail procedural por shader (`BladeTrailFX` + `blade_trail.gdshader`)** nos arcos de espada e machado com diferenciação visual por elemento; faíscas (`hit-spark`, `crit-hit`), brilho de troca (`parry`), onda de chão (`ground-slam`), poeira de dash (`dash-dust`), *shudder* e pop de morte nos inimigos; brasas em alvos queimando; marca de Plasma animada; 14 PixelFX de combate integrados (24 no pacote `assets/vfx/pixelfx/`); névoa rasteira, feixes de luz, decalques (`assets/sprites/game2d/decals/`) e `UIKit` nos tokens de `DESIGN.md`.
- **Fase 1 (03/12/2026 — Polimento e Base Sólida):**
  - **Arquitetura de Herói (`HeroBase` + `HeroAzlan`):** infraestrutura comum extraída para `scripts/heroes/hero_base.gd` (câmera, mira por mouse e analógico direito, movimento/recuo `-35%`, i-frames, Esquiva por `DEX` e morte), limpando código legado de `_weapon_pivot`.
  - **IA e Combate Justo:** inimigos melee com *windup* e `Telegraph` circular antes do ataque e *steering* para contornar obstáculos (`enemy.gd`); `Projectile` com varredura em segmento e travessia limpa em *i-frames*; `DEX` concede Esquiva e `CON` concede Tenacidade (`run_data.gd`).
  - **Controles, Áudio, UI e Taverna:** `SaveManager` v2 com migração, remapeamento de teclas persistente, suporte a Gamepad (`GameManager` + `OptionsBuilder`), pausa automática ao perder foco, `AudioManager` com canais prioritários e crossfade + tensão de chefe, `HUD` otimizado com `OffscreenIndicators` + `MiniRadar` dinâmico, Ficha da Build na Pausa/Level-Up/Resultado, `Reroll` e **Baú com escolha de 3 cartas** (`LevelUpSystem.generate_chest_offers`), além do **Boneco de Treino (`TrainingDummy`)** com medidor de DPS na Taverna.
  - **QA:** `smoke_2d.tscn` ampliado para **54 verificações e 0 falhas (`SMOKE OK`)**, remoção de scripts legados (`enemy_zombie`, `character_body_2d`).
- **Fase 2 (03/12/2026 — Demo 15 min HD-2D):**
  - **Modo Demo 15 min vs. Run Curta 5:30:** seleção direta na porta da Taverna (`SaveManager` v3 com `preferred_mode`). No modo Demo, 3 chefes em sequência (`Zumbi Elite` 5:00 → `Cavaleiro Couraçado` 10:00 → `Lorde da Peste` 15:00) com escolha de **Evolução de Kit até Nível 3** entre chefes.
  - **Kit Nível 3:** `Dash III` deixa trilha flamejante que queima inimigos; `Passiva III` libera onda de choque dourada ao trocar de arma; `Ativa III` amplia largura (`38 px`), dano `2×` e duração de Vulnerabilidade (`5 s`).
  - **4 Infusões & 3 Fusões Elite:** além de Fogo e Raio (`Plasma`), entram **Gelo** (lentidão) e **Veneno** (corrosão + DoT), despertando **Gelo-Trovão** (`apply_stun` congelado com crítico garantido) e **Veneno Ácido** (explosão ácida em área), com forma dedicada em `blade_trail.gdshader`.
  - **Novos Arquétipos, Eventos & Layouts:** `Guarda Couraçado` (bloqueio frontal 60%) e `Bruto Investidor` (*telegraph* em linha + investida); **3 presets de arena** em `dungeon.gd`; **NPC Mercador Errante** (loja em Ouro da run) e **Invasão de Elite** (+35% Ult / +1 Reroll); indicadores no `MiniRadar` e `OffscreenIndicators`.
  - **Taverna Expandida & Pooling:** **Cozinha do Taverneiro** (refeições `stew`, `mead`, `bread`), **Mural de Contratos** (`CONTRACT_POOL` persistente em `SaveManager` v3 com resgate de ouro/sucata), **NPCs vivos** (`Borin` e `Garrett` com `CharacterRig2D`), e Object Pooling leve em `Pickup` e `Projectile`.
  - **QA:** `smoke_2d.tscn` validado em Godot 4.6.1 com **74 verificações e 0 falhas (`SMOKE OK`)**.
- **Demo HD-2D 0.4 (03/12/2026 — Áudio, Nv 20, Extração & Crônica):**
  - **Buses de Áudio:** `default_bus_layout.tres` com buses `Master`, `Music` (com `AudioEffectLowPassFilter` para abafamento em modais), `SFX` e `UI`; `AudioManager.stop_all()` limpa filas de música e players no encerramento (em `--headless` o driver Dummy ainda pode emitir aviso residual intermitente de teardown no exit).
  - **Infusões de Atributo Nv 20 & Oferta `+1/+1` (GDD §2.3 / §6.1):** desbloqueio automático de `Força Suprema` (`FOR 20`), `Reflexo Absoluto` (`DEX 20`), `Corpo Inabalável` (`CON 20`), `Fúria da Lâmina` (`FOR+DEX`), `Colosso Leonino` (`FOR+CON`) e `Guarda Fantasma` (`DEX+CON`), além de oferta dividida `+1/+1` no level up.
  - **Cristal de Fuga, Portal de Extração & Fragmentos de Lore (GDD §3.3 / §9):** Mercador Errante vende o Cristal de Fuga (abre o Portal ao norte da arena para extrair com 100% do ouro e espólios); Pedra de Lore ao sul oferece escolha entre arquivar na Crônica (`+25 XP` de Taverna + `+1 Reroll`) ou absorver poder imediato (`+25% HP`, `+1 FOR/+1 DEX`, `+20 Ouro`). Indicadores adicionados ao `MiniRadar` e `OffscreenIndicators`.
  - **Crônica da Harpa & `SaveManager` v4:** migração `v1–v3 → v4` preservando dados anteriores e adicionando `run_history` (últimas 10 incursões), `bestiary` (9 arquétipos/chefes) e `lore_fragments` (`LORE_CODEX`), acessíveis na nova estação `_chronicle` da Taverna (`Histórico` / `Bestiário` / `Lore`).
  - **QA & Benchmark:** `smoke_2d.tscn` ampliado para **88 verificações e 0 falhas (`SMOKE OK`)** e benchmark headless com **60 inimigos variados + 120 pickups + Plasma** em **2.10–2.48 ms/frame**.
- **Demo HD-2D 0.5 (03/12/2026 — Chefes Distintos, Áudio Autoral, Maldição, Armadilhas & Mira):**
  - **Áudio Autoral (`tools/gen_audio_05.py`):** sintetizados `music_boss.wav` (15 s loopável em Ré frígio 128 BPM) + 5 SFX dedicados (`shield_block`, `ice_hit`, `poison_hit`, `dodge`, `portal_open` em `PRIORITY_SFX`), integrados a bloqueio frontal, infusões, esquiva e portais/lore.
  - **`HazardZone` & 3 Chefes Distintos (`hazard_zone.gd`, `boss_zombie_elite.gd`, `projectile.gd`):** Cavaleiro Couraçado com escudo frontal ativo fora de `RECOVER`, Investida Dupla em fúria, leque frontal ciano e Onda Sísmica Concêntrica; Lorde da Peste com rastro tóxico na investida, Espiral de Esporos rotativa e poças persistentes de `HazardZone`.
  - **Diegética de Combate (`enemy.gd`):** arco visual de escudo frontal seguindo `_facing_vec`, anéis de Marca de Gelo, Marca de Ácido e Atordoado, barras de HP compactas para inimigos comuns/elites (sem duplicar nos 3 chefes) e perfis calibrados para `shielded`/`charger`/`armored_knight`/`plague_lord`.
  - **Eventos GDD §3.2 / §9 (`dungeon.gd`, `run_data.gd`, `pickup.gd`):** **Altar de Maldição** (45 s com `2×` Ouro/XP vs. `+35%` dano sofrido), **3 Armadilhas Rúnicas** detectáveis por `WIS ≥ 3` ou proximidade, multiplicadores reais aplicados em `Pickup`, ambiente escalando pela duração correta do modo e avisos antes de cada chefe.
  - **UI & Acessibilidade (`choice_screen.gd`, `hud.gd`, `main_menu.gd`):** `ChoiceScreen` com ícones/sprites nas cartas, foco inicial automático para Gamepad e `remove_child` limpo; `HUD` com `AimReticle` de alto contraste (reage a Crítico Garantido e Recuo `-35%`), badges de Maldição/Cristal, barra de chefe colorida por arquétipo e `VERSION = "Demo HD-2D 0.5"`.
  - **QA:** `smoke_2d.tscn` ampliado para **98 verificações e 0 falhas (`SMOKE OK`)**, stress benchmark em **2.56 ms/frame**.
- **Demo HD-2D 0.6 (03/12/2026 — AStarGrid2D, IA Tática de Chefe, Áudio 2D, Tilt-Shift HD-2D, LoS & Resolver):**
  - **Pathfinding em Grade A* (`arena_grid_nav.gd`, `dungeon.gd`, `enemy.gd`):** `ArenaGridNav` sobre `AStarGrid2D` (células 64 px) contornando blocos em L e pilares nos 3 presets da arena, combinado ao steering local de curta distância.
  - **IA Tática dos Chefes (`boss_zombie_elite.gd`):** `_next_pattern()` evita Investida à queima-roupa (`< 165 px`) e a prioriza de longe (`> 440 px`); Padrão 2 ganha tracking tardio de slam caso o herói saia da zona inicial.
  - **Áudio Espacial 2D (`audio_manager.gd`):** pool dedicado de 8 `AudioStreamPlayer2D` (`max_distance = 980`, atenuação `1.6`) via `AudioManager.play_at()` para disparos, bloqueios, mortes e impactos de chefe.
  - **Estética HD-2D Tilt-Shift (`hd2d_tilt_shift.gdshader`, `env_util.gd`, `options_builder.gd`, `save_manager.gd`):** filtro suave de profundidade de campo nas bordas superior/inferior (`SCREEN_UV.y < 0.18` e `> 0.82`) ativo na Dungeon e Taverna e alternável em Opções (`hd2d_dof`).
  - **Linha de Visão & Desacoplamento (`combat.gd`, `weapon_hit_resolver.gd`, `hero_azlan.gd`):** `Combat.has_line_of_sight()` bloqueia `_chain_lightning` e explosões Elite atrás de paredes; `WeaponHitResolver` extrai despacho de hitboxes/dano de `HeroAzlan._on_move_hit()`. `VERSION = "Demo HD-2D 0.6"`.
  - **QA:** `smoke_2d.tscn` validado em Godot 4.6.1 com **106 verificações e 0 falhas (`SMOKE OK`)** e stress test em **2.61 ms/frame**.
- **Demo HD-2D 0.7 (03/12/2026 — Object Pooling VFX, Look-Ahead, 3 Save Slots, Taverna Viva & Contrato de Caçador):**
  - **Object Pooling VFX (`float_text.gd`, `burst_fx.gd`, `dungeon.gd`):** pool reutilizável de `FloatText` (limite 96) e `BurstFX` (limite 64) limpo em `_exit_tree()`, reduzindo alocações em hordas densas.
  - **Câmera Look-Ahead, Toggle Live de DoF & Áudio Espacial (`hero_base.gd`, `env_util.gd`, `options_builder.gd`, `combat.gd`, `pickup.gd`):** câmera acompanha suavemente mouse/analógico direito (`camera_lookahead`), toggle de `hd2d_dof` atualiza `"hd2d_dof_layer"` imediatamente e sons elementais/coletas usam `AudioManager.play_at()`.
  - **3 Save Slots (`save_manager.gd`, `main_menu.gd`):** Slots 1–3 independentes (Slot 1 mantendo compatibilidade com `lions_harp_save.json`), seletor + resumo ao vivo no Menu Principal (`VERSION = "Demo HD-2D 0.7"`).
  - **Taverna Viva & Contrato de Caçador (`tavern.gd`, `dungeon.gd`, `hud.gd`):** 3 placas de troféus de chefes acesas via `bestiary`, falas reativas de Borin e Garrett baseadas em `run_history`/`lore_fragments`, e evento cronometrado `Contrato de Caçador` no dungeon (`+35 Ouro`, `+1 Reroll`, `+30% Ult`, pill no HUD).
  - **QA:** `smoke_2d.tscn` validado em Godot 4.6.1 com **115 verificações e 0 falhas (`SMOKE OK`)** e stress test em **2.69 ms/frame**.
- **Demo HD-2D 0.8 (03/12/2026 — 2º Herói Lyra/Arcanista, Inimigos 4-Quadros, Breakdown de Dano & Telemetria de Balanceamento):**
  - **2º Herói Jogável — Lyra (`hero_mage.gd`, `tools/gen_mage_sprites.py`, Quarto do Herói em `tavern.gd`):** entra em combate com `Cajado Arcano`, `Tomo de Chamas` e `Orbe Voltaico` via `HeroProjectile` (com pooling e integração às 4 infusões / 3 Fusões Elite), **Blink Arcano**, **Fluxo Arcano** (`mana_stacks`), **Onda de Choque** e **Chuva de Meteoros** (`HazardZone` contra inimigos). Troca ao vivo no Quarto do Herói da Taverna (`SaveManager` `selected_hero`).
  - **Animações 4-Quadros de Inimigos e Chefes (`tools/gen_enemy_sheets.py`, `enemy.gd`, `boss_zombie_elite.gd`):** spritesheets dedicados `walk` e `attack` (4 quadros) para horda e chefes.
  - **Breakdown de Dano & Telemetria (`run_data.gd`, `combat.gd`, `result_screen.gd`, `pause_menu.gd`, `smoke_2d.gd`):** registro de dano por fonte (`ResultScreen` top 4 com %), adaptação de Ficha/Level Up (`INT`/`WIS`/`CHA` + `apex_int`/`apex_wis`/`apex_cha`), `VERSION = "Demo HD-2D 0.8"`, telemetria automática de DPS/TTK para as 6 armas e **130/130 `SMOKE OK`**.
- **Demo HD-2D 0.9 (03/12/2026 — 3º Herói Kael/Rogue, Stealth, Mercado de Caravana, Bardo & `AzlanAnimData`):**
  - **3º Herói Jogável — Kael (`hero_rogue.gd`, `tools/gen_rogue_sprites.py`):** `Adagas Duplas`, `Arco Curto` e `Besta Pesada`, **Passo de Sombra** (2–3 cargas), **Oportunista** (crítico pelas costas / HP cheio / Stealth), **Bomba de Fumaça** (ativa Stealth com reação de `Enemy`/`BossZombieElite`) e **X-Strike** (inalvejável).
  - **Mercado de Caravana & Bardo Orfeo (`save_manager.gd`, `tavern.gd`, `dungeon.gd`, `hud.gd`, `main_menu.gd`):** estoque rotativo a cada 3 runs, Bardo reativo ao lado do brasão da Harpa, Quarto do Herói com 3 heróis jogáveis, `VERSION = "Demo HD-2D 0.9"`, extração de `AzlanAnimData` (`azlan_anim_data.gd`) e **142/142 `SMOKE OK`** cobrindo todas as **9 armas**.
- **Demo HD-2D 1.0 (03/12/2026 — 4º Herói Aldric/Paladino, Escudo de Absorção, 3 Biomas, Portal de Desafio & Música Dinâmica):**
  - **4º Herói Jogável — Aldric (`hero_paladin.gd`, `tools/gen_paladin_sprites.py`):** entra com `Maça Sagrada`, `Martelo da Aurora` e `Lança do Bastião` (+30 HP base), **Investida de Escudo** (empurrão e esmagamento com atordoamento em parede), **Aura Retributiva** (`_on_damage_received` + pulso sagrado), **Julgamento** (pilar radiante + Escudo de Absorção) e **Santuário Inviolável** (cúpula invulnerável + cura/escudo contínuo).
  - **Escudo de Absorção & Música Dinâmica (`hero_base.gd`, `audio_manager.gd`, `boss_zombie_elite.gd`, `training_dummy.gd`):** `add_shield()` / `shield_hp` integrado ao `HUD` (`(+Z ESC)`), `AudioManager.set_boss_enraged()` eleva `pitch_scale` na fúria dos chefes e `TrainingDummy` rastreia `peak_dps` e `crit_hits`.
  - **3 Biomas Visuais, Portal de Desafio & Relíquias (`dungeon.gd`, `save_manager.gd`, `hud.gd`, `main_menu.gd`):** presets alternam `Cripta Sombria`, `Salão das Colunas Gélidas` e `Catacumbas da Peste`; `_challenge_portal` inicia onda elite cronometrada por `+50 Ouro`, `+1 Relíquia` persistente (`SaveManager.relics`) e recompensa de Baú; Quarto do Herói reúne os **4 heróis**; `VERSION = "Demo HD-2D 1.0"`; **156/156 `SMOKE OK`** com todas as **12 armas** calibradas.
- **Demo HD-2D 1.1 (03/12/2026 — Relicário da Harpa, 4 Glifos, Reforja/Transferência de Infusão, Necromante & Esporo Explosivo):**
  - **Relicário da Harpa (`save_manager.gd`, `tavern.gd`, `run_data.gd`, `dungeon.gd`):** estação `_relic_shrine` converte Relíquias do Portal de Desafio em **4 Glifos equipáveis** (`Vanguarda`, `Alquimista`, `Ceifador`, `Bastião`) com bônus ativos e pill/ficha dedicados na UI (`hud.gd`, `pause_menu.gd`, `result_screen.gd`).
  - **Gestão Avançada de 3 Slots (`run_data.gd`, `level_up_system.gd`, `choice_screen.gd`):** quando todos os slots estão cheios, baús passam a oferecer **Reforja de Slot** (`+12% dano` até Nv 5) e **Transferência de Infusão** entre armas.
  - **Novos Arquétipos & Radar Dinâmico (`enemy.gd`, `hud.gd`, `main_menu.gd`):** adicionados **Necromante** (`summoner`) e **Esporo Explosivo** (`bomber`), radar do minimapa mostrando nome do bioma atual + Portal de Desafio, `VERSION = "Demo HD-2D 1.1"`, **166/166 `SMOKE OK`** (`2.69 ms/frame`).
- **Demo HD-2D 1.2 (03/12/2026 — 5º Herói Elara/Clériga, Elenco 5/5 GDD & 15 Armas):**
  - **5º Herói Jogável — Elara (`hero_cleric.gd`, `tools/gen_cleric_sprites.py`):** fecha os 5 heróis previstos no GDD v3.0 com `Chama Sagrada`, `Raio Guiado` e `Maça do Oráculo`, **Passo Etéreo**, **Conduíte Divino** (pill no HUD + golpe carregado após cura), **Chama Guia** (marca + cura) e **Intervenção Divina** (pilar de luz móvel).
  - **Polimento de Fase 2 & Economia (`boss_zombie_elite.gd`, `dungeon.gd`, `run_data.gd`, `main_menu.gd`):** transição de fúria dos chefes com onda de choque violeta/shake/alerta único, `+1 Relíquia` ao derrotar `plague_lord`, proficiências isoladas por herói em tipos compartilhados, `VERSION = "Demo HD-2D 1.2"` e **173/173 `SMOKE OK`** cobrindo todas as **15 armas**.
- **Demo HD-2D 1.3 (03/12/2026 — Modo Infinito, 8 Conquistas, Sprites 4-Quadros Necromante/Bomber & Paridade 100%):**
  - **Modo Infinito (`dungeon.gd`, `tavern.gd`, `save_manager.gd`, `result_screen.gd`):** modo selecionável na porta da Taverna alternando chefes a cada `180 s` com escala `+45% HP` por ciclo, recompensando ciclos sem encerrar a incursão.
  - **8 Conquistas Permanentes (`save_manager.gd`, `tavern.gd`):** marcos permanentes exibidos na 4ª aba da Crônica da Harpa (`first_win`, `slayer_100`, `boss_hunter_3`, `fusion_master`, `relic_collector`, `glyph_bearer`, `endless_5m`, `five_heroes`) + anúncio no pós-run.
  - **Sprites 4-Quadros & Paridade Multi-Herói (`tools/gen_wave13_enemies.py`, `enemy.gd`, `run_data.gd`, `hero_paladin.gd`, `hero_cleric.gd`, `options_builder.gd`):** sheets exclusivos para `Necromante` e `Esporo Explosivo`, `RunData.HERO_META` adaptando dicas/morte/diálogos aos 5 heróis, rótulos neutros em Controles/Contratos, `active_skill_hits` em Paladino/Clériga e **180/180 `SMOKE OK`**.
- **Demo HD-2D 1.4 (03/12/2026 — Identidade Mecânica dos 3 Biomas, Santuários, Seletor de Bioma, Killstreak & `DungeonBiomes`):**
  - **Refatoração & Biomas Vivos (`dungeon_biomes.gd`, `dungeon.gd`, `tavern.gd`, `save_manager.gd`):** dados, layouts e perigos ambientais (`Rajada Glacial` no Gelo, `Poças de Esporos` na Peste) extraídos para `DungeonBiomes`; cada bioma ganhou um **Santuário de Bioma** interativo (`Chama`, `Glacial`, `Peste`) marcado no minimapa; Porta da Taverna permite escolher o bioma preferido (`preferred_biome`).
  - **Sequência de Abates / Killstreak (`run_data.gd`, `hud.gd`, `combat.gd`, `pause_menu.gd`, `result_screen.gd`):** abates consecutivos em até `4,2 s` acumulam Killstreak com marcos em `×10`, `×25` e `×50` (+velocidade/ouro e pill na HUD), persistindo `best_killstreak`; `VERSION = "Demo HD-2D 1.4"`, **187/187 `SMOKE OK`**.
- **Demo HD-2D 1.5 (03/12/2026 — Dificuldades Escaláveis, Alto Contraste para Daltonismo, `TavernPanels` & Compêndio):**
  - **Dificuldades Escaláveis (`run_data.gd`, `dungeon.gd`, `hero_base.gd`, `tavern_panels.gd`, `hud.gd`, `pause_menu.gd`, `result_screen.gd`):** modos `Padrão`, `Veterano` (`1.30×` HP / `1.20×` dano / `+25%` espólio) e `Pesadelo` (`1.65×` HP / `1.45×` dano / `+50%` espólio + `+1 Relíquia` na vitória) alternáveis na porta da Taverna.
  - **Modo Alto Contraste (`options_builder.gd`, `telegraph.gd`, `hazard_zone.gd`, `save_manager.gd`):** opção persistente para daltonismo com paleta Okabe-Ito e anéis duplos brancos em telegraphs e zonas de perigo.
  - **`TavernPanels`, Compêndio & 10 Conquistas (`tavern_panels.gd`, `tavern.gd`, `save_manager.gd`, `main_menu.gd`):** extração dos painéis da Taverna (`-319` linhas em `tavern.gd`), 5ª aba **Compêndio** na Crônica da Harpa, **10 Conquistas permanentes** (`streak_25`, `nightmare_win`), `VERSION = "Demo HD-2D 1.5"` e **194/194 `SMOKE OK`** (`2.74 ms/frame`).
- **Checkpoint 1.5.1 (04/12/2026 — decisão do autor):** apenas **Azlan** fica jogável (`RunData.PLAYABLE_HEROES`). Lyra, Kael, Aldric e Elara saíram da build porque não seguem a identidade visual de Azlan; o código foi preservado e o redesign será feito com o autor. **195/195 `SMOKE OK`**.

## Controles padrão

WASD/setas mover · Mouse mirar · Clique esquerdo/Z atacar · Espaço dash · Q/botão direito Ponteiro de Ferro · R Ultimate · 1/2/3 ou roda trocar arma · E interagir · Esc pausar · F11 tela cheia.

As ações são garantidas em código (`GameManager._ensure_input_actions`), então funcionam mesmo sem o bloco `[input]` no `project.godot`. O mapa antigo com Shift para ultimate e teclas 4–8 de teste foi retirado (o arsenal tem 3 slots).

## Arquitetura

- `scripts/autoloads/`: `EventBus` (sinais), `SaveManager` (novo, persistência), `RunData` (run: 3 slots, infusões, proficiências, XP, recursos), `GameManager` (cenas, input, fim de run idempotente), `AudioManager` (novo, pool de SFX e música).
- `scripts/heroes/hero_azlan.gd`: herói montado em código; resolve acertos via `scripts/combat/combat.gd` (consulta de alvos uma vez por golpe, flags da passiva consumidas uma vez por golpe).
- `scripts/systems/combo_system.gd`: execução temporal com id por execução; `level_up_system.gd`: ofertas.
- `scripts/enemies/enemy.gd` (horda) e `boss_zombie_elite.gd` (herda de `Enemy`).
- `scripts/dungeon/`: arena, diretor de encontros, coletáveis, interações, `map_builder.gd`.
- `scripts/ui/`: HUD, cartas de escolha, pausa, resultado, menu, `ui_kit.gd` (estilo).
- `scripts/vfx/`: `pixel_fx.gd` (reprodutor de spritesheets `assets/vfx/pixelfx/` via `.png` + `.json`), `slash_fx.gd`, números de dano, explosões, raios, antecipações e luz.
- Novos assets em `assets/sprites/game2d/azlan/{sword,axe,spear,raged}/` (animações 2.5D quadro a quadro por golpe), `assets/vfx/pixelfx/` e `assets/audio/game2d/`.
- QA automatizado em `scenes/tests/smoke_2d.tscn` (`scripts/tests/smoke_2d.gd`), validado em Godot 4.6.1 com **38 verificações e 0 falhas** (fluxo menu → taverna → dungeon, compras/save, recuo -35%, combos, PixelFX, chefe, vitória e derrota).

## Arquivos substituídos

`project.godot` (cena principal = menu, autoloads novos, filtro nearest), `scripts/autoloads/{event_bus,game_manager,run_data}.gd`, `scripts/heroes/hero_azlan.gd`, `scripts/systems/combo_system.gd`, `resources/weapons/weapon_data.gd` e os três `.tres` (campos novos de alcance/empurrão/cor), `scenes/heroes/Azlan/hero_azlan.tscn` (não referencia mais o `attack_range_debug.gd` ausente), `scenes/test_scene.tscn` e `scripts/test_scene.gd` (agora redirecionam para a dungeon). `scripts/enemies/enemy_zombie.gd` e `scenes/enemies/enemy_zombie.tscn` ficam intactos e sem uso.

## Limitações conhecidas

- Balanceamento de longo prazo (curva de HP/dano, curva de XP `4 + 3·nível`, percentual de recuo `-35%` e ritmo de spawn) ainda depende de playtests completos além da suíte automatizada.
- Inimigos usam animações procedurais simples sobre sprites frontais espelhados (diferente de Azlan, que já possui spritesheets 2.5D dedicados por direção e golpe).
- **Áudio & Remapeamento:** remapeamento completo de teclas, suporte a Gamepad e canais prioritários/crossfade no `AudioManager` já ativos no protótipo; trilha dedicada de chefe (`music_boss.wav`) opcional entra por camada/pitch até compor faixa própria.
- A base 0.1 da branch `codex/prototype` (save/level up anteriores) não estava acessível na criação deste pacote; este protótipo parte da base da raiz.

## Ferramentas utilizadas / configuradas

- **pixelfx** (efeitos em pixel art, MIT): integrado — spritesheets PNG + JSON exportados em `assets/vfx/pixelfx/` e reproduzidos por `scripts/vfx/pixel_fx.gd` nos ataques, tochas e braseiros.
- **google-flow-mcp** (geração de spritesheets 2.5D de Azlan via Google Flow): utilizado na produção das folhas em `assets/sprites/game2d/azlan/`.
- **blender-mcp** e **blender-skills**: voltados a 3D; ficam em espera para eventual retomada da direção 3D (seção 14 do GDD).

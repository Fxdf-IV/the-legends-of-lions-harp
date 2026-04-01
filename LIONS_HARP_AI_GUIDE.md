# 🦁 The Legends of Lion's Harp — Guia para IA de Código

> Este arquivo define as regras, padrões e contexto de design que a IA deve seguir em TODOS os momentos ao trabalhar neste projeto. Leia este arquivo inteiro antes de escrever ou modificar qualquer código.

---

## 1. CONTEXTO DO PROJETO

**Jogo:** The Legends of Lion's Harp
**Gênero:** Action Roguelite (Survivor-like) com Gestão de Taverna
**Engine:** Godot 4
**Linguagem:** GDScript (principal). C# apenas se performance exigir — não migrar sem instrução explícita do dev.
**Fase atual:** Demo — escopo reduzido e deliberado (ver Seção 7)

### Loop Principal
```
Aventura na Dungeon (~15 min na demo) → Coleta de Recursos → Gestão na Taverna → Nova Run
```

### Sistemas Core (que a IA deve conhecer profundamente)
- **Arsenal de 3 Slots:** o jogador carrega 3 armas alternáveis via teclas 1/2/3 ou scroll
- **ComboSystem:** cada arma define seu próprio moveset via `ComboMove` Resources — corpo e arma animam em camadas separadas e sincronizadas
- **Infusões:** poderes da run oferecidos no level up (como bênçãos no Hades) — independentes das armas
- **Fusão Elite:** quando 2 infusões DIFERENTES chegam ao nível máximo, as armas se transformam e interagem
- **Atributos:** FOR, DEX, CON (físicos) e INT, WIS, CHA (arcanos) — máximo 20 por run
- **Evolução de Kit:** upgrade inicial ao entrar na dungeon + 1 upgrade por boss derrotado (máx nível 3 por habilidade)

---

## 2. COMPORTAMENTO DA IA

### ✅ SEMPRE fazer
- Ler os arquivos relevantes antes de modificar qualquer coisa
- Perguntar antes de criar um novo sistema se já pode existir um parecido
- Comentar funções não triviais explicando o "por quê", não só o "o quê"
- Seguir os padrões de nomenclatura e estrutura de pastas deste guia
- Implementar o mínimo necessário para a funcionalidade funcionar — sem over-engineering
- Ao adicionar uma feature, verificar se ela é escopo da demo (Seção 7) antes de implementar
- Respeitar os autoloads existentes: **EventBus, GameManager, RunData** já estão implementados — não recriar

### ❌ NUNCA fazer
- Reescrever um sistema existente sem instrução explícita
- Criar arquivos fora da estrutura de pastas definida
- Usar `get_node()` com string dentro de `_process()` ou `_physics_process()`
- Criar singletons além dos já definidos — GameManager, RunData, EventBus, AudioManager, SaveManager
- Implementar sistemas fora do escopo da demo sem aprovação
- Inventar nomes de sistemas, heróis ou mecânicas — usar sempre os nomes do GDD
- Usar `await` dentro de loops de física
- Deixar `print()` de debug no código sem um comentário `# DEBUG`
- Criar animações combinadas "personagem_com_arma" — corpo e arma sempre em camadas separadas

### ⚠️ Quando não souber
Se não tiver certeza de como integrar com um sistema existente:
1. Descreva o que pretende fazer em um comentário
2. Pergunte ao dev antes de implementar
3. Nunca assuma — roguelites têm muitos sistemas interdependentes

---

## 3. ESTRUTURA DE PASTAS

```
res://
├── scenes/
│   ├── heroes/           # Cenas de heróis (hero_azlan.tscn)
│   ├── enemies/          # Cenas de inimigos (enemy_zombie.tscn)
│   ├── bosses/           # Cenas de bosses
│   ├── weapons/          # Cenas de armas e projéteis
│   ├── infusions/        # Cenas e efeitos de infusões
│   ├── ui/               # HUD, menus, telas
│   ├── dungeon/          # Mapa, salas, pontos de interesse
│   └── tavern/           # Cenas da taverna (meta-loop)
├── scripts/
│   ├── heroes/           # Scripts de heróis (hero_azlan.gd)
│   ├── enemies/          # Scripts de inimigos (enemy_zombie.gd)
│   ├── systems/          # Sistemas reutilizáveis (combo_system.gd, arsenal_system.gd...)
│   ├── ui/               # Scripts de UI
│   ├── dungeon/          # Scripts do mapa e geração
│   └── tavern/           # Scripts da taverna
├── resources/
│   ├── heroes/           # HeroData (.tres)
│   ├── weapons/          # WeaponData e ComboMove (.tres)
│   ├── infusions/        # InfusionData (.tres)
│   ├── enemies/          # EnemyData (.tres)
│   └── bosses/           # BossData (.tres)
├── animations/
│   ├── body/             # AnimationLibrary do corpo (body_library.res)
│   ├── sword/            # AnimationLibrary da espada (sword_library.res)
│   ├── axe/              # AnimationLibrary do machado (axe_library.res)
│   └── spear/            # AnimationLibrary da lança (spear_library.res)
├── assets/
│   ├── sprites/
│   │   ├── heroes/       # azlan_default.png, azlan_ultimate.png
│   │   ├── enemies/
│   │   └── weapons/
│   ├── audio/
│   │   ├── sfx/
│   │   └── music/
│   └── fonts/
└── autoloads/            # EventBus.gd, GameManager.gd, RunData.gd (JÁ EXISTEM)
```

---

## 4. ESTADO ATUAL DO PROJETO (não recriar o que já existe)

### ✅ Autoloads implementados — preservar integralmente

| Arquivo | Função |
|---|---|
| `EventBus.gd` | Hub central de signals. Toda comunicação entre sistemas passa por aqui |
| `GameManager.gd` | Estado da run (MENU → PLAYING → PAUSED → GAME_OVER/VICTORY). Tem `start_run()`, `pause_game()`, `end_run()` |
| `RunData.gd` | Banco de dados da run: atributos FOR/DEX/CON/INT/WIS/CHA, 3 slots de armas, nível, XP, flags de ataque |

### ✅ Scripts funcionais — não reescrever sem instrução

| Arquivo | Função |
|---|---|
| `hero_azlan.gd` | Movimento, dash com i-frames, ultimate, receber dano |
| `enemy_zombie.gd` | Perseguição e hitbox de dano |
| `test_scene.gd` | Orquestrador da cena de teste |

### 📐 Layers de física (não alterar)
- Layer 1 = herói
- Layer 2 = inimigos
- Layer 4 = hurtbox/hitbox
- Layer 8 = herói em dash (fantasma — invulnerável)

---

## 5. PADRÕES DE NOMENCLATURA

### Arquivos
```
hero_azlan.tscn / hero_azlan.gd
enemy_zombie.tscn / enemy_zombie.gd
weapon_long_sword_data.tres
combo_move_sword_1.tres
infusion_fire_data.tres
body_library.res          # AnimationLibrary do corpo
sword_library.res         # AnimationLibrary da espada
```

### GDScript
```gdscript
class_name ComboSystem          # PascalCase
var combo_index: int = 0        # snake_case
const MAX_WEAPON_SLOTS: int = 3 # SCREAMING_SNAKE_CASE

signal weapon_switched(from_slot: int, to_slot: int)  # verbo no passado
signal combo_hit(move: ComboMove, index: int)

enum HeroState { IDLE, MOVING, DASHING, ATTACKING, DEAD }

@export var weapon_data: WeaponData   # sempre tipado
@onready var _anim_player: AnimationPlayer = $AnimationPlayer  # prefixo _
```

---

## 6. SISTEMAS CORE — COMO IMPLEMENTAR

### 6.1 Arquitetura de Animação (CRÍTICO — ler antes de criar qualquer animação)

**Regra de ouro:** corpo e arma NUNCA são animados juntos em uma mesma animação. Sempre em camadas separadas e sincronizadas via AnimationPlayer com tracks independentes.

#### Estrutura de nós do herói
```
CharacterBody2D (hero_azlan)
├── AnimationPlayer          ← todas as AnimationLibraries aqui
├── AnimationTree            ← lógica de state machine e blending
├── Node2D (body_pivot)      ← rotaciona para as 8 direções
│   ├── Sprite2D (body)      ← sprite do personagem SEM arma
│   └── Node2D (weapon_anchor)
│       └── Sprite2D (weapon_sprite)  ← sprite da arma atual, trocado via código
└── HitboxManager
```

#### AnimationLibraries — o que criar
```
AnimationPlayer contém:
├── AnimationLibrary "body"    ← animações do CORPO (uma vez, para todos os heróis)
│   ├── body/idle
│   ├── body/walk_8dir         (BlendSpace2D — 8 direções)
│   ├── body/dash
│   ├── body/hurt
│   ├── body/swing_horizontal  ← corpo inclina para swing lateral
│   ├── body/swing_vertical    ← corpo inclina para swing vertical
│   ├── body/thrust            ← corpo avança com ombro (estocada)
│   ├── body/spin_360          ← corpo gira (machado)
│   └── body/combo_finisher    ← movimento de finalização
├── AnimationLibrary "sword"   ← sprite da espada em movimento
├── AnimationLibrary "axe"     ← sprite do machado em movimento
└── AnimationLibrary "spear"   ← sprite da lança em movimento
```

#### 8 direções sem multiplicar animações
```gdscript
# Ataques criados apenas de frente/lado
# Flip horizontal + rotação leve do weapon_anchor cobrem as 8 direções
func _apply_direction_to_attack(direction: Vector2) -> void:
    _body_sprite.flip_h = direction.x < 0
    _weapon_anchor.rotation_degrees = direction.y * 15.0  # -15º a +15º
```

### 6.2 WeaponData e ComboMove (Resources)

```gdscript
# resources/weapons/weapon_data.gd
class_name WeaponData
extends Resource

enum WeaponType { SWORD, AXE, SPEAR, BOW, CROSSBOW, DAGGER, MACE, HAMMER }

@export var weapon_name: String
@export var weapon_type: WeaponType
@export var sprite: Texture2D
@export var hand_offset: Vector2
@export var proficiency_required: Array[String] = []  # ex: ["azlan", "paladin"]
@export var combo_moves: Array[ComboMove] = []
@export var base_damage: float = 10.0
@export var primary_attr: String = "FOR"   # atributo principal de escalonamento
@export var secondary_attr: String = "DEX" # atributo secundário
```

```gdscript
# resources/weapons/combo_move.gd
class_name ComboMove
extends Resource

@export var body_animation: String       # ex: "body/swing_horizontal"
@export var weapon_animation: String     # ex: "axe/attack_1"
@export var duration: float = 0.4
@export var damage_frame: int = 8        # frame exato em que o dano é aplicado
@export var movement_impulse: Vector2    # avanço do corpo (ex: estocada)
@export var can_cancel_after_frame: int = 12
@export var damage_multiplier: float = 1.0
```

**Exemplos de moveset configurados como Resource:**

Espada Longa (3 moves):
```
[0] body/swing_horizontal + sword/attack_1 | duration 0.40 | damage_frame  8
[1] body/swing_vertical   + sword/attack_2 | duration 0.40 | damage_frame  8
[2] body/thrust           + sword/attack_3 | duration 0.50 | damage_frame 10 | impulse(60,0)
```

Machado Pesado (3 moves):
```
[0] body/swing_horizontal + axe/attack_1   | duration 0.55 | damage_frame 10
[1] body/swing_vertical   + axe/attack_2   | duration 0.55 | damage_frame 10
[2] body/spin_360         + axe/attack_3   | duration 0.80 | damage_frame 15
```

Lança (5 moves):
```
[0] body/thrust           + spear/attack_1 | duration 0.60 | damage_frame 12
[1] body/swing_horizontal + spear/attack_2 | duration 0.25 | damage_frame  5
[2] body/swing_vertical   + spear/attack_3 | duration 0.25 | damage_frame  5
[3] body/swing_horizontal + spear/attack_4 | duration 0.25 | damage_frame  5
[4] body/thrust           + spear/attack_5 | duration 0.70 | damage_frame 14 | impulse(80,0)
```

### 6.3 ComboSystem

```gdscript
# scripts/systems/combo_system.gd
# Escuta: EventBus.attack_requested, EventBus.weapon_equipped
# Emite:  EventBus.combo_hit(move, index), EventBus.combo_finished()

func request_attack() -> void:
    if _current_weapon == null or _is_attacking:
        return
    var move = _current_weapon.combo_moves[_combo_index]
    _execute_move(move)
    _combo_index = (_combo_index + 1) % _current_weapon.combo_moves.size()

func _execute_move(move: ComboMove) -> void:
    _is_attacking = true
    # Corpo e arma tocam em tracks separadas — nunca numa animação combinada
    _anim_player.play(move.body_animation)
    _weapon_anim_player.play(move.weapon_animation)
    if move.movement_impulse != Vector2.ZERO:
        EventBus.emit_signal("apply_movement_impulse", move.movement_impulse)
    # Dano aplicado no frame exato
    var frame_time = move.damage_frame / 60.0
    await get_tree().create_timer(frame_time).timeout
    EventBus.emit_signal("combo_hit", move, _combo_index - 1)
```

### 6.4 Sistema de Proficiência e Item de Exceção

```gdscript
# Verificação ao equipar — em RunData
func can_equip_weapon(weapon: WeaponData) -> bool:
    if can_ignore_proficiency:  # flag ativada por item especial
        return true
    return RunData.hero_type in weapon.proficiency_required

# Item especial — injeta AnimationLibrary da arma se não estiver carregada
func unlock_weapon_for_hero(weapon: WeaponData, hero: CharacterBody2D) -> void:
    var lib_name = WeaponData.WeaponType.keys()[weapon.weapon_type].to_lower()
    var anim_player = hero.get_node("AnimationPlayer")
    if not anim_player.has_animation_library(lib_name):
        var lib = load("res://animations/%s/%s_library.res" % [lib_name, lib_name])
        anim_player.add_animation_library(lib_name, lib)
    # Penalidade visual: herói fora da proficiência anima 30% mais lento
    # Comunica desconforto sem precisar de animação nova
    RunData.set_attack_flag("out_of_proficiency_penalty", 1.3)
```

### 6.5 Arsenal de 3 Slots

```gdscript
# Em RunData — já implementado. Não recriar.
var weapon_slots: Array[WeaponData] = [null, null, null]
var active_slot: int = 0

func switch_weapon(slot: int) -> void:
    if slot == active_slot: return
    var previous_slot = active_slot
    active_slot = slot
    EventBus.emit_signal("weapon_switched", previous_slot, active_slot)
    # Maestria de Troca do Azlan ESCUTA este signal — não chamar diretamente
```

### 6.6 Escalonamento de Atributos

```gdscript
# + = escala principal (maior ganho por ponto)
# - = escala secundária (menor ganho por ponto, mas sempre positivo)
func calculate_scaled_damage(base: float, primary: String, secondary: String) -> float:
    return base + RunData.attributes[primary] * 1.5 + RunData.attributes[secondary] * 0.5
```

---

## 7. ESCOPO DA DEMO — O QUE IMPLEMENTAR AGORA

### ✅ Na demo
- Herói: **apenas Azlan**
- Dungeon: **1 dungeon, ~15 minutos, 3 bosses**
- Arsenal: **Espada Longa, Machado Pesado, Lança** (armas físicas do Azlan)
- Infusões: **4 a 6 infusões, 2 Fusões Elite**
- Level up: **sistema completo com probabilidades do GDD Seção 6.1**
- Evolução de kit: **upgrade inicial + upgrades de boss (máx nível 3)**
- Taverna: **Forja + Altar apenas**
- Eventos: **NPC Mercador + Invasão Elite**

### ❌ Fora da demo — não implementar ainda
- Heróis 2–5 (Mago, Rogue, Paladino, Clérigo)
- Magias e arsenal de casters
- Cristal de Fuga / Extração Segura
- Taverna completa
- Pool completo de infusões (10–15)
- Dungeon completa (30 min / 5 bosses)
- Co-op

> Se uma feature não está na lista "Na demo", adicionar `# TODO: jogo completo` e não implementar.

---

## 8. REGRAS DE PERFORMANCE

```gdscript
# ❌ NUNCA dentro de _process/_physics_process
get_node("caminho/string")
get_tree().get_nodes_in_group("x")

# ✅ Projéteis e efeitos — usar object pool
var bullet = BulletPool.get_bullet()
bullet.fire(global_position, direction)

# ✅ Pathfinding — throttle obrigatório
const PATH_RECALC_INTERVAL: float = 0.2

# ✅ Comunicação — signals, não polling
EventBus.attribute_changed.connect(_on_attribute_changed)
```

---

## 9. HERÓIS — REFERÊNCIA RÁPIDA

### Azlan (único herói da demo)
- **Atributos:** FOR ↑↑  DEX ↑↑  CON ↑
- **Sprites:** `azlan_default.png` (normal) | `azlan_ultimate.png` (ultimate ativa)
- **Dash:** Passo do Predador — i-frames, escala DEX. **JÁ IMPLEMENTADO.**
- **Passiva:** Maestria de Troca — escuta `weapon_switched`, flags `guaranteed_crit` + `knockback_multiplier`
- **Ativa:** Ponteiro de Ferro — estocada, aplica Vulnerabilidade. Escala +DEX / -FOR
- **Ultimate:** Desafiando a Morte — imortalidade + cura. Troca sprite para `azlan_ultimate.png`. Carga: abates + trocas de arma
- **Proficiências:** Espada Longa, Machado Pesado, Lança (demo)

---

## 10. GLOSSÁRIO — NOMES CANÔNICOS

| Conceito | Nome Canônico | Nunca usar |
|---|---|---|
| Os 3 slots de equipamento | `weapon_slots` | inventory, loadout, equipment |
| Trocar entre slots | `switch_weapon` | swap, change, select |
| Moveset de uma arma | `combo_moves` | attacks, moveset, sequence |
| Move individual do combo | `ComboMove` | Attack, Step, Action |
| Sistema de poderes da run | `infusion` | buff, enchant, power |
| Fusão de duas infusões | `elite_fusion` | merge, combine, evolve |
| Subir de nível | `level_up` | level, upgrade, rank |
| Buffs de estilo de jogo | `proficiency` | mastery, trait, perk |
| Ataque especial carregado | `ultimate` | super, special, ult |
| Habilidade sempre ativa | `passive_skill` | passive, trait, aura |
| Habilidade com cooldown | `active_skill` | skill, ability, spell |
| Hub entre runs | `tavern` | base, hub, home |
| Recursos de crafting | `scrap`, `gold`, `xp`, `relics`, `plasma` | — |
| Biblioteca de animação do corpo | `body_library` | character_anim, hero_anim |
| Ponto de ancoragem da arma | `weapon_anchor` | hand, grip, hold_point |

---

## 11. SIGNALS DO EVENTBUS — TABELA COMPLETA

Todos os signals devem ser declarados em `EventBus.gd`. Nunca criar signals ad-hoc.

| Signal | Quem emite | Quem escuta |
|---|---|---|
| `weapon_switched(from, to)` | RunData | ComboSystem, HeroAzlan, HUD |
| `weapon_equipped(slot, weapon)` | RunData | ComboSystem, HUD |
| `attack_requested()` | HeroAzlan (input) | ComboSystem |
| `combo_hit(move, index)` | ComboSystem | DamageSystem, HUD |
| `combo_finished()` | ComboSystem | HeroAzlan |
| `apply_movement_impulse(impulse)` | ComboSystem | HeroAzlan |
| `attribute_changed(attr, value)` | RunData | HeroAzlan, HUD |
| `enemy_killed(enemy)` | EnemyBase | RunData (XP + carga Ultimate) |
| `level_up_triggered(options)` | LevelUpSystem | UI |
| `hero_died()` | HeroAzlan | GameManager |

---

*Este guia é um documento vivo. Atualize-o sempre que um novo padrão for estabelecido.*
*Versão: 2.0 — Lion's Harp Demo*

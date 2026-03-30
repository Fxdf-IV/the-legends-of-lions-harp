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
- **Arsenal de 3 Slots:** o jogador carrega 3 armas/magias alternáveis via teclas 1/2/3 ou scroll
- **Infusões:** poderes da run oferecidos no level up (como bênçãos no Hades) — independentes das armas
- **Fusão Elite:** quando 2 infusões DIFERENTES chegam ao nível máximo, as armas se transformam e passam a interagir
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

### ❌ NUNCA fazer
- Reescrever um sistema existente sem instrução explícita
- Criar arquivos fora da estrutura de pastas definida
- Usar `get_node()` com string dentro de `_process()` ou `_physics_process()`
- Criar singletons desnecessários — usar apenas os definidos na Seção 5
- Implementar sistemas fora do escopo da demo sem aprovação
- Inventar nomes de sistemas, heróis ou mecânicas — usar sempre os nomes do GDD
- Usar `await` dentro de loops de física
- Deixar `print()` de debug no código sem um comentário `# DEBUG`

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
│   ├── heroes/           # Cenas de heróis jogáveis (hero_azlan.tscn, etc.)
│   ├── enemies/          # Cenas de inimigos (enemy_goblin.tscn, etc.)
│   ├── bosses/           # Cenas de bosses (boss_01.tscn, etc.)
│   ├── weapons/          # Cenas de armas e projéteis
│   ├── infusions/        # Cenas e efeitos de infusões
│   ├── ui/               # HUD, menus, telas
│   ├── dungeon/          # Mapa, salas, pontos de interesse
│   └── tavern/           # Cenas da taverna (meta-loop)
├── scripts/
│   ├── heroes/           # Scripts de heróis
│   ├── enemies/          # Scripts de inimigos
│   ├── systems/          # Sistemas globais (arsenal, infusion, level_up, etc.)
│   ├── ui/               # Scripts de UI
│   ├── dungeon/          # Scripts do mapa e geração
│   └── tavern/           # Scripts da taverna
├── resources/
│   ├── heroes/           # Resources de dados de heróis (.tres)
│   ├── weapons/          # Resources de dados de armas (.tres)
│   ├── infusions/        # Resources de dados de infusões (.tres)
│   ├── enemies/          # Resources de dados de inimigos (.tres)
│   └── bosses/           # Resources de dados de bosses (.tres)
├── assets/
│   ├── sprites/          # Sprites e spritesheets organizados por categoria
│   ├── audio/
│   │   ├── sfx/          # Efeitos sonoros
│   │   └── music/        # Trilha sonora
│   └── fonts/            # Fontes do jogo
└── autoloads/            # Scripts de autoload/singletons
```

---

## 4. PADRÕES DE NOMENCLATURA

### Arquivos e Cenas
```
# Cenas: snake_case com prefixo de categoria
hero_azlan.tscn
enemy_goblin.tscn
boss_stone_golem.tscn
weapon_long_sword.tscn
infusion_fire.tscn
ui_hud.tscn

# Scripts: mesmo nome da cena
hero_azlan.gd
enemy_goblin.gd

# Resources de dados: sufixo _data
hero_azlan_data.tres
weapon_long_sword_data.tres
infusion_fire_data.tres
```

### GDScript
```gdscript
# Classes: PascalCase
class_name HeroAzlan

# Variáveis e funções: snake_case
var current_hp: int = 100
var max_hp: int = 100

func take_damage(amount: int) -> void:
    pass

# Constantes: SCREAMING_SNAKE_CASE
const MAX_WEAPON_SLOTS: int = 3
const BASE_DASH_FRAMES: int = 10

# Signals: snake_case com verbo no passado
signal weapon_equipped(slot: int, weapon: WeaponData)
signal hero_died()
signal level_up_triggered(options: Array)

# Enums: PascalCase com valores em SCREAMING_SNAKE_CASE
enum HeroState {
    IDLE,
    MOVING,
    DASHING,
    ATTACKING,
    DEAD
}

# Exports: sempre tipados
@export var hero_data: HeroData
@export var move_speed: float = 200.0

# Onready: prefixo _
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hitbox: Area2D = $Hitbox
```

---

## 5. AUTOLOADS (SINGLETONS)

Apenas estes singletons são permitidos. Não criar novos sem instrução explícita.

```
GameManager      # Estado geral da run (rodando, pausada, encerrada)
RunData          # Dados da run atual (atributos, armas, infusões, nível)
EventBus         # Sistema global de signals para comunicação entre sistemas
AudioManager     # Controle de música e SFX
SaveManager      # Persistência de dados da taverna entre runs
```

### Como usar o EventBus
```gdscript
# Emitir um evento global
EventBus.emit_signal("enemy_killed", enemy)

# Escutar um evento global
EventBus.enemy_killed.connect(_on_enemy_killed)
```

### Nunca fazer comunicação direta entre sistemas não relacionados
```gdscript
# ❌ ERRADO — ArsenalSystem não deve conhecer UIManager
ArsenalSystem.get_node("../../UI/HUD").update_weapon_slot()

# ✅ CORRETO — usar EventBus
EventBus.emit_signal("weapon_slot_changed", slot_index, weapon_data)
```

---

## 6. SISTEMAS CORE — COMO IMPLEMENTAR

### 6.1 Arsenal de 3 Slots

O arsenal é o coração do jogo. Cada slot pode conter uma arma física ou uma magia.

```gdscript
# Estrutura esperada em RunData
var weapon_slots: Array[WeaponData] = [null, null, null]  # 3 slots
var active_slot: int = 0

# Trocar slot — DEVE emitir signal para UI e para PassiveSkill (Maestria de Troca)
func switch_weapon(slot: int) -> void:
    if slot == active_slot:
        return
    var previous_slot = active_slot
    active_slot = slot
    EventBus.emit_signal("weapon_switched", previous_slot, active_slot)
```

**Regra:** A Maestria de Troca do Azlan ESCUTA o signal `weapon_switched` — não chamar diretamente.

### 6.2 Sistema de Atributos

```gdscript
# Atributos em RunData — nunca ultrapassar 20
var attributes: Dictionary = {
    "FOR": 0, "DEX": 0, "CON": 0,
    "INT": 0, "WIS": 0, "CHA": 0
}
const MAX_ATTRIBUTE: int = 20

func add_attribute(attr: String, amount: int) -> void:
    attributes[attr] = min(attributes[attr] + amount, MAX_ATTRIBUTE)
    EventBus.emit_signal("attribute_changed", attr, attributes[attr])
```

**Escalonamento de habilidades:**
- `+FOR` = escala bem com Força (multiplicador maior)
- `-CON` = ainda escala positivamente com CON, mas com multiplicador menor
- Nunca usar escalonamento negativo — é sempre positivo, só com taxas diferentes

```gdscript
# Exemplo de cálculo de dano com escalonamento duplo
func calculate_skill_damage(base: float) -> float:
    var for_bonus = attributes["FOR"] * 1.5   # escala principal (+)
    var con_bonus = attributes["CON"] * 0.5   # escala secundária (-)
    return base + for_bonus + con_bonus
```

### 6.3 Sistema de Infusões

As infusões são INDEPENDENTES das armas. Qualquer arma pode ter qualquer infusão.

```gdscript
# Infusão é armazenada no slot, não na arma
class_name WeaponSlotState
var weapon: WeaponData
var infusion: InfusionData = null
var infusion_level: int = 0  # 0 = sem infusão, 1-3 = níveis

# Fusão Elite ocorre quando 2 slots têm infusões DIFERENTES ambas no nível 3
func check_elite_fusion() -> bool:
    var maxed_infusions = []
    for slot in RunData.weapon_slots_state:
        if slot.infusion != null and slot.infusion_level >= 3:
            maxed_infusions.append(slot.infusion)
    # Precisa de 2 infusões DIFERENTES no máximo
    return maxed_infusions.size() >= 2 and maxed_infusions[0].type != maxed_infusions[1].type
```

### 6.4 Sistema de Level Up

```gdscript
# Ao subir de nível, gerar 3 opções baseadas nas probabilidades da tabela do GDD
# Probabilidades dependem de quantas armas estão equipadas
func generate_level_up_options() -> Array:
    var equipped_count = RunData.get_equipped_weapon_count()
    var options = []
    # Ver GDD Seção 6.1 para tabela de probabilidades
    # 1 arma: 100% atrib, 45% nova arma, 155% proficiência
    # 2 armas: 80% atrib, 20% nova arma, 180% proficiência
    # 3 armas: 50% atrib, 0% nova arma, 50% proficiência
    return options
```

### 6.5 Dash com I-Frames

```gdscript
# I-frames durante o dash — o personagem é invulnerável
# Sugestão: 8-12 frames a 60fps (ver GDD Seção 12.2)
const DASH_IFRAME_DURATION: float = 0.15  # ~9 frames a 60fps

func _start_dash() -> void:
    state = HeroState.DASHING
    _hitbox.set_deferred("monitoring", false)   # desativa hitbox
    _hurtbox.set_deferred("monitorable", false) # desativa hurtbox
    await get_tree().create_timer(DASH_IFRAME_DURATION).timeout
    _hitbox.set_deferred("monitoring", true)
    _hurtbox.set_deferred("monitorable", true)
    # continuar lógica do dash...
```

---

## 7. ESCOPO DA DEMO — O QUE IMPLEMENTAR AGORA

### ✅ Na demo
- Herói: **apenas Azlan**
- Dungeon: **1 dungeon, ~15 minutos, 3 bosses**
- Arsenal: **armas físicas do Azlan + 4 a 6 armas no pool**
- Infusões: **4 a 6 infusões, 2 Fusões Elite**
- Level up: **sistema completo**
- Evolução de kit: **upgrade inicial + upgrades de boss**
- Taverna: **Forja + Altar apenas**
- Eventos: **NPC Mercador + Invasão Elite**

### ❌ Fora da demo — não implementar ainda
- Heróis 2–5 (Mago, Rogue, Paladino, Clérigo)
- Magias (exclusivas dos casters)
- Cristal de Fuga / Extração Segura
- Taverna completa (Biblioteca, Mercado, Missões)
- Pool completo de infusões (10–15)
- Dungeon completa (30 min / 5 bosses)
- Co-op

> Se uma feature não está na lista "Na demo", criar um comentário `# TODO: jogo completo` e não implementar.

---

## 8. REGRAS DE PERFORMANCE

O jogo pode ter centenas de inimigos na tela nos minutos finais. Performance é crítica.

### Proibições em `_process()` e `_physics_process()`
```gdscript
# ❌ NUNCA fazer dentro de _process
get_node("caminho/para/no")          # cache no @onready
get_tree().get_nodes_in_group("x")   # cache ou usar signals
File.open(...)                        # nunca I/O em loop de física
```

### Object Pooling para projéteis e efeitos
```gdscript
# ❌ ERRADO — instanciar e deletar todo frame
func shoot() -> void:
    var bullet = BULLET_SCENE.instantiate()
    add_child(bullet)
    # bullet se auto-destroi depois

# ✅ CORRETO — usar pool
func shoot() -> void:
    var bullet = BulletPool.get_bullet()
    bullet.fire(global_position, direction)
```

### Inimigos — usar NavigationAgent2D com throttle
```gdscript
# Não recalcular pathfinding todo frame
const PATH_RECALC_INTERVAL: float = 0.2
var _path_timer: float = 0.0

func _physics_process(delta: float) -> void:
    _path_timer += delta
    if _path_timer >= PATH_RECALC_INTERVAL:
        _path_timer = 0.0
        _recalculate_path()
```

### Signals em vez de polling
```gdscript
# ❌ ERRADO — checar estado todo frame
func _process(delta):
    if RunData.attributes["FOR"] > 15:
        _update_damage_bonus()

# ✅ CORRETO — reagir ao evento
func _ready():
    EventBus.attribute_changed.connect(_on_attribute_changed)

func _on_attribute_changed(attr: String, value: int) -> void:
    if attr == "FOR":
        _update_damage_bonus()
```

---

## 9. HERÓIS — REFERÊNCIA RÁPIDA

### Azlan (único herói da demo)
- **Atributos:** FOR ↑↑  DEX ↑↑  CON ↑
- **Dash:** Passo do Predador — dash físico com i-frames, escala com DEX
- **Passiva:** Maestria de Troca — ao trocar de arma, próximo ataque recebe Crítico 100% + Knockback. Escala com FOR
- **Ativa:** Ponteiro de Ferro — estocada em linha reta, aplica Vulnerabilidade. Escala +DEX / -FOR
- **Ultimate:** Desafiando a Morte — imortalidade por X segundos, ataques curam HP. Carga: abates + trocas de arma
- **Proficiências:** todas as armas físicas (corpo-a-corpo e distância)

### Heróis futuros (não implementar na demo)
Mago, Rogue, Paladino, Clérigo — documentados no GDD, implementados após a demo.

---

## 10. GLOSSÁRIO — NOMES CANÔNICOS

Usar sempre estes nomes no código, comentários e variáveis. Nunca inventar sinônimos.

| Conceito | Nome Canônico | Nunca usar |
|---|---|---|
| Os 3 slots de equipamento | `weapon_slots` | inventory, loadout, equipment |
| Trocar entre slots | `switch_weapon` | swap, change, select |
| Sistema de poderes da run | `infusion` | buff, enchant, power |
| Fusão de duas infusões | `elite_fusion` | merge, combine, evolve |
| Subir de nível | `level_up` | level, upgrade, rank |
| Buffs de estilo de jogo | `proficiency` | mastery, trait, perk |
| Ataque especial carregado | `ultimate` | super, special, ult |
| Habilidade sempre ativa | `passive_skill` | passive, trait, aura |
| Habilidade com cooldown | `active_skill` | skill, ability, spell |
| Hub entre runs | `tavern` | base, hub, home |
| Recursos de crafting | `scrap` (Sucata), `gold` (Ouro), `xp`, `relics`, `plasma` | - |

---

## 11. EXEMPLO DE ARQUIVO BEM ESCRITO

```gdscript
# scripts/heroes/hero_azlan.gd
class_name HeroAzlan
extends CharacterBody2D

# ─── Configuração ────────────────────────────────────────────────────────────
@export var hero_data: HeroData

const DASH_IFRAME_DURATION: float = 0.15
const DASH_SPEED_MULTIPLIER: float = 3.0

# ─── Estado ──────────────────────────────────────────────────────────────────
var state: HeroState = HeroState.IDLE
var _is_invulnerable: bool = false

# ─── Nós ─────────────────────────────────────────────────────────────────────
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _active_skill_cooldown: Timer = $ActiveSkillCooldown

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
    EventBus.weapon_switched.connect(_on_weapon_switched)

func _physics_process(delta: float) -> void:
    match state:
        HeroState.IDLE, HeroState.MOVING:
            _handle_movement(delta)
        HeroState.DASHING:
            pass  # movimento controlado pela coroutine do dash

# ─── Movimento ───────────────────────────────────────────────────────────────
func _handle_movement(delta: float) -> void:
    var direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    velocity = direction * hero_data.move_speed
    state = HeroState.MOVING if direction != Vector2.ZERO else HeroState.IDLE
    move_and_slide()

# ─── Dash (Passo do Predador) ─────────────────────────────────────────────────
# I-frames durante toda a duração do dash.
# Distância e duração escalam com DEX (ver GDD Seção 5, Azlan).
func start_dash() -> void:
    if state == HeroState.DASHING:
        return
    state = HeroState.DASHING
    _set_invulnerable(true)
    var dash_dir = _get_input_direction()
    var dex_bonus = RunData.attributes["DEX"] * 0.02  # +2% por ponto de DEX
    velocity = dash_dir * hero_data.base_speed * DASH_SPEED_MULTIPLIER * (1.0 + dex_bonus)
    await get_tree().create_timer(DASH_IFRAME_DURATION).timeout
    _set_invulnerable(false)
    state = HeroState.IDLE

# ─── Maestria de Troca (Passiva) ──────────────────────────────────────────────
# Ao trocar de arma, o próximo ataque recebe Crítico 100% + Knockback aumentado.
# Escala com FOR.
func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
    RunData.set_next_attack_flag("guaranteed_crit", true)
    var knockback_bonus = RunData.attributes["FOR"] * 0.05
    RunData.set_next_attack_flag("knockback_multiplier", 1.0 + knockback_bonus)

# ─── Utilitários ─────────────────────────────────────────────────────────────
func _set_invulnerable(value: bool) -> void:
    _is_invulnerable = value
    _hurtbox.set_deferred("monitorable", not value)

func _get_input_direction() -> Vector2:
    return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
```

---

*Este guia é um documento vivo. Atualize-o sempre que um novo padrão for estabelecido no projeto.*
*Versão: 1.0 — Lion's Harp Demo*

# scripts/enemies/enemy_zombie.gd
# Inimigo Zumbi — lógica básica de movimentação e detecção de dano.
# Persegue o jogador em linha reta. Ao tocar no Hurtbox do herói, emite signal de dano.
class_name EnemyZombie
extends CharacterBody2D

# ─── Configuração ───────────────────────────────────────────────────────────────────
@export var move_speed: float = 80.0
@export var max_hp: float = 30.0 # Vida máxima do zumbi

var _hp: float = max_hp # Vida atual

# ─── Estado ──────────────────────────────────────────────────────────────────
# Referência ao alvo cacheada no _ready — NUNCA buscar em _process
var _target: CharacterBody2D = null

# ─── Nós ─────────────────────────────────────────────────────────────────────
@onready var _hitbox: Area2D = $Hitbox

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	add_to_group("enemy")
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	# Escuta combo_hit para receber dano quando o herói atacar
	EventBus.combo_hit.connect(_on_combo_hit)
	_hp = max_hp

func _physics_process(_delta: float) -> void:
	if _target == null:
		return
	# Perseguição direta — sem pathfinding por enquanto (placeholder para NavigationAgent2D)
	var direction: Vector2 = (_target.global_position - global_position).normalized()
	velocity = direction * move_speed
	move_and_slide()

# ─── API Pública ─────────────────────────────────────────────────────────────
# Chamado pela TestScene para injetar o alvo — sem dependência direta de grupo/get_node
func set_target(target: CharacterBody2D) -> void:
	_target = target

# ─── Colisão com Hurtbox do Herói ────────────────────────────────────────────
# Só detona se a área que entrou for o Hurtbox (group "hurtbox")
func _on_hitbox_area_entered(area: Area2D) -> void:
	if area.is_in_group("hurtbox"):
		var hero = area.get_parent()
		if hero.has_method("take_damage"):
			hero.take_damage(1, self )

# ─── Receber Dano (Combo do Herói) ───────────────────────────────────────────────
func _on_combo_hit(move: ComboMove, _index: int) -> void:
	# Verifica se o herói está próximo o suficiente para este ataque alcançar
	var hero = get_tree().get_first_node_in_group("hero")
	if hero == null:
		return
	var distance: float = global_position.distance_to(hero.global_position)
	if distance > 80.0:
		return

	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null:
		return

	# Cálculo de dano: base * multiplicador + escalonamento de atributos
	var base: float = weapon.base_damage * move.damage_multiplier
	var primary_bonus: float = RunData.get_attribute(weapon.primary_attr) * 1.5
	var secondary_bonus: float = RunData.get_attribute(weapon.secondary_attr) * 0.5
	var total: float = base + primary_bonus + secondary_bonus

	# Maestria de Troca: dobra o dano se a flag guaranteed_crit estiver ativa
	var is_crit: bool = RunData.consume_attack_flag("guaranteed_crit", false)
	if is_crit:
		total *= 2.0
		print("[EnemyZombie] CRIT! Maestria de Troca aplicada")

	take_damage(total)

func take_damage(amount: float) -> void:
	_hp -= amount
	print("[EnemyZombie] Recebeu %.1f de dano | HP restante: %.1f" % [amount, _hp])
	# Flash vermelho semi-transparente ao tomar dano
	_flash_damage()
	EventBus.emit_signal("enemy_damaged", self , amount)
	if _hp <= 0.0:
		print("[EnemyZombie] Morreu!")
		EventBus.emit_signal("enemy_killed", self )
		queue_free()

func _flash_damage() -> void:
	# Pico vermelho (0.05s) → volta suave ao normal (0.25s)
	var tween: Tween = create_tween()
	tween.tween_property(self , "modulate", Color(1.5, 0.1, 0.1, 0.72), 0.05)
	tween.tween_property(self , "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.25)

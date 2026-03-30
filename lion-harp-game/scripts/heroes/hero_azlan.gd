# scripts/heroes/hero_azlan.gd
# Herói Azlan — único herói jogável da demo.
# Movimentação top-down 8 direções + Dash com i-frames + Ultimate (toggle via Shift).
class_name HeroAzlan
extends CharacterBody2D

# ─── Configuração ────────────────────────────────────────────────────────────
@export var move_speed: float = 200.0
@export var dash_speed_multiplier: float = 6.0  # 200 * 6 * 0.25s = ~300px

const DASH_IFRAME_DURATION: float = 0.25
const DASH_COOLDOWN: float = 0.6

# Efeito visual de i-frames: branco brilhante + leve transparência = "fantasma"
const DASH_MODULATE: Color   = Color(1.6, 1.6, 1.6, 0.75)
const NORMAL_MODULATE: Color = Color(1.0, 1.0, 1.0, 1.0)

# ─── Estado ──────────────────────────────────────────────────────────────────
enum HeroState { IDLE, MOVING, DASHING, ATTACKING, DEAD }

var state: HeroState = HeroState.IDLE
var _is_invulnerable: bool = false
var _is_ultimate_active: bool = false
var _dash_on_cooldown: bool = false

# ─── Nós ─────────────────────────────────────────────────────────────────────
@onready var _sprite: Sprite2D = $Sprite2D
@onready var _hurtbox: Area2D  = $Hurtbox

# ─── Texturas ─────────────────────────────────────────────────────────────────
@export var sprite_default: Texture2D
@export var sprite_ultimate: Texture2D

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	EventBus.ultimate_activated.connect(_on_ultimate_activated)
	EventBus.ultimate_deactivated.connect(_on_ultimate_deactivated)
	EventBus.weapon_switched.connect(_on_weapon_switched)

	if sprite_default:
		_sprite.texture = sprite_default

	# Hurtbox registrada no grupo para ser identificada pela Hitbox dos inimigos
	_hurtbox.add_to_group("hurtbox")

func _unhandled_input(event: InputEvent) -> void:
	# Toggle da Ultimate via Left Shift — troca sprite imediatamente (para teste)
	# TODO: substituir por sistema de carga real (abates + trocas de arma)
	if event.is_action_pressed("ultimate"):
		if _is_ultimate_active:
			EventBus.emit_signal("ultimate_deactivated")
		else:
			EventBus.emit_signal("ultimate_activated")

func _physics_process(delta: float) -> void:
	match state:
		HeroState.IDLE, HeroState.MOVING:
			_handle_movement(delta)
			_handle_dash_input()
		HeroState.DASHING:
			move_and_slide()
		HeroState.DEAD:
			pass

# ─── Movimento ───────────────────────────────────────────────────────────────
func _handle_movement(_delta: float) -> void:
	var direction: Vector2 = _get_input_direction()
	velocity = direction * move_speed
	state = HeroState.MOVING if direction != Vector2.ZERO else HeroState.IDLE
	if direction == Vector2.ZERO:
		velocity = Vector2.ZERO
	move_and_slide()

# ─── Dash — Passo do Predador ─────────────────────────────────────────────────
# I-frames durante toda a duração (DASH_IFRAME_DURATION).
# Escala com DEX: +2% de velocidade por ponto.
func _handle_dash_input() -> void:
	if Input.is_action_just_pressed("dash") and not _dash_on_cooldown:
		_start_dash()

func _start_dash() -> void:
	if state == HeroState.DASHING:
		return
	state = HeroState.DASHING
	_dash_on_cooldown = true
	_set_invulnerable(true)
	modulate = DASH_MODULATE

	# Layer "fantasma": hero vai para layer 8 (fora do mask=3 dos inimigos)
	# Inimigos não detectam hero na layer 8 → não se movem nem bloqueiam o dash
	collision_layer = 8
	collision_mask  = 1  # hero só vê layer 1 (paredes futuras)

	var dex_bonus: float = RunData.get_attribute("DEX") * 0.02
	var dash_dir: Vector2 = _get_input_direction()
	if dash_dir == Vector2.ZERO:
		dash_dir = Vector2.RIGHT

	velocity = dash_dir * move_speed * dash_speed_multiplier * (1.0 + dex_bonus)

	await get_tree().create_timer(DASH_IFRAME_DURATION).timeout
	_set_invulnerable(false)
	modulate = NORMAL_MODULATE
	# Restaura layers de jogo normal
	collision_layer = 1
	collision_mask  = 3
	state = HeroState.IDLE

	await get_tree().create_timer(DASH_COOLDOWN - DASH_IFRAME_DURATION).timeout
	_dash_on_cooldown = false

# ─── Ultimate — Desafiando a Morte ───────────────────────────────────────────
# Ativado via EventBus para desacoplar do input e do sistema de carga.
func _on_ultimate_activated() -> void:
	_is_ultimate_active = true
	if sprite_ultimate:
		_sprite.texture = sprite_ultimate

func _on_ultimate_deactivated() -> void:
	_is_ultimate_active = false
	if sprite_default:
		_sprite.texture = sprite_default

# ─── Maestria de Troca (Passiva) ──────────────────────────────────────────────
func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	RunData.set_next_attack_flag("guaranteed_crit", true)
	var knockback_bonus: float = RunData.get_attribute("FOR") * 0.05
	RunData.set_next_attack_flag("knockback_multiplier", 1.0 + knockback_bonus)

# ─── Receber Dano ─────────────────────────────────────────────────────────────
func take_damage(amount: int, source: Node = null) -> void:
	if _is_invulnerable:
		return
	EventBus.emit_signal("hero_damaged", amount, source)

# ─── Utilitários ─────────────────────────────────────────────────────────────
func _set_invulnerable(value: bool) -> void:
	_is_invulnerable = value
	_hurtbox.set_deferred("monitorable", not value)

func _get_input_direction() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()

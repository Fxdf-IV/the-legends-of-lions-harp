# scripts/test_scene.gd
# Script da cena de teste — orquestra herói, inimigos e feedback visual.
extends Node2D

# ─── Nós ─────────────────────────────────────────────────────────────────────
@onready var _hero: CharacterBody2D = $hero_azlan
@onready var _damage_vignette: ColorRect = $UILayer/DamageVignette
@onready var _camera: Camera2D = $hero_azlan/Camera2D

# ─── Configuração ────────────────────────────────────────────────────────────
const DAMAGE_FLASH_DURATION: float = 0.5
const ZOOM_STEP: float = 0.1
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 3.0
const ZOOM_SMOOTH: float = 8.0  # velocidade de suavização do zoom

# Respawn: distância mínima e máxima do herói para nascerem os novos inimigos
const SPAWN_MIN_DIST: float = 250.0
const SPAWN_MAX_DIST: float = 480.0
const SPAWN_PER_KILL: int   = 2      # Quantos inimigos nascem a cada morte

var _target_zoom: float = 1.0
var _enemy_scene: PackedScene   = null  # Cache da cena carregada uma só vez

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	EventBus.hero_damaged.connect(_on_hero_damaged)
	EventBus.weapon_switched.connect(_on_weapon_switched_debug)
	EventBus.enemy_killed.connect(_on_enemy_killed)  # Sistema de respawn
	_enemy_scene = load("res://scenes/enemies/enemy_zombie.tscn")
	call_deferred("_inject_targets")
	call_deferred("_equip_test_weapons")
	_target_zoom = _camera.zoom.x

func _equip_test_weapons() -> void:
	# Carrega os 3 recursos de arma de teste e equipa nos slots 0/1/2
	var sword = load("res://resources/weapons/weapon_long_sword_data.tres")
	var axe   = load("res://resources/weapons/weapon_heavy_axe_data.tres")
	var spear = load("res://resources/weapons/weapon_spear_data.tres")
	RunData.equip_weapon(sword, 0)
	RunData.equip_weapon(axe,   1)
	RunData.equip_weapon(spear, 2)
	RunData.switch_weapon(0)  # Começa com a espada equipada
	print("[TestScene] Arsenal de teste carregado: Espada(0) | Machado(1) | Lança(2)")

func _on_weapon_switched_debug(from: int, to: int) -> void:
	var weapon = RunData.get_active_weapon()
	var name = weapon.weapon_name if weapon else "vazio"
	print("[TestScene] Arma trocada: slot %d → slot %d | Arma ativa: %s" % [from, to, name])

func _process(delta: float) -> void:
	# Suaviza o zoom em direção ao alvo — evita corte brusco
	if not is_equal_approx(_camera.zoom.x, _target_zoom):
		var new_zoom = lerp(_camera.zoom.x, _target_zoom, ZOOM_SMOOTH * delta)
		_camera.zoom = Vector2(new_zoom, new_zoom)

func _unhandled_input(event: InputEvent) -> void:
	# Zoom com Ctrl + Scroll do mouse
	if event is InputEventMouseButton and Input.is_key_pressed(KEY_CTRL):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_target_zoom = clampf(_target_zoom + ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_target_zoom = clampf(_target_zoom - ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
			get_viewport().set_input_as_handled()

# ─── Injeção de alvos ───────────────────────────────────────────────────────────────────
func _inject_targets() -> void:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		enemy.set_target(_hero)

# ─── Respawn de inimigos ───────────────────────────────────────────────────────────────────
func _on_enemy_killed(_dead_enemy: Node) -> void:
	# Sempre que um inimigo morre, nascem SPAWN_PER_KILL novos
	for i in range(SPAWN_PER_KILL):
		_spawn_enemy()
	print("[TestScene] Inimigo eliminado — %d novos nasceram (total: %d)" % [
		SPAWN_PER_KILL, get_tree().get_nodes_in_group("enemy").size()
	])

func _spawn_enemy() -> void:
	if _enemy_scene == null:
		return

	# Posição aleatória ao redor do herói, dentro de um anel de distância mín/máx
	# Isso garante que não nascem em cima do jogador
	var angle: float = randf() * TAU
	var dist:  float = randf_range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
	var offset: Vector2 = Vector2(cos(angle), sin(angle)) * dist
	var spawn_pos: Vector2 = _hero.global_position + offset

	var enemy = _enemy_scene.instantiate()
	add_child(enemy)
	enemy.global_position = spawn_pos
	enemy.set_target(_hero)

# ─── Flash de dano por borda (vignette) ────────────────────────────────────────
# Shader controla o gradiente — apenas animamos o parâmetro "intensity".
func _on_hero_damaged(_amount: int, _source: Node) -> void:
	_damage_vignette.material.set_shader_parameter("intensity", 1.0)
	var tween = create_tween()
	tween.tween_method(
		func(v: float): _damage_vignette.material.set_shader_parameter("intensity", v),
		1.0, 0.0, DAMAGE_FLASH_DURATION
	)

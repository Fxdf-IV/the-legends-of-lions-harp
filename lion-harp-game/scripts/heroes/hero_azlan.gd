# scripts/heroes/hero_azlan.gd
# Azlan — Leonino Fighter, único herói jogável do protótipo 2D.
# Kit (GDD v3.0, seção 5):
#   Dash     Passo do Predador   — Espaço; i-frames; escala com DEX
#   Passiva  Maestria de Troca   — trocar de arma: próximo ataque crítico + empurrão (FOR)
#   Ativa    Ponteiro de Ferro   — Q / botão direito; estocada perfurante que aplica Vulnerabilidade
#   Ultimate Desafiando a Morte  — R / Shift; imortal por 6 s e golpes curam; carga por abates e trocas
# A cena é montada em código (_build_nodes) usando CharacterRig2D como base oficial de animação.
class_name HeroAzlan
extends CharacterBody2D

@export var move_speed: float = 235.0
@export var combat_enabled: bool = true
@export var sprite_default: Texture2D
@export var sprite_ultimate: Texture2D

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const AZLAN_SHEET_DIR: String = "res://assets/sprites/game2d/azlan/"
const WEAPON_TEX: Dictionary = {0: "weapon_sword", 1: "weapon_axe", 2: "weapon_spear"}
const SPRITE_SCALE: float = 0.5
const HAND_HEIGHT: float = 44.0
const ATTACK_ORIGIN: Vector2 = Vector2(0, -34)

const DASH_SPEED: float = 820.0
const DASH_TIME: float = 0.18
const DASH_COOLDOWN_BASE: float = 0.9
const HIT_IFRAMES: float = 0.5
const SWITCH_COOLDOWN: float = 0.2
const ACTIVE_COOLDOWNS: Array = [6.0, 4.5, 3.5]
const ACTIVE_LENGTH: float = 235.0
const ULT_DURATION: float = 6.0
const ULT_CHARGE_PER_KILL: float = 2.5
const ULT_CHARGE_PER_SWITCH: float = 8.0
const ULT_HEAL_PER_HIT: float = 3.0
const ULT_HEAL_CAP_PER_SWING: float = 12.0
const BACKPEDAL_SPEED_MULT: float = 0.65
const ACTIVE_TIME: float = 0.24
const GHOST_INTERVAL: float = 0.024

# Quadro de contato calibrado em cada folha 2.5D (referência usada em CharacterAnimProfile)
const IMPACT_FRAME: Dictionary = {
	"sword_atk_h": 1, "sword_atk_v": 2, "sword_atk_thrust": 2,
	"axe_atk_h": 2, "axe_atk_v": 2,
	"spear_atk_thrust": 2, "spear_atk_rapid": 2, "spear_atk_lunge": 2,
	"raged_atk_claw": 2, "raged_atk_cross": 2, "raged_atk_pounce": 2,
}

enum HeroState {IDLE, MOVING, DASHING, ATTACKING, SKILL, DEAD}

var state: HeroState = HeroState.IDLE
var facing_angle: float = 0.0
var dash_cd: float = 0.0
var active_cd: float = 0.0
var current_interactable: Node = null
var input_locked: bool = false
var aim_locked: bool = false
var is_backpedaling: bool = false

var _switch_cd: float = 0.0
var _iframes: float = 0.0
var _dash_time: float = 0.0
var _dash_total_time: float = DASH_TIME
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _dealt_since_switch: bool = false
var _move_vel: Vector2 = Vector2.ZERO
var _impulse: Vector2 = Vector2.ZERO
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _shake: float = 0.0
var _switch_flash: float = 0.0
var _ghost_t: float = 0.0
var _facing_dir: String = "down"
var _facing_left: bool = false

# Câmera: tremor suave (ruído senoidal), empurrão direcional e "punch" de zoom
var _shake_t: float = 0.0
var _cam_kick: Vector2 = Vector2.ZERO
var _zoom_punch: float = 0.0
var _base_zoom: Vector2 = Vector2.ONE

# Golpe em andamento (capturado no início do golpe)
var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0
var _atk_crit_flag: bool = false
var _atk_kb_mult: float = 1.0
var _atk_anim_key: String = ""

# Rig de animação + aliases de compatibilidade (smoke_2d / legado)
var _rig: CharacterRig2D
var _anim_profile: CharacterAnimProfile
var _body_pivot: Node2D
var _sprite: AnimatedSprite2D
var _mat: ShaderMaterial = null
var _shadow: Sprite2D

# Pivô de arma legado (oculto quando há spritesheet integrado)
var _weapon_pivot: Node2D
var _weapon_sprite: Sprite2D
var _weapon_mat: ShaderMaterial = null
var _hand_grip: Sprite2D
var _offhand_grip: Sprite2D
var _beast_claws: WeaponData
var _weapon_base_offset: Vector2 = Vector2.ZERO
var _weapon_two_handed: bool = false
var _camera: Camera2D
var _light: PointLight2D
var _combo: ComboSystem
var _tex_default: Texture2D
var _tex_ult: Texture2D


func _ready() -> void:
	add_to_group("hero")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.screen_shake_requested.connect(add_shake)
	_update_weapon_visual()


func _build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 24.0
	p.shadow_alpha = 0.52
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.anchors_path = AZLAN_SHEET_DIR + "anim_anchors.json"
	p.walk_bob_amp = 3.0
	p.walk_lean_amp = 0.09
	p.backpedal_bob_amp = 2.5
	p.backpedal_lean_amp = -0.045
	p.idle_breath_amp = 0.016
	p.idle_breath_speed = 2.6
	p.idle_sway_px = 0.9
	p.walk_sway_px = 1.25
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 260.0
	p.spring_damping = 21.0
	p.step_dust_color = Color(0.75, 0.72, 0.68, 0.42)
	p.ghost_color = Color(1.0, 0.7, 0.38, 0.42)
	p.impact_frames = IMPACT_FRAME.duplicate()
	p.move_profiles = {
		"sword_atk_h": {
			"windup_pow": 1.55, "hold_ratio": 0.34,
			"squash_windup": Vector2(1.06, 0.94), "squash_impact": Vector2(1.17, 0.85),
			"recoil_windup": -3.0, "recoil_impact": 6.5, "lean_impact": 0.09,
			"smear_px": 15.0, "smear_dur": 0.085, "shudder": 0.0, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 2.4, "zoom_punch": 0.0, "impact_dust": 0,
		},
		"sword_atk_v": {
			"windup_pow": 1.65, "hold_ratio": 0.36,
			"squash_windup": Vector2(0.93, 1.09), "squash_impact": Vector2(1.19, 0.83),
			"recoil_windup": -3.5, "recoil_impact": 7.5, "lean_impact": 0.11,
			"smear_px": 18.0, "smear_dur": 0.09, "shudder": 1.5, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 2.8, "zoom_punch": 0.0, "impact_dust": 4,
		},
		"sword_atk_thrust": {
			"windup_pow": 1.70, "hold_ratio": 0.40,
			"squash_windup": Vector2(1.10, 0.91), "squash_impact": Vector2(1.23, 0.81),
			"recoil_windup": -5.0, "recoil_impact": 10.5, "lean_impact": 0.14,
			"smear_px": 22.0, "smear_dur": 0.095, "shudder": 2.1, "ghosts": 1,
			"hitstop": 0.028, "cam_kick": 3.4, "zoom_punch": 0.015, "impact_dust": 6,
		},
		"spear_atk_thrust": {
			"windup_pow": 1.60, "hold_ratio": 0.36,
			"squash_windup": Vector2(1.08, 0.93), "squash_impact": Vector2(1.18, 0.85),
			"recoil_windup": -4.0, "recoil_impact": 8.0, "lean_impact": 0.10,
			"smear_px": 18.0, "smear_dur": 0.085, "shudder": 1.2, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 2.6, "zoom_punch": 0.0, "impact_dust": 0,
		},
		"spear_atk_rapid": {
			"windup_pow": 1.35, "hold_ratio": 0.28,
			"squash_windup": Vector2(1.05, 0.95), "squash_impact": Vector2(1.14, 0.88),
			"recoil_windup": -2.5, "recoil_impact": 6.5, "lean_impact": 0.08,
			"smear_px": 18.0, "smear_dur": 0.065, "shudder": 1.0, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 2.0, "zoom_punch": 0.0, "impact_dust": 0,
		},
		"spear_atk_lunge": {
			"windup_pow": 1.85, "hold_ratio": 0.44,
			"squash_windup": Vector2(1.14, 0.87), "squash_impact": Vector2(1.26, 0.78),
			"recoil_windup": -6.5, "recoil_impact": 12.5, "lean_impact": 0.16,
			"smear_px": 28.0, "smear_dur": 0.11, "shudder": 2.6, "ghosts": 2,
			"hitstop": 0.036, "cam_kick": 4.2, "zoom_punch": 0.022, "impact_dust": 8,
		},
		"axe_atk_h": {
			"windup_pow": 2.35, "hold_ratio": 0.48,
			"squash_windup": Vector2(1.12, 0.89), "squash_impact": Vector2(1.24, 0.80),
			"recoil_windup": -5.5, "recoil_impact": 9.5, "lean_impact": 0.14,
			"smear_px": 24.0, "smear_dur": 0.11, "shudder": 2.8, "ghosts": 0,
			"hitstop": 0.032, "cam_kick": 3.8, "zoom_punch": 0.015, "impact_dust": 4,
		},
		"axe_atk_v": {
			"windup_pow": 2.45, "hold_ratio": 0.52,
			"squash_windup": Vector2(0.90, 1.12), "squash_impact": Vector2(1.28, 0.76),
			"recoil_windup": -4.5, "recoil_impact": 10.5, "lean_impact": 0.15,
			"smear_px": 26.0, "smear_dur": 0.115, "shudder": 3.6, "ghosts": 0,
			"hitstop": 0.038, "cam_kick": 4.5, "zoom_punch": 0.022, "impact_dust": 10,
		},
		"axe_atk_spin": {
			"windup_pow": 2.10, "hold_ratio": 0.42,
			"squash_windup": Vector2(1.14, 0.88), "squash_impact": Vector2(1.26, 0.78),
			"recoil_windup": -4.0, "recoil_impact": 11.0, "lean_impact": 0.16,
			"smear_px": 30.0, "smear_dur": 0.125, "shudder": 3.4, "ghosts": 2,
			"hitstop": 0.045, "cam_kick": 4.8, "zoom_punch": 0.025, "impact_dust": 10,
		},
		"raged_atk_claw": {
			"windup_pow": 1.50, "hold_ratio": 0.34,
			"squash_windup": Vector2(1.08, 0.92), "squash_impact": Vector2(1.22, 0.82),
			"recoil_windup": -3.5, "recoil_impact": 7.5, "lean_impact": 0.12,
			"smear_px": 20.0, "smear_dur": 0.085, "shudder": 1.8, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 3.2, "zoom_punch": 0.012, "impact_dust": 0,
		},
		"raged_atk_cross": {
			"windup_pow": 1.65, "hold_ratio": 0.38,
			"squash_windup": Vector2(1.12, 0.90), "squash_impact": Vector2(1.25, 0.79),
			"recoil_windup": -4.5, "recoil_impact": 9.5, "lean_impact": 0.14,
			"smear_px": 24.0, "smear_dur": 0.095, "shudder": 2.6, "ghosts": 1,
			"hitstop": 0.030, "cam_kick": 3.8, "zoom_punch": 0.018, "impact_dust": 6,
		},
		"raged_atk_pounce": {
			"windup_pow": 1.90, "hold_ratio": 0.46,
			"squash_windup": Vector2(1.18, 0.84), "squash_impact": Vector2(1.32, 0.74),
			"recoil_windup": -6.0, "recoil_impact": 12.0, "lean_impact": 0.16,
			"smear_px": 28.0, "smear_dur": 0.11, "shudder": 3.8, "ghosts": 2,
			"hitstop": 0.048, "cam_kick": 5.0, "zoom_punch": 0.030, "impact_dust": 12,
			"jump_arc": 16.0,
		},
	}
	return p


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	col.shape = circle
	add_child(col)

	_tex_default = sprite_default if sprite_default != null else load(SPRITE_DIR + "azlan.png")
	_tex_ult = sprite_ultimate if sprite_ultimate != null else load(SPRITE_DIR + "azlan_raged.png")
	_beast_claws = _build_beast_claws()

	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_populate_rig_animations()
	_rig.step_triggered.connect(_on_step_triggered)

	_shadow = _rig.shadow
	_body_pivot = _rig.body_pivot
	_sprite = _rig.sprite
	_mat = _rig.entity_material
	_sprite.play("idle_down")
	_rig.sync_frame_anchor()

	_weapon_pivot = Node2D.new()
	_weapon_pivot.position = Vector2(0, -HAND_HEIGHT)
	_body_pivot.add_child(_weapon_pivot)
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.scale = Vector2(0.76, 0.76)
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_weapon_sprite.z_index = 0
	_weapon_mat = EnvUtil.make_weapon_material()
	_weapon_sprite.material = _weapon_mat
	_weapon_pivot.add_child(_weapon_sprite)

	var grip_tex: Texture2D = load(SPRITE_DIR + "weapon_hand_grip.png")
	_hand_grip = Sprite2D.new()
	_hand_grip.texture = grip_tex
	_hand_grip.scale = Vector2(0.82, 0.82)
	_hand_grip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hand_grip.position = Vector2.ZERO
	_hand_grip.z_index = 1
	_weapon_pivot.add_child(_hand_grip)

	_offhand_grip = Sprite2D.new()
	_offhand_grip.texture = grip_tex
	_offhand_grip.scale = Vector2(0.76, 0.76)
	_offhand_grip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_offhand_grip.z_index = 1
	_offhand_grip.visible = false
	_weapon_pivot.add_child(_offhand_grip)

	_camera = Camera2D.new()
	_camera.position = Vector2(0, -40)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.5
	add_child(_camera)
	_camera.make_current()
	_base_zoom = _camera.zoom

	_light = LightUtil.make_light(Color(1.0, 0.85, 0.65), 1.0, 2.9, true)
	_light.position = Vector2(0, -40)
	_light.visible = false
	add_child(_light)

	_combo = ComboSystem.new()
	add_child(_combo)
	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _populate_rig_animations() -> void:
	var raged_idle_down: Texture2D = load(AZLAN_SHEET_DIR + "raged/raged_idle_down.png")
	if raged_idle_down == null:
		raged_idle_down = load(AZLAN_SHEET_DIR + "raged_idle_down.png")
	_rig.add_sheet_set("", AZLAN_SHEET_DIR, 9.5, 10.0, _tex_default)
	_rig.add_sheet_set("sword_", AZLAN_SHEET_DIR + "sword/", 11.2, 10.0, _tex_default)
	_rig.add_sheet_set("axe_", AZLAN_SHEET_DIR + "axe/", 10.2, 10.0, _tex_default)
	_rig.add_sheet_set("spear_", AZLAN_SHEET_DIR + "spear/", 11.0, 10.0, _tex_default)
	_rig.add_sheet_set("raged_", AZLAN_SHEET_DIR + "raged/", 12.8, 10.0, _tex_ult, raged_idle_down)

	for dir in ["down", "up", "side"]:
		_rig.add_single_anim("sword_atk_h_" + dir, AZLAN_SHEET_DIR + "sword/atk_h_%s.png" % dir, 10.0, false, "sword_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("sword_atk_v_" + dir, AZLAN_SHEET_DIR + "sword/atk_v_%s.png" % dir, 10.0, false, "sword_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("sword_atk_thrust_" + dir, AZLAN_SHEET_DIR + "sword/atk_thrust_%s.png" % dir, 10.0, false, "sword_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("axe_atk_h_" + dir, AZLAN_SHEET_DIR + "axe/atk_h_%s.png" % dir, 10.0, false, "axe_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("axe_atk_v_" + dir, AZLAN_SHEET_DIR + "axe/atk_v_%s.png" % dir, 10.0, false, "axe_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("spear_atk_thrust_" + dir, AZLAN_SHEET_DIR + "spear/attack_%s.png" % dir, 10.0, false, "spear_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("spear_atk_rapid_" + dir, AZLAN_SHEET_DIR + "spear/atk_rapid_%s.png" % dir, 12.0, false, "spear_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("spear_atk_lunge_" + dir, AZLAN_SHEET_DIR + "spear/atk_lunge_%s.png" % dir, 10.0, false, "spear_attack_" + dir, -1, _tex_default)
		_rig.add_single_anim("raged_atk_claw_" + dir, AZLAN_SHEET_DIR + "raged/atk_claw_%s.png" % dir, 12.0, false, "raged_attack_" + dir, -1, _tex_ult)
		_rig.add_single_anim("raged_atk_cross_" + dir, AZLAN_SHEET_DIR + "raged/atk_cross_%s.png" % dir, 12.0, false, "raged_attack_" + dir, -1, _tex_ult)
		_rig.add_single_anim("raged_atk_pounce_" + dir, AZLAN_SHEET_DIR + "raged/atk_pounce_%s.png" % dir, 10.0, false, "raged_attack_" + dir, -1, _tex_ult)
	_rig.add_single_anim("axe_atk_spin", AZLAN_SHEET_DIR + "axe/atk_spin.png", 10.0, false, "axe_attack_side", -1, _tex_default)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING:
		return
	var step_col := Color(1.0, 0.35, 0.14, 0.68) if _ult_active else _anim_profile.step_dust_color
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, step_col, 5 if _ult_active else 3)


func _anim_prefix() -> String:
	if _ult_active:
		return "raged_"
	if not combat_enabled:
		return ""
	var w: WeaponData = RunData.get_active_weapon()
	if w == null:
		return ""
	match w.weapon_type:
		WeaponData.WeaponType.SWORD:
			return "sword_"
		WeaponData.WeaponType.AXE:
			return "axe_"
		WeaponData.WeaponType.SPEAR:
			return "spear_"
	return ""


func _uses_integrated_weapon() -> bool:
	return _anim_prefix() != ""


func _make_claw_move(body_anim: String, dur: float, dmg_frame: int, impulse_x: float, cancel_f: int, mult: float) -> ComboMove:
	var m := ComboMove.new()
	m.body_animation = body_anim
	m.weapon_animation = "claws/" + body_anim
	m.duration = dur
	m.damage_frame = dmg_frame
	m.movement_impulse = Vector2(impulse_x, 0.0)
	m.can_cancel_after_frame = cancel_f
	m.damage_multiplier = mult
	return m


func _build_beast_claws() -> WeaponData:
	var w := WeaponData.new()
	w.weapon_name = "Garras Bestiais"
	w.base_damage = 16.0
	w.primary_attr = "FOR"
	w.secondary_attr = "DEX"
	w.reach = 116.0
	w.knockback = 185.0
	w.accent_color = Color(1.0, 0.32, 0.18)
	w.proficiency_id = "claws"
	w.combo_moves = [
		_make_claw_move("claw_left", 0.24, 5, 28.0, 9, 1.0),
		_make_claw_move("claw_right", 0.24, 5, 32.0, 9, 1.08),
		_make_claw_move("claw_cross", 0.32, 7, 58.0, 13, 1.45),
		_make_claw_move("claw_pounce", 0.44, 10, 115.0, 19, 2.0),
	]
	return w


func _update_direction_25d(vec: Vector2, allow_mirror_vertical: bool = false, force_instant: bool = false) -> void:
	if _rig != null:
		_rig.update_direction(vec, allow_mirror_vertical, force_instant)
		_facing_dir = _rig.facing_dir
		_facing_left = _rig.facing_left


# ─── Configuração externa ────────────────────────────────────────────────────
func set_camera_limits(rect: Rect2) -> void:
	_camera.limit_left = int(rect.position.x)
	_camera.limit_top = int(rect.position.y)
	_camera.limit_right = int(rect.end.x)
	_camera.limit_bottom = int(rect.end.y)


func set_light_enabled(enabled: bool) -> void:
	_light.visible = enabled


func snap_camera() -> void:
	_camera.reset_smoothing()


func is_dead() -> bool:
	return state == HeroState.DEAD


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_dash_cooldown_max() -> float:
	var lvl: int = int(RunData.kit_levels["dash"])
	var kit_mult: float = [1.0, 0.7, 0.55][clampi(lvl - 1, 0, 2)]
	return DASH_COOLDOWN_BASE * kit_mult * maxf(0.5, 1.0 - RunData.get_attribute("DEX") * 0.015)


func get_active_cooldown_max() -> float:
	return ACTIVE_COOLDOWNS[clampi(int(RunData.kit_levels["active"]) - 1, 0, 2)]


# ─── Input ───────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if state == HeroState.DEAD or input_locked:
		return
	if event.is_action_pressed("interact") and current_interactable != null and is_instance_valid(current_interactable):
		current_interactable.interact(self)
		get_viewport().set_input_as_handled()
		return
	if not combat_enabled:
		return
	if event.is_action_pressed("attack"):
		_try_attack()
	elif event.is_action_pressed("dash"):
		_try_dash()
	elif event.is_action_pressed("active_skill"):
		_try_active()
	elif event.is_action_pressed("ultimate"):
		_try_ultimate()
	elif event.is_action_pressed("weapon_next"):
		_try_switch_cycle(1)
	elif event.is_action_pressed("weapon_prev"):
		_try_switch_cycle(-1)
	else:
		for i in range(RunData.MAX_WEAPON_SLOTS):
			if event.is_action_pressed("weapon_slot_%d" % (i + 1)):
				_try_switch(i)
				break


# ─── Loop ────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	if state == HeroState.DEAD:
		velocity = Vector2.ZERO
		return
	_update_aim()
	var input_dir: Vector2 = Vector2.ZERO
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	match state:
		HeroState.DASHING:
			is_backpedaling = false
			var dash_p: float = 1.0 - (_dash_time / maxf(_dash_total_time, 0.01))
			var ease_mult: float = lerpf(1.28, 0.72, dash_p * dash_p)
			var dash_vel: Vector2 = _dash_dir * DASH_SPEED * (1.0 + RunData.get_attribute("DEX") * 0.01) * ease_mult
			velocity = dash_vel
			_move_vel = dash_vel * 0.45
			_dash_time -= delta
			if _dash_time <= 0.0:
				state = HeroState.IDLE
				if _rig != null:
					_rig.impulse_squash(Vector2(1.15, 0.87))
					_rig.impulse_lean(-_dash_dir.x * 0.09)
				EnvUtil.make_dust_burst(get_parent(), global_position, _dash_dir, Color(0.85, 0.78, 0.66, 0.6), 6)
				PixelFX.spawn(get_parent(), "dash-dust", global_position, {
					"scale": Vector2(0.55, 0.55),
					"modulate": Color(0.92, 0.86, 0.76, 0.65),
					"speed_scale": 2.0,
					"additive": false,
					"z_index": 3,
				})
		HeroState.SKILL:
			is_backpedaling = false
			velocity = _skill_dir * 620.0
			_move_vel = Vector2.ZERO
			_skill_time -= delta
			if _skill_time <= 0.0:
				state = HeroState.IDLE
				if _rig != null:
					_rig.impulse_squash(Vector2(1.1, 0.92))
		_:
			is_backpedaling = false
			var speed: float = move_speed * RunData.get_move_speed_mult()
			if _ult_active:
				speed *= 1.22
			if combat_enabled and input_dir.length_squared() > 0.01:
				var aim_dir: Vector2 = Vector2.from_angle(facing_angle)
				if input_dir.normalized().dot(aim_dir) < -0.25:
					is_backpedaling = true
			if _combo.is_attacking():
				speed *= 0.38 if is_backpedaling else 0.45
			elif is_backpedaling:
				speed *= BACKPEDAL_SPEED_MULT
			var target_vel: Vector2 = input_dir * speed
			var rate: float = 28.0 if input_dir != Vector2.ZERO else 22.0
			_move_vel = _move_vel.lerp(target_vel, 1.0 - exp(-rate * delta))
			velocity = _move_vel + _impulse
			if not _combo.is_attacking():
				state = HeroState.MOVING if input_dir.length_squared() > 0.01 else HeroState.IDLE
			# Segurar ataque encadeia fluidamente assim que a janela de cancelamento abre
			if combat_enabled and not input_locked and Input.is_action_pressed("attack"):
				if not _combo.is_attacking() or _combo.can_cancel():
					_try_attack()
	_impulse = _impulse.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
	move_and_slide()
	if combat_enabled:
		var regen: float = RunData.get_regen_per_second()
		if regen > 0.0 and RunData.hp < RunData.max_hp:
			RunData.hp = minf(RunData.hp + regen * delta, RunData.max_hp)
	_update_interactable()


func _process(delta: float) -> void:
	_animate(delta)
	_update_camera(delta)


func _update_camera(delta: float) -> void:
	var shake_on: bool = bool(SaveManager.get_setting("screen_shake"))
	_shake_t += delta
	var off: Vector2 = Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		if shake_on:
			var n := Vector2(sin(_shake_t * 61.0) + 0.5 * sin(_shake_t * 23.0 + 1.3), cos(_shake_t * 57.0) + 0.5 * cos(_shake_t * 17.0 + 0.7)) / 1.5
			off += n * _shake
	_cam_kick = _cam_kick.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
	_zoom_punch = lerpf(_zoom_punch, 0.0, 1.0 - exp(-9.0 * delta))
	if shake_on:
		off += _cam_kick
	_camera.offset = off
	_camera.zoom = _base_zoom * (1.0 + (_zoom_punch if shake_on else 0.0))


func kick_camera(v: Vector2) -> void:
	_cam_kick += v


func punch_zoom(amount: float) -> void:
	_zoom_punch = maxf(_zoom_punch, amount)


func _tick_timers(delta: float) -> void:
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	if _ult_active:
		_ult_time -= delta
		if _ult_time <= 0.0:
			_end_ultimate()


func _update_aim() -> void:
	if input_locked or aim_locked:
		return
	var to_mouse: Vector2 = get_global_mouse_position() - (global_position + ATTACK_ORIGIN)
	if to_mouse.length() > 4.0:
		facing_angle = to_mouse.angle()


func _update_interactable() -> void:
	var best: Node = null
	var best_d: float = INF
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.has_method("can_interact") or not n.can_interact():
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < float(n.interact_radius) and d < best_d:
			best_d = d
			best = n
	current_interactable = best


# ─── Animação 2.5D + Rig Unificado ────────────────────────────────────────────
func _hand_socket() -> Vector2:
	var f: int = clampi(_sprite.frame if _sprite != null else 0, 0, 3)
	var s: Vector2
	if _atk_move != null:
		match _facing_dir:
			"up":
				const UP_ATK: Array[Vector2] = [Vector2(20, -76), Vector2(16, -86), Vector2(22, -70), Vector2(17, -47)]
				s = UP_ATK[f]
			_:
				const FRONT_ATK: Array[Vector2] = [Vector2(-15, -76), Vector2(12, -62), Vector2(18, -55), Vector2(-13, -46)]
				s = FRONT_ATK[f]
	else:
		match _facing_dir:
			"up":
				const UP_WALK: Array[Vector2] = [Vector2(17, -47), Vector2(17, -46), Vector2(17, -47), Vector2(17, -46)]
				s = UP_WALK[f]
			"side":
				const SIDE_WALK: Array[Vector2] = [Vector2(-11, -47), Vector2(-8, -47), Vector2(-10, -47), Vector2(-9, -47)]
				s = SIDE_WALK[f]
				if combat_enabled:
					s.x += 12.0 if _weapon_two_handed else 14.0
			_:
				const DOWN_WALK: Array[Vector2] = [Vector2(-16, -46), Vector2(-16, -44), Vector2(-15, -46), Vector2(-16, -46)]
				s = DOWN_WALK[f]
	if _facing_left:
		s.x = -s.x
	return s


func _attack_anim_for_move(prefix: String, move: ComboMove, dir: String) -> String:
	var body: String = move.body_animation if move != null else ""
	match prefix:
		"sword_":
			match body:
				"swing_vertical":
					return "sword_atk_v_" + dir
				"thrust", "thrust_long":
					return "sword_atk_thrust_" + dir
				_:
					return "sword_atk_h_" + dir
		"axe_":
			match body:
				"spin_360":
					return "axe_atk_spin"
				"swing_vertical":
					return "axe_atk_v_" + dir
				_:
					return "axe_atk_h_" + dir
		"spear_":
			match body:
				"rapid_thrust":
					return "spear_atk_rapid_" + dir
				"thrust_long":
					return "spear_atk_lunge_" + dir
				_:
					return "spear_atk_thrust_" + dir
		"raged_":
			match body:
				"claw_cross":
					return "raged_atk_cross_" + dir
				"claw_pounce":
					return "raged_atk_pounce_" + dir
				_:
					return "raged_atk_claw_" + dir
	return prefix + "attack_" + dir


func _skill_anim_for_active(prefix: String, dir: String) -> String:
	match prefix:
		"raged_":
			return "raged_atk_cross_" + dir
		"spear_":
			return "spear_atk_lunge_" + dir
		"sword_":
			return "sword_atk_thrust_" + dir
		"axe_":
			return "axe_atk_h_" + dir
	return prefix + "attack_" + dir


func _move_profile_for_anim(anim_name: String) -> Dictionary:
	if _anim_profile == null:
		return {}
	for key in _anim_profile.move_profiles:
		if anim_name.begins_with(String(key)):
			return _anim_profile.move_profiles[key]
	return {}


func _animate(delta: float) -> void:
	if state == HeroState.DEAD or _rig == null:
		return
	var is_atk: bool = _atk_move != null
	var is_skill: bool = state == HeroState.SKILL
	var dashing: bool = state == HeroState.DASHING
	var moving: bool = state == HeroState.MOVING

	if is_atk:
		_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	elif is_skill:
		_update_direction_25d(_skill_dir, true, true)
	elif combat_enabled:
		if dashing:
			_update_direction_25d(_dash_dir, true, true)
		else:
			_update_direction_25d(Vector2.from_angle(facing_angle), true, false)
	elif moving or dashing:
		_update_direction_25d(velocity, false, false)

	var anim_prefix: String = _anim_prefix()
	var action_active: bool = is_atk or is_skill or dashing
	_rig.check_locomotion_transition(moving, action_active)
	_rig.check_turn_pop(action_active)

	var flip_override: int = -1
	if is_atk:
		if anim_prefix == "axe_" and _atk_move.body_animation == "spin_360":
			flip_override = 0
		elif anim_prefix == "raged_" and _atk_move.body_animation == "claw_right" and _facing_dir in ["down", "up"]:
			flip_override = 0 if _facing_left else 1

	var boost_mult: float = 1.25 if _ult_active else 1.0
	if is_atk:
		var atk_anim: String = _attack_anim_for_move(anim_prefix, _atk_move, _facing_dir)
		var m_cfg: Dictionary = _move_profile_for_anim(atk_anim)
		var p: float = _combo.get_move_progress()
		var hit_f: float = _combo.get_hit_frac()
		var arc_lift: float = 0.0
		var jump_h: float = float(m_cfg.get("jump_arc", 0.0))
		if jump_h > 0.0 and p < hit_f:
			arc_lift = sin((p / maxf(hit_f, 0.01)) * PI) * jump_h
		_rig.set_action_pose(atk_anim, p, hit_f, m_cfg, cos(_atk_facing) * 0.055, arc_lift, flip_override)
	elif is_skill:
		var sk_anim: String = _skill_anim_for_active(anim_prefix, _facing_dir)
		var sk_cfg: Dictionary = _move_profile_for_anim(sk_anim)
		_rig.set_action_pose(sk_anim, 1.0 - _skill_time / ACTIVE_TIME, 0.3, sk_cfg, cos(_skill_dir.angle()) * 0.08, 2.0, -1)
	elif dashing:
		_rig.set_manual_frame(anim_prefix + "walk_" + _facing_dir, 1, 3.0, _dash_dir.x * 0.2, -1)
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = GHOST_INTERVAL
			var g_col := Color(1.0, 0.36, 0.2, 0.52) if _ult_active else Color(1.0, 0.7, 0.38, 0.44)
			_rig.spawn_ghost(get_parent(), global_position, g_col, 0.2, -1.0)
	else:
		var loco_anim: String = anim_prefix + (("walkback_" if is_backpedaling else "walk_") if moving else "idle_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.45)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, boost_mult, -1)

	# Escala extra (dash stretch + postura bestial)
	var extra_scale := Vector2.ONE * (1.06 if _ult_active else 1.0)
	if dashing:
		var ax: float = absf(_dash_dir.x)
		extra_scale *= Vector2(lerpf(0.9, 1.16, ax), lerpf(1.14, 0.9, ax))

	# Tint e contorno/rim no shader
	var tint := Color(1, 1, 1, 1)
	if dashing:
		tint = Color(1.45, 1.45, 1.6, 0.85)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)

	var outline_w: float = 0.0
	var outline_col := Color(1.0, 0.85, 0.35, 1.0)
	var rim_col := Color(1.0, 0.85, 0.65, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.5
		outline_col = Color(1.0, 0.32, 0.14, 0.92)
		rim_col = Color(1.0, 0.35, 0.12, 0.32 + 0.15 * sin(pulse_t * 10.0))
	elif combat_enabled:
		var crit_ready: bool = bool(RunData.peek_attack_flag("guaranteed_crit", false))
		var inf_now: Dictionary = RunData.get_infusion(RunData.active_slot)
		if RunData.plasma_active and not inf_now.is_empty():
			var pc2: Color = RunData.ELEMENT_COLORS["plasma"]
			outline_w = 1.2
			outline_col = Color(pc2.r, pc2.g, pc2.b, 0.85)
			rim_col = Color(pc2.r, pc2.g, pc2.b, 0.32 + 0.12 * sin(pulse_t * 8.0))
		elif _switch_flash > 0.0:
			var sk: float = _switch_flash / 0.24
			outline_w = 1.6
			outline_col = Color(1.0, 0.95, 0.75, 0.95)
			rim_col = Color(1.0, 0.92, 0.6, 0.35 + 0.55 * sk)
		elif crit_ready:
			outline_w = 1.25
			outline_col = Color(1.0, 0.85, 0.32, 0.9)
			rim_col = Color(1.0, 0.88, 0.38, 0.36 + 0.16 * sin(pulse_t * 11.0))
		elif not inf_now.is_empty():
			var ec2: Color = RunData.ELEMENT_COLORS.get(inf_now["element"], Color.WHITE)
			rim_col = Color(ec2.r, ec2.g, ec2.b, 0.25 + int(inf_now["level"]) * 0.08)

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, extra_scale, tint, outline_w, outline_col, rim_col, flashes_on, 1.5 if _ult_active else 1.0)

	# Pivô de arma legado (fallback quando não há spritesheet integrado)
	if _ult_active or not combat_enabled or RunData.get_active_weapon() == null or _uses_integrated_weapon():
		_weapon_pivot.visible = false
	else:
		_weapon_pivot.visible = true
		var aim_left: bool = cos(facing_angle) < 0.0
		var w_flip: bool = aim_left if not is_atk else (cos(_atk_facing) < 0.0)
		_weapon_sprite.flip_v = w_flip
		_hand_grip.flip_v = w_flip
		_offhand_grip.flip_v = w_flip
		_weapon_sprite.offset = Vector2(_weapon_base_offset.x, -_weapon_base_offset.y if w_flip else _weapon_base_offset.y)
		_weapon_pivot.z_index = -3 if _facing_dir == "up" or sin(facing_angle) < -0.35 else 1
		var glow: bool = bool(RunData.peek_attack_flag("guaranteed_crit", false))
		if _weapon_mat != null:
			var inf: Dictionary = RunData.get_infusion(RunData.active_slot)
			var gcol := Color(1, 1, 1, 0.0)
			if RunData.plasma_active and not inf.is_empty():
				var pc: Color = RunData.ELEMENT_COLORS["plasma"]
				gcol = Color(pc.r, pc.g, pc.b, 0.95)
			elif not inf.is_empty():
				var ec: Color = RunData.ELEMENT_COLORS.get(inf["element"], Color.WHITE)
				gcol = Color(ec.r, ec.g, ec.b, 0.45 + int(inf["level"]) * 0.15)
			_weapon_mat.set_shader_parameter("glow_color", gcol)
			_weapon_mat.set_shader_parameter("crit_pulse", 1.0 if glow else 0.0)
		var hand_pos: Vector2 = _hand_socket()
		if is_atk:
			_pose_attack(hand_pos)
		else:
			var cur_w: WeaponData = RunData.get_active_weapon()
			var side: float = -1.0 if aim_left else 1.0
			var stride_sway: float = sin(pulse_t * (10.0 if moving else 2.6)) * (0.09 if moving else 0.03)
			var ready_offset: float = -0.34
			if cur_w != null:
				match cur_w.weapon_type:
					WeaponData.WeaponType.AXE:
						ready_offset = 0.30
					WeaponData.WeaponType.SPEAR:
						ready_offset = 0.08
					_:
						ready_offset = -0.34
			var idle_ang: float = facing_angle + ready_offset * side + stride_sway
			_weapon_pivot.rotation = lerp_angle(_weapon_pivot.rotation, idle_ang, 0.38)
			_weapon_pivot.position = _weapon_pivot.position.lerp(hand_pos, 0.42)
	if _ult_active or combat_enabled:
		queue_redraw()


func _pose_attack(hand_pos: Vector2) -> void:
	var p: float = _combo.get_move_progress()
	var hit_f: float = _combo.get_hit_frac()
	var windup: float = clampf((0.18 - p) / 0.18, 0.0, 1.0)
	var swing_p: float = clampf((p - 0.14) / maxf(hit_f - 0.14, 0.08), 0.0, 1.0)
	var k: float = 1.0 - pow(1.0 - swing_p, 3.0)
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var shape: String = _move_shape(_atk_move)
	match shape:
		"thrust":
			_weapon_pivot.rotation = _atk_facing
			var pull_back: float = -10.0 * windup
			var push: float = pull_back + sin(k * PI * 0.5) * 32.0 * (1.0 - clampf((p - hit_f) * 1.9, 0.0, 1.0))
			_weapon_pivot.position = hand_pos + dir * push
		"spin":
			_weapon_pivot.rotation = _atk_facing + TAU * k
			_weapon_pivot.position = hand_pos + dir * 6.0
		_:
			var arc: float = _move_arc(_atk_move, _atk_weapon)
			var a0: float = _atk_facing - arc * 0.52
			var a1: float = _atk_facing + arc * 0.52
			if _atk_move.body_animation == "swing_vertical":
				var tmp: float = a0
				a0 = a1
				a1 = tmp
			_weapon_pivot.rotation = lerpf(a0, a1, clampf(k - windup * 0.12, -0.1, 1.05))
			_weapon_pivot.position = hand_pos + dir * (10.0 * k - 4.0 * windup)


func _draw() -> void:
	if _ult_active:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.85), 4.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if combat_enabled and state != HeroState.DEAD:
		var ang: float = _atk_facing if _atk_move != null else facing_angle
		var dir: Vector2 = Vector2.from_angle(ang)
		var side: Vector2 = dir.orthogonal()
		var col: Color = Color(1.0, 0.42, 0.22, 0.75) if _ult_active else (Color(1.0, 0.56, 0.24, 0.68) if is_backpedaling else Color(0.98, 0.84, 0.48, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 29.0, ang - 0.52, ang + 0.52, 16, col, 2.4)
		var pts := PackedVector2Array([dir * 38.0, dir * 29.0 + side * 6.5, dir * 29.0 - side * 6.5])
		draw_colored_polygon(pts, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ─── Ataque com armas / Garras Bestiais ───────────────────────────────────────
func _try_attack() -> void:
	if state == HeroState.DASHING or state == HeroState.SKILL or state == HeroState.DEAD:
		return
	if _ult_active and _beast_claws != null:
		_combo.request_attack(_beast_claws, RunData.get_attack_speed_mult() * 1.15)
		return
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null:
		return
	_combo.request_attack(weapon, RunData.get_attack_speed_mult())


func _move_shape(move: ComboMove) -> String:
	match move.body_animation:
		"claw_left", "claw_right", "claw_cross", "claw_pounce", "swing_vertical", "rapid_thrust", "thrust_long":
			return move.body_animation
		"thrust":
			return "thrust"
		"spin_360":
			return "spin"
		"swing_horizontal":
			return "swing_horizontal"
	return "arc"


func _move_arc(move: ComboMove, weapon: WeaponData) -> float:
	if move.body_animation == "claw_cross":
		return deg_to_rad(160.0)
	if move.body_animation == "claw_left" or move.body_animation == "claw_right":
		return deg_to_rad(135.0)
	if weapon != null and weapon.weapon_type == WeaponData.WeaponType.AXE:
		return deg_to_rad(150.0)
	if move.body_animation == "swing_vertical":
		return deg_to_rad(110.0)
	return deg_to_rad(130.0)


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, _duration: float) -> void:
	state = HeroState.ATTACKING
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_facing = facing_angle
	_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	var pref: String = _anim_prefix()
	_atk_anim_key = _attack_anim_for_move(pref, move, _facing_dir)
	var m_cfg: Dictionary = _move_profile_for_anim(_atk_anim_key)
	var aim_dir: Vector2 = Vector2.from_angle(_atk_facing)
	if _rig != null:
		_rig.impulse_squash(m_cfg.get("squash_windup", Vector2(1.07, 0.93)))
		_rig.impulse_recoil(aim_dir * float(m_cfg.get("recoil_windup", -3.0)))
		_rig.impulse_lean(-aim_dir.x * 0.04)
		_rig.set_action_pose(_atk_anim_key, 0.0, _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.04, 0.0)
	# Flags da Maestria de Troca: consumidas UMA vez por golpe e compartilhadas entre os alvos
	_atk_crit_flag = bool(RunData.consume_attack_flag("guaranteed_crit", false))
	_atk_kb_mult = float(RunData.consume_attack_flag("knockback_multiplier", 1.0))
	if move.movement_impulse.x != 0.0:
		_impulse = aim_dir * move.movement_impulse.x * 6.0
	match _move_shape(move):
		"claw_left", "claw_right":
			AudioManager.play("swing", 0.95, 0.14)
		"claw_cross":
			AudioManager.play("swing_heavy", 0.9, 0.1)
		"claw_pounce":
			AudioManager.play("swing_heavy", 1.0, 0.08)
		"thrust", "rapid_thrust", "thrust_long":
			AudioManager.play("thrust", 0.85 if _move_shape(move) == "rapid_thrust" else 0.7)
		"spin":
			AudioManager.play("swing_heavy", 0.8)
		_:
			AudioManager.play("swing_heavy" if weapon.weapon_type == WeaponData.WeaponType.AXE else "swing", 0.7)


func _on_move_hit(move: ComboMove, weapon: WeaponData, _index: int) -> void:
	var origin: Vector2 = global_position
	var shape: String = _move_shape(move)
	var targets: Array = []
	var fx_parent: Node = get_parent()
	var fx_pos: Vector2 = global_position + ATTACK_ORIGIN
	var is_claws: bool = weapon == _beast_claws
	var fx_col: Color = weapon.accent_color
	if not is_claws:
		var inf: Dictionary = RunData.get_infusion(_atk_slot)
		if not inf.is_empty():
			fx_col = fx_col.lerp(RunData.ELEMENT_COLORS.get(inf["element"], fx_col), 0.72)
	var style_tag: String = "axe" if (not is_claws and weapon.weapon_type == WeaponData.WeaponType.AXE) else ""

	var m_cfg: Dictionary = _move_profile_for_anim(_atk_anim_key)
	var hit_dir: Vector2 = Vector2.from_angle(_atk_facing)
	var flip_override: int = -1
	var anim_prefix: String = _anim_prefix()
	if anim_prefix == "axe_" and move.body_animation == "spin_360":
		flip_override = 0
	elif anim_prefix == "raged_" and move.body_animation == "claw_right" and _facing_dir in ["down", "up"]:
		flip_override = 0 if _facing_left else 1
	var tip_local: Vector2 = ATTACK_ORIGIN
	if _rig != null:
		_rig.set_action_pose(_atk_anim_key, _combo.get_hit_frac(), _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.055, 0.0, flip_override)
		tip_local = _rig.get_weapon_tip_local(_atk_anim_key, -1, ATTACK_ORIGIN)
		_rig.impulse_squash(m_cfg.get("squash_impact", Vector2(1.18, 0.84)))
		_rig.impulse_recoil(hit_dir * float(m_cfg.get("recoil_impact", 7.0)))
		_rig.impulse_lean(hit_dir.x * float(m_cfg.get("lean_impact", 0.10)))
		var sm_px: float = float(m_cfg.get("smear_px", 16.0))
		var sm_dur: float = float(m_cfg.get("smear_dur", 0.085))
		_rig.trigger_smear(hit_dir, sm_px, sm_dur, fx_col)
		var ghosts_n: int = int(m_cfg.get("ghosts", 0))
		if ghosts_n > 0:
			var gcol := Color(fx_col.r, fx_col.g, fx_col.b, 0.42)
			_rig.spawn_ghost(fx_parent, global_position - hit_dir * 8.0, gcol, 0.18, -1.0)
			if ghosts_n > 1:
				_rig.spawn_ghost(fx_parent, global_position - hit_dir * 18.0, Color(gcol.r, gcol.g, gcol.b, 0.24), 0.14, -2.0)

	fx_pos = _sweet_spot_fx_pos(origin, hit_dir, shape, style_tag, tip_local)
	if _rig != null:
		var dust_n: int = int(m_cfg.get("impact_dust", 0))
		if dust_n > 0:
			EnvUtil.make_dust_burst(fx_parent, fx_pos, hit_dir, Color(0.84, 0.78, 0.68, 0.58), dust_n)
	if (shape == "swing_vertical" and style_tag == "axe") or shape == "claw_pounce":
		PixelFX.spawn(fx_parent, "ground-slam", fx_pos, {
			"pivot_override": Vector2(144, 164),
			"scale": Vector2(0.68, 0.62),
			"modulate": Color(1.35, 0.65, 0.38, 0.95) if is_claws else Color(1.15, 0.98, 0.82, 0.9),
			"speed_scale": 1.9,
			"z_index": 5,
		})

	match shape:
		"claw_left", "claw_right", "claw_cross":
			var arc: float = _move_arc(move, weapon)
			var reach_c: float = weapon.reach * (1.12 if shape == "claw_cross" else 1.0)
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, arc, reach_c)
			SlashFX.spawn(fx_parent, fx_pos, shape, _atk_facing, arc, reach_c, fx_col, "", _atk_index)
		"claw_pounce":
			var pounce_r: float = weapon.reach * 1.25
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, TAU, pounce_r)
			SlashFX.spawn(fx_parent, fx_pos, "claw_pounce", _atk_facing, TAU, pounce_r, fx_col, "", _atk_index)
			BurstFX.spawn(fx_parent, fx_pos, Color(1.0, 0.35, 0.16), 95.0, 14, true, 0.32, "fire-ring")
		"rapid_thrust":
			var dir_r: Vector2 = Vector2.from_angle(_atk_facing)
			var len_r: float = weapon.reach * 1.05
			targets = Combat.enemies_in_line(get_tree(), origin, dir_r, len_r, 30.0)
			SlashFX.spawn(fx_parent, fx_pos, "rapid_thrust", _atk_facing, 0.0, len_r, fx_col, style_tag, _atk_index)
		"thrust", "thrust_long":
			var dir: Vector2 = Vector2.from_angle(_atk_facing)
			var length: float = weapon.reach * (1.24 if shape == "thrust_long" else 1.15)
			var width_t: float = 28.0 if shape == "thrust_long" else 24.0
			targets = Combat.enemies_in_line(get_tree(), origin, dir, length, width_t)
			SlashFX.spawn(fx_parent, fx_pos, shape, _atk_facing, 0.0, length, fx_col, style_tag, _atk_index)
		"spin":
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, TAU, weapon.reach * 1.05)
			SlashFX.spawn(fx_parent, fx_pos, "spin", _atk_facing, TAU, weapon.reach * 1.05, fx_col, style_tag, _atk_index)
		_:
			var arc: float = _move_arc(move, weapon)
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, arc, weapon.reach)
			SlashFX.spawn(fx_parent, fx_pos, shape, _atk_facing, arc, weapon.reach, fx_col, style_tag, _atk_index)

	if targets.is_empty():
		return

	var base: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var passive_lvl: int = int(RunData.kit_levels["passive"])
	var crit_mult: float = [2.0, 2.5, 3.0][clampi(passive_lvl - 1, 0, 2)]
	var healed: float = 0.0
	var any_crit: bool = false
	for e in targets:
		var crit: bool = _atk_crit_flag or randf() < RunData.get_crit_chance()
		any_crit = any_crit or crit
		var dmg: float = base * (crit_mult if crit else 1.0) * randf_range(0.92, 1.08)
		var kb_dir: Vector2 = (e.global_position - origin).normalized()
		var kb: Vector2 = kb_dir * weapon.knockback * _atk_kb_mult
		if is_claws:
			e.take_hit(dmg, {"crit": crit, "knockback": kb, "color": Color(1.0, 0.35, 0.2)})
		else:
			Combat.hit_with_weapon(self, e, dmg, _atk_slot, crit, kb)
		if _ult_active and healed < ULT_HEAL_CAP_PER_SWING:
			healed += ULT_HEAL_PER_HIT
	_dealt_since_switch = true
	AudioManager.play("crit" if any_crit else "hit", 0.75)

	var cam_kick: float = float(m_cfg.get("cam_kick", 2.5))
	kick_camera(hit_dir * (maxf(cam_kick, 4.5) if any_crit else cam_kick))
	var z_punch: float = float(m_cfg.get("zoom_punch", 0.0))
	if any_crit:
		punch_zoom(maxf(z_punch, 0.025))
	elif z_punch > 0.0:
		punch_zoom(z_punch)

	var shud: float = float(m_cfg.get("shudder", 0.0))
	if _rig != null and (shud > 0.0 or any_crit):
		_rig.trigger_shudder(maxf(shud, 2.4 if any_crit else 0.0), 0.10, hit_dir)

	add_shake(5.5 if (any_crit or shape == "claw_pounce") else (3.4 if is_claws else 2.2))
	var hs: float = float(m_cfg.get("hitstop", 0.0))
	if any_crit:
		hs = maxf(hs, 0.045)
	if hs > 0.0:
		GameManager.hitstop(hs)
	if healed > 0.0:
		heal(healed, is_claws)


func _sweet_spot_fx_pos(origin: Vector2, hit_dir: Vector2, shape: String, style_tag: String, tip_local: Vector2) -> Vector2:
	match shape:
		"claw_pounce":
			return origin + tip_local
		"swing_vertical":
			if style_tag == "axe":
				return origin + tip_local
			return origin + Vector2(hit_dir.x * 46.0, hit_dir.y * 26.0 - 46.0)
		"spin", "spin_360":
			return origin + Vector2(0.0, -56.0)
		"rapid_thrust":
			return origin + Vector2(0.0, clampf(tip_local.y, -74.0, -36.0)) + hit_dir * 38.0
		"thrust", "thrust_long", "active_thrust":
			return origin + Vector2(0.0, clampf(tip_local.y, -74.0, -36.0)) + hit_dir * 22.0
		"claw_left", "claw_right", "claw_cross":
			return origin + Vector2(hit_dir.x * 54.0, hit_dir.y * 30.0 - 50.0)
		_:
			if style_tag == "axe":
				return origin + Vector2(hit_dir.x * 52.0, hit_dir.y * 28.0 - 46.0)
			return origin + Vector2(0.0, -46.0) + hit_dir * 8.0


func _on_move_finished() -> void:
	_atk_move = null
	_atk_anim_key = ""
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


func _cancel_attack() -> void:
	_combo.cancel(false)
	_atk_move = null
	_atk_anim_key = ""


# ─── Dash ────────────────────────────────────────────────────────────────────
func _try_dash() -> void:
	if dash_cd > 0.0 or state == HeroState.DASHING or state == HeroState.DEAD:
		return
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(facing_angle)
	_cancel_attack()
	var lvl: int = int(RunData.kit_levels["dash"])
	_dash_dir = dir.normalized()
	_dash_total_time = DASH_TIME * [1.0, 1.2, 1.35][clampi(lvl - 1, 0, 2)]
	_dash_time = _dash_total_time
	_iframes = maxf(_iframes, _dash_time + 0.06)
	dash_cd = get_dash_cooldown_max()
	state = HeroState.DASHING
	AudioManager.play("dash", 0.7)
	EnvUtil.make_dust_burst(get_parent(), global_position, -_dash_dir, Color(0.95, 0.8, 0.55, 0.75), 10)
	PixelFX.spawn(get_parent(), "dash-dust", global_position, {
		"scale": Vector2(0.72, 0.72),
		"modulate": Color(1.0, 0.92, 0.8, 0.78),
		"speed_scale": 1.8,
		"additive": false,
		"z_index": 3,
	})
	_ghost_t = 0.0
	if _rig != null:
		_rig.impulse_squash(Vector2(1.26, 0.78))
		_rig.impulse_lean(_dash_dir.x * 0.14)
		var sm_col := Color(1.0, 0.42, 0.2, 1.0) if _ult_active else Color(1.0, 0.82, 0.5, 1.0)
		_rig.trigger_smear(_dash_dir, 26.0, _dash_total_time, sm_col)


# ─── Ativa: Ponteiro de Ferro ────────────────────────────────────────────────
func _try_active() -> void:
	if active_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL or state == HeroState.DEAD:
		return
	_cancel_attack()
	var lvl: int = int(RunData.kit_levels["active"])
	active_cd = get_active_cooldown_max()
	_skill_dir = Vector2.from_angle(facing_angle)
	_skill_time = ACTIVE_TIME
	state = HeroState.SKILL
	_update_direction_25d(_skill_dir, true, true)
	var sk_anim: String = _skill_anim_for_active(_anim_prefix(), _facing_dir)
	var tip_pos: Vector2 = global_position + ATTACK_ORIGIN
	if _rig != null:
		_rig.impulse_squash(Vector2(1.18, 0.85))
		_rig.impulse_recoil(_skill_dir * 9.0)
		_rig.trigger_smear(_skill_dir, 28.0, ACTIVE_TIME, Color(1.0, 0.48, 0.32, 1.0))
		_rig.spawn_ghost(get_parent(), global_position, Color(1.0, 0.5, 0.3, 0.42), 0.18, -1.0)
		_rig.set_action_pose(sk_anim, 0.0, 0.3, _move_profile_for_anim(sk_anim), cos(_skill_dir.angle()) * 0.08, 2.0)
		var sk_tip: Vector2 = _rig.get_weapon_tip_local(sk_anim, _rig.impact_frame_for(sk_anim, 4), ATTACK_ORIGIN)
		tip_pos = _sweet_spot_fx_pos(global_position, _skill_dir, "active_thrust", "", sk_tip)

	var width: float = 26.0 if lvl < 3 else 38.0
	var dmg_mult: float = [1.0, 1.5, 2.0][clampi(lvl - 1, 0, 2)]
	var dmg: float = (16.0 + RunData.get_attribute("DEX") * 2.0 + RunData.get_attribute("FOR") * 0.8) * dmg_mult * RunData.get_forge_damage_mult()
	var targets: Array = Combat.enemies_in_line(get_tree(), global_position, _skill_dir, ACTIVE_LENGTH, width)
	if _ult_active:
		SlashFX.spawn(get_parent(), tip_pos, "claw_cross", facing_angle, deg_to_rad(150.0), 120.0, Color(1.0, 0.35, 0.18))
		SlashFX.spawn(get_parent(), tip_pos, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.28, 0.16))
	else:
		SlashFX.spawn(get_parent(), tip_pos, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.45, 0.3))
	AudioManager.play("active", 0.8)
	for e in targets:
		e.apply_vulnerable(4.0)
		e.take_hit(dmg, {"knockback": _skill_dir * 240.0, "color": Color(1.0, 0.5, 0.4)})
	if not targets.is_empty():
		_dealt_since_switch = true
		add_shake(4.0)
		kick_camera(_skill_dir * 4.0)


# ─── Troca de arma e Passiva ─────────────────────────────────────────────────
func _try_switch(slot: int) -> void:
	if _ult_active or _switch_cd > 0.0 or state == HeroState.DEAD:
		return
	if RunData.switch_weapon(slot):
		_switch_cd = SWITCH_COOLDOWN


func _try_switch_cycle(direction: int) -> void:
	if _ult_active or _switch_cd > 0.0 or state == HeroState.DEAD:
		return
	if RunData.cycle_weapon(direction):
		_switch_cd = SWITCH_COOLDOWN


func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	_combo.cancel(true)
	_atk_move = null
	_atk_anim_key = ""
	var lvl: int = int(RunData.kit_levels["passive"])
	RunData.set_attack_flag("guaranteed_crit", true)
	RunData.set_attack_flag("knockback_multiplier", 1.5 + RunData.get_attribute("FOR") * 0.05 + (lvl - 1) * 0.4)
	if _dealt_since_switch and not _ult_active:
		var bonus: float = 1.5 if lvl >= 2 else 1.0
		_add_ult_charge(ULT_CHARGE_PER_SWITCH * bonus)
	_dealt_since_switch = false
	AudioManager.play("switch", 0.6)
	_update_weapon_visual()
	if _rig != null:
		_rig.impulse_squash(Vector2(0.88, 1.12))
	_switch_flash = 0.24
	var nw: WeaponData = RunData.get_active_weapon()
	var acc: Color = nw.accent_color if nw != null else Color(1.0, 0.85, 0.4)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -46), acc.lerp(Color(1.0, 0.9, 0.55), 0.5), 36.0, 8, true, 0.22)
	PixelFX.spawn(get_parent(), "parry", global_position + Vector2(0, -48), {
		"scale": Vector2(0.72, 0.72),
		"modulate": Color(1.35, 1.12, 0.55, 0.95),
		"speed_scale": 1.6,
		"z_index": 7,
	})


func _on_weapon_equipped(slot: int, _weapon: WeaponData) -> void:
	if slot == RunData.active_slot:
		_update_weapon_visual()


func _update_weapon_visual() -> void:
	if _weapon_pivot == null or _weapon_sprite == null:
		return
	var weapon: WeaponData = RunData.get_active_weapon()
	if _ult_active or weapon == null or not combat_enabled or _uses_integrated_weapon():
		_weapon_pivot.visible = false
		_weapon_sprite.visible = false
		return
	var tex: Texture2D = weapon.sprite
	if tex == null:
		tex = load(SPRITE_DIR + String(WEAPON_TEX.get(int(weapon.weapon_type), "weapon_sword")) + ".png")
	_weapon_sprite.texture = tex
	var has_tex: bool = tex != null
	_weapon_pivot.visible = has_tex
	_weapon_sprite.visible = has_tex
	if has_tex:
		match weapon.weapon_type:
			WeaponData.WeaponType.SWORD:
				_weapon_sprite.scale = Vector2(0.76, 0.76)
				_weapon_base_offset = Vector2(36.0, 1.0) + weapon.hand_offset
				_weapon_two_handed = false
				if _offhand_grip != null:
					_offhand_grip.visible = false
			WeaponData.WeaponType.AXE:
				_weapon_sprite.scale = Vector2(0.78, 0.78)
				_weapon_base_offset = Vector2(24.0, 1.0) + weapon.hand_offset
				_weapon_two_handed = true
				if _offhand_grip != null:
					_offhand_grip.visible = true
					_offhand_grip.position = Vector2(18.0, 0.0)
			WeaponData.WeaponType.SPEAR:
				_weapon_sprite.scale = Vector2(0.76, 0.76)
				_weapon_base_offset = Vector2(24.0, 4.5) + weapon.hand_offset
				_weapon_two_handed = true
				if _offhand_grip != null:
					_offhand_grip.visible = true
					_offhand_grip.position = Vector2(22.0, 0.0)
			_:
				_weapon_sprite.scale = Vector2(0.74, 0.74)
				_weapon_base_offset = Vector2(tex.get_width() * 0.32, 0.0) + weapon.hand_offset
				_weapon_two_handed = false
				if _offhand_grip != null:
					_offhand_grip.visible = false
		_weapon_sprite.offset = _weapon_base_offset


# ─── Ultimate: Desafiando a Morte ────────────────────────────────────────────
func _add_ult_charge(amount: float) -> void:
	RunData.ultimate_charge = clampf(RunData.ultimate_charge + amount, 0.0, 100.0)
	EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)


func _on_enemy_killed(_enemy: Node) -> void:
	if combat_enabled and not _ult_active:
		_add_ult_charge(ULT_CHARGE_PER_KILL)


func _try_ultimate() -> void:
	if _ult_active or RunData.ultimate_charge < 100.0 or state == HeroState.DEAD:
		return
	_combo.cancel(true)
	_atk_move = null
	_atk_anim_key = ""
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE
	_ult_active = true
	_ult_time = ULT_DURATION
	if _weapon_pivot != null:
		_weapon_pivot.visible = false
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	AudioManager.play("ultimate", 0.95, 0.0)
	punch_zoom(0.09)
	GameManager.hitstop(0.055)
	add_shake(11.0)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.38, 0.16), 150.0, 26, true, 0.65, "fire-ring")
	if _rig != null:
		_rig.impulse_squash(Vector2(1.32, 0.74))
		_rig.trigger_white_flash(0.12)
		_rig.set_manual_frame("raged_idle_" + _facing_dir, 0)
	queue_redraw()
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "DESAFIANDO A MORTE — Forma Bestial! Imortal, garras exclusivas e cura por golpe!", 2.4)


func _end_ultimate() -> void:
	_combo.cancel(true)
	_atk_move = null
	_atk_anim_key = ""
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE
	_ult_active = false
	_ult_time = 0.0
	_update_weapon_visual()
	if _rig != null:
		_rig.impulse_squash(Vector2(0.9, 1.08))
		_rig.trigger_white_flash(0.06)
	if state != HeroState.DEAD:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.5, 0.25), 50.0, 10, false, 0.35)
	if _rig != null:
		_rig.set_manual_frame(_anim_prefix() + "idle_" + _facing_dir, 0)
	queue_redraw()
	EventBus.emit_signal("ultimate_deactivated")


# ─── Vida ────────────────────────────────────────────────────────────────────
func take_damage(amount: int, source: Node = null) -> void:
	if state == HeroState.DEAD or not combat_enabled:
		return
	if _iframes > 0.0 or state == HeroState.DASHING:
		return
	if _ult_active:
		RunData.hp = maxf(1.0, RunData.hp - amount)
	else:
		RunData.hp -= amount
	_iframes = HIT_IFRAMES
	var away: Vector2 = Vector2.from_angle(randf() * TAU)
	if is_instance_valid(source) and source is Node2D:
		away = (global_position - (source as Node2D).global_position).normalized()
	if _rig != null:
		_rig.trigger_hit_flash(Color(1.0, 0.3, 0.28, 1.0), 0.16)
		_rig.trigger_white_flash(0.045)
		_rig.impulse_recoil(away * 8.5)
		_rig.impulse_lean(away.x * 0.14)
		_rig.impulse_squash(Vector2(0.86, 1.12))
		_rig.trigger_shudder(3.2, 0.12, away)
	kick_camera(away * 4.0)
	GameManager.hitstop(0.04, 0.12)
	add_shake(6.0)
	AudioManager.play("hero_hurt", 0.8)
	FloatText.spawn(get_parent(), global_position + Vector2(0, -100), "-%d" % amount, Color(1.0, 0.35, 0.35), 20)
	EventBus.emit_signal("hero_damaged", amount, source)
	EventBus.emit_signal("hero_hp_changed", int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp)
	if RunData.hp <= 0.0:
		_die()


func heal(amount: float, show_text: bool = true) -> void:
	if state == HeroState.DEAD:
		return
	var before: float = RunData.hp
	RunData.hp = minf(RunData.hp + amount, RunData.max_hp)
	var gained: int = int(round(RunData.hp - before))
	if gained > 0:
		if show_text:
			FloatText.spawn(get_parent(), global_position + Vector2(0, -100), "+%d" % gained, Color(0.45, 1.0, 0.55), 20)
		EventBus.emit_signal("hero_healed", gained)
	EventBus.emit_signal("hero_hp_changed", int(ceil(RunData.hp)), RunData.max_hp)


func _die() -> void:
	RunData.hp = 0.0
	state = HeroState.DEAD
	_cancel_attack()
	if _ult_active:
		_end_ultimate()
	if _weapon_pivot != null:
		_weapon_pivot.visible = false
	_weapon_sprite.visible = false
	GameManager.hitstop(0.09, 0.05)
	add_shake(10.0)
	var side: float = -1.0 if (_sprite != null and _sprite.flip_h) else 1.0
	if _rig != null:
		_rig.play_death_fall(side, get_parent(), global_position, Color(0.75, 0.72, 0.68, 0.7), func(): add_shake(5.0))
	EventBus.emit_signal("hero_died")


func add_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)

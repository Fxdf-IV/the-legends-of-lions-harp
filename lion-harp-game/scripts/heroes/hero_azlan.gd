# scripts/heroes/hero_azlan.gd
# Azlan — Leonino Fighter, único herói jogável do protótipo 2D.
# Kit (GDD v3.0, seção 5):
#   Dash     Passo do Predador   — Espaço; i-frames; escala com DEX
#   Passiva  Maestria de Troca   — trocar de arma: próximo ataque crítico + empurrão (FOR)
#   Ativa    Ponteiro de Ferro   — Q / botão direito; estocada perfurante que aplica Vulnerabilidade
#   Ultimate Desafiando a Morte  — R / Shift; imortal por 6 s e golpes curam; carga por abates e trocas
# A cena é montada em código (_build_nodes) para não depender de nós criados no editor.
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
const FRAME_W: int = 160
const FRAME_H: int = 208
const FRAME_COLS: int = 4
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
const GHOST_INTERVAL: float = 0.026
# Quadro de contato de cada folha 2.5D (calibrado nas spritesheets). O golpe segura a pose de
# antecipação, passa rápido pelo intermediário e chega ao quadro de contato no instante exato do dano.
const IMPACT_FRAME: Dictionary = {
	"sword_atk_h": 1, "sword_atk_v": 3, "sword_atk_thrust": 2,
	"axe_atk_h": 1, "axe_atk_v": 2,
	"spear_atk_thrust": 1, "spear_atk_rapid": 2, "spear_atk_lunge": 2,
	"raged_atk_claw": 1, "raged_atk_cross": 2, "raged_atk_pounce": 2,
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
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _dealt_since_switch: bool = false
var _impulse: Vector2 = Vector2.ZERO
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _shake: float = 0.0
var _walk_t: float = 0.0
var _step_dust_t: float = 0.0
var _hurt_flash: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _facing_dir: String = "down"
var _facing_left: bool = false
var _mat: ShaderMaterial = null
var _weapon_mat: ShaderMaterial = null
# Atuação procedural sobre os quadros 2.5D (peso, inclinação, recuo, flashes)
var _lean_kick: float = 0.0
var _recoil: Vector2 = Vector2.ZERO
var _white_flash: float = 0.0
var _switch_flash: float = 0.0
var _last_step: int = -1
var _was_moving: bool = false
var _prev_facing_key: String = ""
var _ghost_t: float = 0.0
var _shadow: Sprite2D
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
var _atk_t: float = 0.0
var _atk_dur: float = 0.3
var _atk_hit_frac: float = 0.5
var _atk_facing: float = 0.0
var _atk_crit_flag: bool = false
var _atk_kb_mult: float = 1.0

# Nós
var _body_pivot: Node2D
var _sprite: AnimatedSprite2D
var _weapon_pivot: Node2D
var _weapon_sprite: Sprite2D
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


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	col.shape = circle
	add_child(col)

	_tex_default = sprite_default if sprite_default != null else load(SPRITE_DIR + "azlan.png")
	_tex_ult = sprite_ultimate if sprite_ultimate != null else load(SPRITE_DIR + "azlan_raged.png")
	_beast_claws = _build_beast_claws()

	_shadow = EnvUtil.make_shadow(24.0, 0.52)
	add_child(_shadow)
	_body_pivot = Node2D.new()
	add_child(_body_pivot)
	_sprite = AnimatedSprite2D.new()
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_sprite.centered = true
	_sprite.offset = Vector2(0, -FRAME_H * 0.5)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = _build_sprite_frames()
	_mat = EnvUtil.make_entity_material()
	_sprite.material = _mat
	_body_pivot.add_child(_sprite)
	_sprite.play("idle_down")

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
	_camera.position_smoothing_speed = 7.0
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


func _add_sheet_set(sf: SpriteFrames, prefix: String, dir_path: String, walk_fps: float, atk_fps: float, fallback_tex: Texture2D, idle_down_override: Texture2D = null) -> void:
	for dir in ["down", "up", "side"]:
		var walk_tex: Texture2D = load(dir_path + "walk_%s.png" % dir)
		var atk_tex: Texture2D = load(dir_path + "attack_%s.png" % dir)
		var walk_name: String = prefix + "walk_" + dir
		var idle_name: String = prefix + "idle_" + dir
		var atk_name: String = prefix + "attack_" + dir
		sf.add_animation(walk_name)
		sf.set_animation_speed(walk_name, walk_fps)
		sf.set_animation_loop(walk_name, true)
		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 4.5 if prefix == "raged_" else 4.0)
		sf.set_animation_loop(idle_name, true)
		sf.add_animation(atk_name)
		sf.set_animation_speed(atk_name, atk_fps)
		sf.set_animation_loop(atk_name, false)

		if walk_tex != null:
			var fw: int = int(walk_tex.get_width() / FRAME_COLS)
			var fh: int = walk_tex.get_height()
			for i in range(FRAME_COLS):
				var at := AtlasTexture.new()
				at.atlas = walk_tex
				at.region = Rect2(i * fw, 0, fw, fh)
				sf.add_frame(walk_name, at)
				if i == 0:
					if dir == "down" and idle_down_override != null:
						sf.add_frame(idle_name, idle_down_override)
					else:
						sf.add_frame(idle_name, at)
		elif fallback_tex != null:
			sf.add_frame(walk_name, fallback_tex)
			sf.add_frame(idle_name, idle_down_override if (dir == "down" and idle_down_override != null) else fallback_tex)

		# Recuo ("andar de costas"): passada em ordem inversa, olhar e arma continuam na mira
		var back_name: String = prefix + "walkback_" + dir
		sf.add_animation(back_name)
		sf.set_animation_speed(back_name, walk_fps * 0.82)
		sf.set_animation_loop(back_name, true)
		for i in range(sf.get_frame_count(walk_name) - 1, -1, -1):
			sf.add_frame(back_name, sf.get_frame_texture(walk_name, i))

		if atk_tex != null:
			var afw: int = int(atk_tex.get_width() / FRAME_COLS)
			var afh: int = atk_tex.get_height()
			for i in range(FRAME_COLS):
				var at2 := AtlasTexture.new()
				at2.atlas = atk_tex
				at2.region = Rect2(i * afw, 0, afw, afh)
				sf.add_frame(atk_name, at2)
		elif walk_tex != null:
			sf.add_frame(atk_name, sf.get_frame_texture(walk_name, 0))
		elif fallback_tex != null:
			sf.add_frame(atk_name, fallback_tex)


func _add_single_anim(sf: SpriteFrames, anim_name: String, tex_path: String, fps: float, loop: bool, fallback_anim: String = "") -> void:
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	var tex: Texture2D = load(tex_path)
	if tex != null:
		var fw: int = int(tex.get_width() / FRAME_COLS)
		var fh: int = tex.get_height()
		for i in range(FRAME_COLS):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, 0, fw, fh)
			sf.add_frame(anim_name, at)
	elif fallback_anim != "" and sf.has_animation(fallback_anim) and sf.get_frame_count(fallback_anim) > 0:
		for i in range(sf.get_frame_count(fallback_anim)):
			sf.add_frame(anim_name, sf.get_frame_texture(fallback_anim, i))
	elif _tex_default != null:
		sf.add_frame(anim_name, _tex_default)


func _build_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var raged_idle_down: Texture2D = load(AZLAN_SHEET_DIR + "raged/raged_idle_down.png")
	if raged_idle_down == null:
		raged_idle_down = load(AZLAN_SHEET_DIR + "raged_idle_down.png")
	_add_sheet_set(sf, "", AZLAN_SHEET_DIR, 9.5, 10.0, _tex_default)
	# Na dungeon a passada é de corrida (folhas armadas com pernas da folha de andar)
	_add_sheet_set(sf, "sword_", AZLAN_SHEET_DIR + "sword/", 11.0, 10.0, _tex_default)
	_add_sheet_set(sf, "axe_", AZLAN_SHEET_DIR + "axe/", 10.2, 10.0, _tex_default)
	_add_sheet_set(sf, "spear_", AZLAN_SHEET_DIR + "spear/", 10.8, 10.0, _tex_default)
	_add_sheet_set(sf, "raged_", AZLAN_SHEET_DIR + "raged/", 12.5, 10.0, _tex_ult, raged_idle_down)

	for dir in ["down", "up", "side"]:
		_add_single_anim(sf, "sword_atk_h_" + dir, AZLAN_SHEET_DIR + "sword/atk_h_%s.png" % dir, 10.0, false, "sword_attack_" + dir)
		_add_single_anim(sf, "sword_atk_v_" + dir, AZLAN_SHEET_DIR + "sword/atk_v_%s.png" % dir, 10.0, false, "sword_attack_" + dir)
		_add_single_anim(sf, "sword_atk_thrust_" + dir, AZLAN_SHEET_DIR + "sword/atk_thrust_%s.png" % dir, 10.0, false, "sword_attack_" + dir)
		_add_single_anim(sf, "axe_atk_h_" + dir, AZLAN_SHEET_DIR + "axe/atk_h_%s.png" % dir, 10.0, false, "axe_attack_" + dir)
		_add_single_anim(sf, "axe_atk_v_" + dir, AZLAN_SHEET_DIR + "axe/atk_v_%s.png" % dir, 10.0, false, "axe_attack_" + dir)
		_add_single_anim(sf, "spear_atk_thrust_" + dir, AZLAN_SHEET_DIR + "spear/attack_%s.png" % dir, 10.0, false, "spear_attack_" + dir)
		_add_single_anim(sf, "spear_atk_rapid_" + dir, AZLAN_SHEET_DIR + "spear/atk_rapid_%s.png" % dir, 12.0, false, "spear_attack_" + dir)
		_add_single_anim(sf, "spear_atk_lunge_" + dir, AZLAN_SHEET_DIR + "spear/atk_lunge_%s.png" % dir, 10.0, false, "spear_attack_" + dir)
		_add_single_anim(sf, "raged_atk_claw_" + dir, AZLAN_SHEET_DIR + "raged/atk_claw_%s.png" % dir, 12.0, false, "raged_attack_" + dir)
		_add_single_anim(sf, "raged_atk_cross_" + dir, AZLAN_SHEET_DIR + "raged/atk_cross_%s.png" % dir, 12.0, false, "raged_attack_" + dir)
		_add_single_anim(sf, "raged_atk_pounce_" + dir, AZLAN_SHEET_DIR + "raged/atk_pounce_%s.png" % dir, 10.0, false, "raged_attack_" + dir)
	_add_single_anim(sf, "axe_atk_spin", AZLAN_SHEET_DIR + "axe/atk_spin.png", 10.0, false, "axe_attack_side")
	return sf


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
		_make_claw_move("claw_left", 0.24, 5, 28.0, 7, 1.0),
		_make_claw_move("claw_right", 0.24, 5, 32.0, 7, 1.08),
		_make_claw_move("claw_cross", 0.30, 7, 58.0, 10, 1.45),
		_make_claw_move("claw_pounce", 0.42, 9, 115.0, 14, 2.0),
	]
	return w


func _update_direction_25d(vec: Vector2, allow_mirror_vertical: bool = false) -> void:
	if vec.length_squared() < 0.01:
		return
	if absf(vec.y) > absf(vec.x) * 0.85:
		_facing_dir = "up" if vec.y < 0.0 else "down"
		_facing_left = (vec.x < -0.15) if allow_mirror_vertical else false
	else:
		_facing_dir = "side"
		_facing_left = vec.x < 0.0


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
			velocity = _dash_dir * DASH_SPEED * (1.0 + RunData.get_attribute("DEX") * 0.01)
			_dash_time -= delta
			if _dash_time <= 0.0:
				state = HeroState.IDLE
				# Aterrissagem do dash: assenta o peso e levanta poeira na frente
				_squash = Vector2(1.14, 0.88)
				_lean_kick = -_dash_dir.x * 0.08
				EnvUtil.make_dust_burst(get_parent(), global_position, _dash_dir, Color(0.85, 0.78, 0.66, 0.6), 6)
		HeroState.SKILL:
			is_backpedaling = false
			velocity = _skill_dir * 620.0
			_skill_time -= delta
			if _skill_time <= 0.0:
				state = HeroState.IDLE
				_squash = Vector2(1.1, 0.92)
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
			velocity = input_dir * speed + _impulse
			if not _combo.is_attacking():
				state = HeroState.MOVING if input_dir != Vector2.ZERO else HeroState.IDLE
			# Segurar o botão de ataque mantém os golpes (conforto de survivor-like)
			if combat_enabled and not input_locked and Input.is_action_pressed("attack") and not _combo.is_attacking():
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
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_white_flash = maxf(0.0, _white_flash - delta)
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


# ─── Animação 2.5D quadro a quadro + empunhadura + forma bestial ──────────────
func _hand_socket() -> Vector2:
	var f: int = clampi(_sprite.frame if _sprite != null else 0, 0, FRAME_COLS - 1)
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


func _sync_sprite_offset() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var anim: StringName = _sprite.animation
	if not _sprite.sprite_frames.has_animation(anim) or _sprite.sprite_frames.get_frame_count(anim) <= 0:
		_sprite.offset = Vector2(0, -FRAME_H * 0.5)
		return
	var idx: int = clampi(_sprite.frame, 0, _sprite.sprite_frames.get_frame_count(anim) - 1)
	var cur_tex: Texture2D = _sprite.sprite_frames.get_frame_texture(anim, idx)
	if cur_tex != null:
		_sprite.offset = Vector2(0, -float(cur_tex.get_height()) * 0.5)
	else:
		_sprite.offset = Vector2(0, -FRAME_H * 0.5)


func _animate(delta: float) -> void:
	if state == HeroState.DEAD:
		return
	if _atk_move != null:
		_update_direction_25d(Vector2.from_angle(_atk_facing), true)
	elif state == HeroState.SKILL:
		_update_direction_25d(_skill_dir, true)
	elif combat_enabled:
		if state == HeroState.DASHING:
			_update_direction_25d(_dash_dir, true)
		else:
			_update_direction_25d(Vector2.from_angle(facing_angle), true)
	elif state == HeroState.MOVING or state == HeroState.DASHING:
		_update_direction_25d(velocity, false)

	var anim_prefix: String = _anim_prefix()
	var effective_flip: bool = _facing_left
	if _atk_move != null:
		if anim_prefix == "axe_" and _atk_move.body_animation == "spin_360":
			effective_flip = false
		elif anim_prefix == "raged_" and _atk_move.body_animation == "claw_right" and _facing_dir in ["down", "up"]:
			effective_flip = not _facing_left
	_sprite.flip_h = effective_flip
	var moving: bool = state == HeroState.MOVING
	var dashing: bool = state == HeroState.DASHING
	# Transições de locomoção: arranque estica, parada assenta o peso
	if _atk_move == null and not dashing:
		if moving and not _was_moving:
			_squash = Vector2(0.95, 1.06)
		elif not moving and _was_moving:
			_squash = Vector2(1.07, 0.94)
	_was_moving = moving
	# Virada de direção: pequeno "pop" para a troca de folha não parecer um corte seco
	var facing_key: String = _facing_dir + ("L" if _facing_left else "R")
	if facing_key != _prev_facing_key:
		if _prev_facing_key != "" and _atk_move == null and not dashing:
			_squash *= Vector2(0.94, 1.05)
		_prev_facing_key = facing_key

	# Reprodução do AnimatedSprite2D. Golpes, Ativa e dash controlam o quadro manualmente
	# (pose-chave sincronizada com o dano); andar/idle tocam livres.
	var target_anim: String = anim_prefix + "idle_" + _facing_dir
	var target_spd: float = 1.0
	var manual_frame: int = -1
	if _atk_move != null:
		target_anim = _attack_anim_for_move(anim_prefix, _atk_move, _facing_dir)
		target_spd = 0.0
		manual_frame = _attack_frame(target_anim, _atk_t / maxf(_atk_dur, 0.01), _atk_hit_frac)
	elif state == HeroState.SKILL:
		target_anim = _skill_anim_for_active(anim_prefix, _facing_dir)
		target_spd = 0.0
		manual_frame = _attack_frame(target_anim, 1.0 - _skill_time / ACTIVE_TIME, 0.3)
	elif dashing:
		target_anim = anim_prefix + "walk_" + _facing_dir
		target_spd = 0.0
		manual_frame = 1
	elif moving:
		target_anim = anim_prefix + ("walkback_" if is_backpedaling else "walk_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.45)
		target_spd = spd_ratio
	if _sprite.animation != target_anim:
		_sprite.play(target_anim)
	_sprite.speed_scale = target_spd
	if manual_frame >= 0:
		var fc: int = _sprite.sprite_frames.get_frame_count(_sprite.animation)
		var mf: int = clampi(manual_frame, 0, maxi(fc - 1, 0))
		if _sprite.frame != mf:
			_sprite.frame = mf
	_sync_sprite_offset()

	# Passada sincronizada com os quadros: contato (0 e 2) no chão, passagem (1 e 3) no alto
	var lift: float = 0.0
	var lean: float = 0.0
	if moving:
		var n_frames: float = float(maxi(_sprite.sprite_frames.get_frame_count(_sprite.animation), 1))
		var cyc: float = fposmod((float(_sprite.frame) + _sprite.frame_progress) / n_frames, 1.0)
		var amp: float = 2.6 if is_backpedaling else (3.8 if _ult_active else 2.8)
		lift = absf(sin(cyc * TAU)) * amp
		_walk_t += delta * (16.0 if _ult_active else 12.0)
		var step: int = int(floor(cyc * 2.0)) % 2
		if step != _last_step:
			_last_step = step
			_squash *= Vector2(1.03, 0.97)
			var step_col := Color(1.0, 0.35, 0.14, 0.68) if _ult_active else Color(0.75, 0.72, 0.68, 0.42)
			EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, step_col, 5 if _ult_active else 3)
		# Inclinação na direção do movimento (no recuo o corpo pende para a mira)
		var vx: float = clampf(velocity.x / maxf(move_speed, 1.0), -1.0, 1.0)
		lean = vx * (-0.045 if is_backpedaling else (0.12 if _ult_active else 0.085))
		lean += sin(cyc * TAU) * 0.018
	else:
		_last_step = -1
		_walk_t += delta * (4.2 if _ult_active else 2.6)
		# Idle: troca de peso lenta (a respiração fica na escala)
		lean = sin(_walk_t * 0.55) * (0.022 if _ult_active else 0.012)
	if dashing:
		lean = _dash_dir.x * 0.2
		lift = 3.0
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = GHOST_INTERVAL
			_spawn_ghost()
	elif _atk_move != null:
		lean = cos(_atk_facing) * 0.05

	_lean_kick = lerpf(_lean_kick, 0.0, 1.0 - exp(-10.0 * delta))
	_recoil = _recoil.lerp(Vector2.ZERO, 1.0 - exp(-16.0 * delta))
	_body_pivot.rotation = 0.0
	_body_pivot.skew = lerpf(_body_pivot.skew, clampf(lean + _lean_kick, -0.32, 0.32), 1.0 - exp(-14.0 * delta))
	_body_pivot.position = Vector2(_recoil.x, lerpf(_body_pivot.position.y - _recoil.y * 0.5, -lift, 1.0 - exp(-22.0 * delta)) + _recoil.y * 0.5)
	if _shadow != null:
		var sh: float = 1.0 - clampf(-_body_pivot.position.y / 40.0, 0.0, 0.35)
		_shadow.scale = Vector2(sh, sh) * (1.12 if _ult_active else 1.0)

	# Squash & stretch elástico + respiração/postura bestial
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-15.0 * delta))
	var breath: float = 1.0 + sin(_walk_t * 1.1) * (0.024 if _ult_active else 0.016) if not moving and _atk_move == null and not dashing else 1.0
	var beast_scale: float = 1.06 if _ult_active else 1.0
	var dash_stretch: Vector2 = Vector2.ONE
	if dashing:
		var ax: float = absf(_dash_dir.x)
		dash_stretch = Vector2(lerpf(0.9, 1.16, ax), lerpf(1.14, 0.9, ax))
	_body_pivot.scale = Vector2((_squash.x / breath) * beast_scale * dash_stretch.x, (_squash.y * breath) * beast_scale * dash_stretch.y)

	# Shader do corpo: flash de dano, dash, i-frames, aura elemental/crítico e Forma Bestial
	var tint := Color(1, 1, 1, 1)
	if state == HeroState.DASHING:
		tint = Color(1.45, 1.45, 1.6, 0.85)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)
	if _mat != null:
		_mat.set_shader_parameter("tint_color", tint)
		if _white_flash > 0.0:
			_mat.set_shader_parameter("flash_amount", 1.0 if bool(SaveManager.get_setting("flashes")) else 0.45)
			_mat.set_shader_parameter("flash_color", Color(1.0, 0.97, 0.9, 1.0))
		else:
			_mat.set_shader_parameter("flash_amount", clampf(_hurt_flash / 0.16, 0.0, 1.0) * 0.85)
			_mat.set_shader_parameter("flash_color", Color(1.0, 0.3, 0.28, 1.0))
		if _ult_active:
			_mat.set_shader_parameter("outline_width", 1.5)
			_mat.set_shader_parameter("outline_color", Color(1.0, 0.32, 0.14, 0.92))
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.35, 0.12, 0.32 + 0.15 * sin(_walk_t * 4.0)))
		elif combat_enabled:
			var crit_ready: bool = bool(RunData.peek_attack_flag("guaranteed_crit", false))
			var inf_now: Dictionary = RunData.get_infusion(RunData.active_slot)
			if RunData.plasma_active and not inf_now.is_empty():
				var pc2: Color = RunData.ELEMENT_COLORS["plasma"]
				_mat.set_shader_parameter("outline_width", 1.1)
				_mat.set_shader_parameter("outline_color", Color(pc2.r, pc2.g, pc2.b, 0.8))
				_mat.set_shader_parameter("rim_color", Color(pc2.r, pc2.g, pc2.b, 0.32 + 0.12 * sin(_walk_t * 3.0)))
			elif _switch_flash > 0.0:
				var sk: float = _switch_flash / 0.24
				_mat.set_shader_parameter("outline_width", 1.6)
				_mat.set_shader_parameter("outline_color", Color(1.0, 0.95, 0.75, 0.95))
				_mat.set_shader_parameter("rim_color", Color(1.0, 0.92, 0.6, 0.35 + 0.55 * sk))
			elif crit_ready:
				_mat.set_shader_parameter("outline_width", 1.2)
				_mat.set_shader_parameter("outline_color", Color(1.0, 0.85, 0.32, 0.88))
				_mat.set_shader_parameter("rim_color", Color(1.0, 0.88, 0.38, 0.36 + 0.16 * sin(_walk_t * 5.0)))
			elif not inf_now.is_empty():
				var ec2: Color = RunData.ELEMENT_COLORS.get(inf_now["element"], Color.WHITE)
				_mat.set_shader_parameter("outline_width", 0.0)
				_mat.set_shader_parameter("rim_color", Color(ec2.r, ec2.g, ec2.b, 0.25 + int(inf_now["level"]) * 0.08))
			else:
				_mat.set_shader_parameter("outline_width", 0.0)
				_mat.set_shader_parameter("rim_color", Color(1.0, 0.85, 0.65, 0.0))
		else:
			_mat.set_shader_parameter("outline_width", 0.0)
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.85, 0.65, 0.0))

	# Sprites integrados já desenham mãos, braços e arma no corpo; _weapon_pivot só serve de fallback para futuras armas extras
	if _ult_active or not combat_enabled or RunData.get_active_weapon() == null or _uses_integrated_weapon():
		_weapon_pivot.visible = false
		if _atk_move != null:
			_atk_t += delta
	else:
		_weapon_pivot.visible = true
		var aim_left: bool = cos(facing_angle) < 0.0
		var w_flip: bool = aim_left if _atk_move == null else (cos(_atk_facing) < 0.0)
		_weapon_sprite.flip_v = w_flip
		_hand_grip.flip_v = w_flip
		_offhand_grip.flip_v = w_flip
		_weapon_sprite.offset = Vector2(_weapon_base_offset.x, -_weapon_base_offset.y if w_flip else _weapon_base_offset.y)
		# -3 atrás do corpo (mantendo grips z=1 sobre a arma z=0, ambos atrás do sprite z=0); 1 na frente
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
		if _atk_move != null:
			_atk_t += delta
			_pose_attack(hand_pos)
		else:
			var cur_w: WeaponData = RunData.get_active_weapon()
			var side: float = -1.0 if aim_left else 1.0
			var stride_sway: float = sin(_walk_t) * (0.09 if moving else 0.03)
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


func _impact_frame_for(anim: String, n: int) -> int:
	for key in IMPACT_FRAME:
		if anim.begins_with(key):
			return clampi(int(IMPACT_FRAME[key]), 1, n - 1)
	return clampi(n / 2, 1, n - 1)


# Converte o progresso do golpe (0..1) no quadro da folha: antecipação segurada (ease-in),
# contato exatamente no instante do dano, pose de contato sustentada e recuperação no restante.
func _attack_frame(anim: String, p: float, hit_frac: float) -> int:
	if _sprite == null or not _sprite.sprite_frames.has_animation(anim):
		return 0
	var n: int = _sprite.sprite_frames.get_frame_count(anim)
	if n <= 1:
		return 0
	p = clampf(p, 0.0, 1.0)
	if anim.ends_with("spin"):
		return clampi(int(p * n), 0, n - 1)
	var k: int = _impact_frame_for(anim, n)
	var h: float = clampf(hit_frac, 0.08, 0.92)
	if p < h:
		var q: float = p / h
		return clampi(int(q * q * k), 0, k - 1)
	var hold_end: float = h + (1.0 - h) * 0.45
	if p < hold_end or k >= n - 1:
		return k
	var r: float = (p - hold_end) / maxf(1.0 - hold_end, 0.01)
	return clampi(k + 1 + int(r * float(n - 1 - k)), k + 1, n - 1)


# Rastro do dash: cópias do quadro atual que ficam no lugar e somem (lidas como velocidade)
func _spawn_ghost() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var ftex: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if ftex == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = ftex
	ghost.flip_h = _sprite.flip_h
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.scale = _sprite.scale * _body_pivot.scale
	ghost.skew = _body_pivot.skew
	ghost.offset = _sprite.offset
	ghost.modulate = Color(1.0, 0.36, 0.2, 0.5) if _ult_active else Color(1.0, 0.7, 0.38, 0.42)
	ghost.material = EnvUtil.additive_material()
	get_parent().add_child(ghost)
	# 1 px acima no Y-sort para ficar atrás do herói
	ghost.global_position = global_position + _body_pivot.position + Vector2(0, -1)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func _pose_attack(hand_pos: Vector2) -> void:
	var p: float = clampf(_atk_t / maxf(_atk_dur, 0.01), 0.0, 1.0)
	var windup: float = clampf((0.18 - p) / 0.18, 0.0, 1.0)
	var swing_p: float = clampf((p - 0.14) / maxf(_atk_hit_frac - 0.14, 0.08), 0.0, 1.0)
	var k: float = 1.0 - pow(1.0 - swing_p, 3.0)
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var shape: String = _move_shape(_atk_move)
	match shape:
		"thrust":
			_weapon_pivot.rotation = _atk_facing
			var pull_back: float = -10.0 * windup
			var push: float = pull_back + sin(k * PI * 0.5) * 32.0 * (1.0 - clampf((p - _atk_hit_frac) * 1.9, 0.0, 1.0))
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


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, duration: float) -> void:
	state = HeroState.ATTACKING
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_t = 0.0
	_atk_dur = duration
	_atk_hit_frac = clampf((move.damage_frame / 60.0) / maxf(move.duration, 0.01), 0.1, 0.95)
	_atk_facing = facing_angle
	_update_direction_25d(Vector2.from_angle(_atk_facing), true)
	# Antecipação: o corpo recolhe e puxa para trás antes do golpe
	_squash = Vector2(1.07, 0.93)
	_recoil = -Vector2.from_angle(_atk_facing) * 3.0
	var pref: String = _anim_prefix()
	if _sprite != null and _sprite.sprite_frames != null:
		_sprite.play(_attack_anim_for_move(pref, move, _facing_dir))
		_sprite.frame = 0
		_sprite.speed_scale = 0.4 / maxf(duration, 0.12)
		_sync_sprite_offset()
	# Flags da Maestria de Troca: consumidas UMA vez por golpe e compartilhadas entre os alvos
	_atk_crit_flag = bool(RunData.consume_attack_flag("guaranteed_crit", false))
	_atk_kb_mult = float(RunData.consume_attack_flag("knockback_multiplier", 1.0))
	if move.movement_impulse.x != 0.0:
		_impulse = Vector2.from_angle(_atk_facing) * move.movement_impulse.x * 6.0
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
	_squash = Vector2(1.22, 0.82) if is_claws else Vector2(1.16, 0.86)
	# Contato: o corpo avança junto com a pose de impacto
	var hit_dir: Vector2 = Vector2.from_angle(_atk_facing)
	_recoil = hit_dir * (9.0 if shape in ["thrust_long", "claw_pounce", "spin"] else 6.0)
	_lean_kick = hit_dir.x * 0.1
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
	kick_camera(hit_dir * (4.5 if any_crit else 2.5))
	if any_crit:
		punch_zoom(0.025)
	add_shake(5.5 if (any_crit or shape == "claw_pounce") else (3.4 if is_claws else 2.2))
	if any_crit or shape == "claw_cross" or shape == "claw_pounce" or shape == "thrust_long" or (not is_claws and weapon.weapon_type == WeaponData.WeaponType.AXE):
		var hs: float = 0.045 if (any_crit or shape == "claw_pounce") else (0.032 if (shape == "thrust_long" or (not is_claws and weapon.weapon_type == WeaponData.WeaponType.AXE and shape == "swing_vertical")) else 0.028)
		GameManager.hitstop(hs)
	if healed > 0.0:
		heal(healed, is_claws)


func _on_move_finished() -> void:
	_atk_move = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


func _cancel_attack() -> void:
	_combo.cancel(false)
	_atk_move = null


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
	_dash_time = DASH_TIME * [1.0, 1.2, 1.35][clampi(lvl - 1, 0, 2)]
	_iframes = maxf(_iframes, _dash_time + 0.06)
	dash_cd = get_dash_cooldown_max()
	state = HeroState.DASHING
	_squash = Vector2(1.26, 0.78)
	AudioManager.play("dash", 0.7)
	EnvUtil.make_dust_burst(get_parent(), global_position, -_dash_dir, Color(0.95, 0.8, 0.55, 0.75), 10)
	_ghost_t = 0.0
	_lean_kick = _dash_dir.x * 0.12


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
	_squash = Vector2(1.12, 0.9)
	_recoil = _skill_dir * 8.0
	_update_direction_25d(_skill_dir, true)
	if _sprite != null and _sprite.sprite_frames != null:
		_sprite.play(_skill_anim_for_active(_anim_prefix(), _facing_dir))
		_sprite.frame = 0
		_sprite.speed_scale = 1.65
		_sync_sprite_offset()
	var width: float = 26.0 if lvl < 3 else 38.0
	var dmg_mult: float = [1.0, 1.5, 2.0][clampi(lvl - 1, 0, 2)]
	var dmg: float = (16.0 + RunData.get_attribute("DEX") * 2.0 + RunData.get_attribute("FOR") * 0.8) * dmg_mult * RunData.get_forge_damage_mult()
	var targets: Array = Combat.enemies_in_line(get_tree(), global_position, _skill_dir, ACTIVE_LENGTH, width)
	if _ult_active:
		SlashFX.spawn(get_parent(), global_position + ATTACK_ORIGIN, "claw_cross", facing_angle, deg_to_rad(150.0), 120.0, Color(1.0, 0.35, 0.18))
		SlashFX.spawn(get_parent(), global_position + ATTACK_ORIGIN, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.28, 0.16))
	else:
		SlashFX.spawn(get_parent(), global_position + ATTACK_ORIGIN, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.45, 0.3))
	AudioManager.play("active", 0.8)
	for e in targets:
		e.apply_vulnerable(4.0)
		e.take_hit(dmg, {"knockback": _skill_dir * 240.0, "color": Color(1.0, 0.5, 0.4)})
	if not targets.is_empty():
		_dealt_since_switch = true
		add_shake(4.0)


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
	# Troca sempre reinicia o combo e cancela golpes pendentes da arma anterior
	_combo.cancel(true)
	_atk_move = null
	# Maestria de Troca: próximo ataque crítico e com empurrão ampliado (escala com FOR)
	var lvl: int = int(RunData.kit_levels["passive"])
	RunData.set_attack_flag("guaranteed_crit", true)
	RunData.set_attack_flag("knockback_multiplier", 1.5 + RunData.get_attribute("FOR") * 0.05 + (lvl - 1) * 0.4)
	# Carga da ultimate só se houve dano válido desde a última troca (sem farm parado)
	if _dealt_since_switch and not _ult_active:
		var bonus: float = 1.5 if lvl >= 2 else 1.0
		_add_ult_charge(ULT_CHARGE_PER_SWITCH * bonus)
	_dealt_since_switch = false
	AudioManager.play("switch", 0.6)
	_update_weapon_visual()
	# Floreio da troca: pop de postura + contorno dourado (lê como "crítico carregado")
	_squash = Vector2(0.9, 1.1)
	_switch_flash = 0.24
	var nw: WeaponData = RunData.get_active_weapon()
	var acc: Color = nw.accent_color if nw != null else Color(1.0, 0.85, 0.4)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -46), acc.lerp(Color(1.0, 0.9, 0.55), 0.5), 36.0, 8, true, 0.22)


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
	_squash = Vector2(1.32, 0.74)
	_white_flash = 0.12
	if _sprite != null and _sprite.sprite_frames != null:
		_sprite.play("raged_idle_" + _facing_dir)
		_sprite.frame = 0
	queue_redraw()
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "DESAFIANDO A MORTE — Forma Bestial! Imortal, garras exclusivas e cura por golpe!", 2.4)


func _end_ultimate() -> void:
	_combo.cancel(true)
	_atk_move = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE
	_ult_active = false
	_ult_time = 0.0
	_update_weapon_visual()
	_squash = Vector2(0.9, 1.08)
	_white_flash = 0.06
	if state != HeroState.DEAD:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.5, 0.25), 50.0, 10, false, 0.35)
	if _sprite != null and _sprite.sprite_frames != null:
		_sprite.play(_anim_prefix() + "idle_" + _facing_dir)
		_sprite.frame = 0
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
	_hurt_flash = 0.16
	_white_flash = 0.045
	var away: Vector2 = Vector2.from_angle(randf() * TAU)
	if is_instance_valid(source) and source is Node2D:
		away = (global_position - (source as Node2D).global_position).normalized()
	_recoil = away * 8.0
	_lean_kick = away.x * 0.14
	_squash = Vector2(0.88, 1.1)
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
	# Queda: flash branco, congelamento, pequeno solavanco, tombo para trás com quique e poeira
	_white_flash = 0.12
	if _mat != null:
		_mat.set_shader_parameter("flash_amount", 1.0)
		_mat.set_shader_parameter("flash_color", Color(1.0, 0.97, 0.9, 1.0))
		_mat.set_shader_parameter("outline_width", 0.0)
		_mat.set_shader_parameter("rim_color", Color(1, 1, 1, 0))
	GameManager.hitstop(0.09, 0.05)
	add_shake(10.0)
	_sprite.speed_scale = 0.0
	_body_pivot.skew = 0.0
	var side: float = -1.0 if _sprite.flip_h else 1.0
	var fall_rot: float = -PI * 0.5 * side
	var tw: Tween = create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(func():
		if _mat != null:
			_mat.set_shader_parameter("flash_color", Color(1.0, 0.3, 0.28, 1.0))
			_mat.set_shader_parameter("flash_amount", 0.6)
	)
	tw.tween_property(_body_pivot, "position", Vector2(-side * 6.0, -12.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_body_pivot, "rotation", fall_rot * 0.25, 0.14)
	tw.tween_property(_body_pivot, "position", Vector2(-side * 16.0, 0.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_body_pivot, "rotation", fall_rot, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		add_shake(5.0)
		EnvUtil.make_dust_burst(get_parent(), global_position + Vector2(-side * 40.0, 0.0), Vector2.UP, Color(0.75, 0.72, 0.68, 0.7), 12)
	)
	tw.tween_property(_body_pivot, "rotation", fall_rot * 0.9, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(_body_pivot, "rotation", fall_rot, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float):
		if _mat != null:
			_mat.set_shader_parameter("flash_amount", v)
	, 0.6, 0.0, 0.3)
	tw.parallel().tween_property(_sprite, "modulate", Color(0.62, 0.5, 0.5, 0.92), 0.7)
	if _shadow != null:
		tw.parallel().tween_property(_shadow, "scale", Vector2(1.6, 0.8), 0.4)
	EventBus.emit_signal("hero_died")


func add_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)

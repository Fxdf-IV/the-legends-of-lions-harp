# scripts/heroes/hero_azlan.gd
# Azlan — Leonino Fighter, único herói jogável do protótipo 2D.
# Kit (GDD v3.0, seção 5):
#   Dash     Passo do Predador   — Espaço; i-frames; escala com DEX
#   Passiva  Maestria de Troca   — trocar de arma: próximo ataque crítico + empurrão (FOR)
#   Ativa    Ponteiro de Ferro   — Q / botão direito; estocada perfurante que aplica Vulnerabilidade
#   Ultimate Desafiando a Morte  — R / Shift; imortal por 6 s e golpes curam; carga por abates e trocas
# A cena é montada em código (_build_nodes) usando HeroBase + CharacterRig2D como base oficial de animação.
class_name HeroAzlan
extends HeroBase

@export var sprite_default: Texture2D
@export var sprite_ultimate: Texture2D

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const AZLAN_SHEET_DIR: String = "res://assets/sprites/game2d/azlan/"
const WEAPON_TEX: Dictionary = {0: "weapon_sword", 1: "weapon_axe", 2: "weapon_spear"}
const SPRITE_SCALE: float = 0.5

const DASH_SPEED: float = 820.0
const DASH_TIME: float = 0.18
const DASH_COOLDOWN_BASE: float = 0.9
const SWITCH_COOLDOWN: float = 0.2
const ACTIVE_COOLDOWNS: Array = [6.0, 4.5, 3.5]
const ACTIVE_LENGTH: float = 235.0
const ULT_DURATION: float = 6.0
const ULT_CHARGE_PER_KILL: float = 2.5
const ULT_CHARGE_PER_SWITCH: float = 8.0
const ULT_HEAL_PER_HIT: float = 3.0
const ULT_HEAL_CAP_PER_SWING: float = 12.0
const ACTIVE_TIME: float = 0.24
const GHOST_INTERVAL: float = 0.024

# Quadro de contato calibrado em cada folha 2.5D (referência usada em CharacterAnimProfile)
const IMPACT_FRAME: Dictionary = {
	"sword_atk_h": 1, "sword_atk_v": 2, "sword_atk_thrust": 2,
	"axe_atk_h": 2, "axe_atk_v": 2,
	"spear_atk_thrust": 2, "spear_atk_rapid": 2, "spear_atk_lunge": 2,
	"raged_atk_claw": 2, "raged_atk_cross": 2, "raged_atk_pounce": 2,
}

var dash_cd: float = 0.0
var active_cd: float = 0.0

var _switch_cd: float = 0.0
var _dash_time: float = 0.0
var _dash_total_time: float = DASH_TIME
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _dealt_since_switch: bool = false
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _switch_flash: float = 0.0
var _ghost_t: float = 0.0
var _dash_trail_t: float = 0.0
var _buf_attack_t: float = 0.0
var _buf_dash_t: float = 0.0
var _buf_active_t: float = 0.0

# Golpe em andamento (capturado no início do golpe)
var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0
var _atk_crit_flag: bool = false
var _atk_kb_mult: float = 1.0
var _atk_anim_key: String = ""

var _beast_claws: WeaponData
var _tex_default: Texture2D
var _tex_ult: Texture2D


func _ready() -> void:
	_init_common_nodes(14.0)
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_anim_profile() -> CharacterAnimProfile:
	return AzlanAnimData.build_anim_profile()


func _build_nodes() -> void:
	_tex_default = sprite_default if sprite_default != null else load(SPRITE_DIR + "azlan.png")
	_tex_ult = sprite_ultimate if sprite_ultimate != null else load(SPRITE_DIR + "azlan_raged.png")
	_beast_claws = _build_beast_claws()

	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_populate_rig_animations()
	_rig.step_triggered.connect(_on_step_triggered)

	_bind_rig_aliases()
	_sprite.play("idle_down")
	_rig.sync_frame_anchor()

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
	if combat_enabled:
		AudioManager.play_variant("step", 3, 0.24 if _ult_active else 0.16, 0.10)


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
		_make_claw_move("claw_left", 0.30, 7, 22.0, 13, 1.0),
		_make_claw_move("claw_right", 0.30, 7, 24.0, 13, 1.08),
		_make_claw_move("claw_cross", 0.38, 9, 44.0, 17, 1.48),
		_make_claw_move("claw_pounce", 0.52, 12, 88.0, 24, 2.05),
	]
	AzlanBalance.apply_to_weapon(w, "claws")
	return w


# ─── Configuração e estado específico de Azlan ────────────────────────────────
func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_ult_duration() -> float:
	return ULT_DURATION


func get_dash_cooldown_max() -> float:
	var lvl: int = int(RunData.kit_levels["dash"])
	var kit_mult: float = [1.0, 0.72, 0.58][clampi(lvl - 1, 0, 2)]
	var attr_mult: float = 0.85 if RunData.has_attr_infusion("apex_dex") else 1.0
	var base_cd: float = AzlanBalance.get_f("dash", "cooldown", DASH_COOLDOWN_BASE)
	var per_dex: float = AzlanBalance.get_f("progression", "dex_dash_cd_per_pt", 0.020)
	return base_cd * kit_mult * maxf(0.45, 1.0 - RunData.get_attribute("DEX") * per_dex) * attr_mult


func reduce_skill_cooldowns(sec: float) -> void:
	dash_cd = maxf(0.0, dash_cd - sec)
	active_cd = maxf(0.0, active_cd - sec)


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
	var buf_sec: float = AzlanBalance.get_f("combat", "input_buffer_sec", 0.14)
	if event.is_action_pressed("attack"):
		if not _try_attack():
			_buf_attack_t = buf_sec
	elif event.is_action_pressed("dash"):
		if dash_cd > 0.0 or state == HeroState.DASHING:
			_buf_dash_t = buf_sec
		else:
			_try_dash()
	elif event.is_action_pressed("active_skill"):
		if active_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL:
			_buf_active_t = buf_sec
		else:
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
	if combat_enabled and not input_locked:
		if _buf_dash_t > 0.0 and dash_cd <= 0.0 and state != HeroState.DASHING:
			_buf_dash_t = 0.0
			_try_dash()
		elif _buf_active_t > 0.0 and active_cd <= 0.0 and state != HeroState.DASHING and state != HeroState.SKILL:
			_buf_active_t = 0.0
			_try_active()
	var input_dir: Vector2 = Vector2.ZERO
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	match state:
		HeroState.DASHING:
			is_backpedaling = false
			var dash_p: float = 1.0 - (_dash_time / maxf(_dash_total_time, 0.01))
			var ease_mult: float = lerpf(1.24, 0.72, dash_p * dash_p)
			var dash_spd: float = AzlanBalance.get_f("dash", "speed", DASH_SPEED)
			var dash_vel: Vector2 = _dash_dir * dash_spd * (1.0 + RunData.get_attribute("DEX") * 0.012) * ease_mult
			velocity = dash_vel
			_move_vel = dash_vel * 0.45
			_dash_time -= delta
			if int(RunData.kit_levels.get("dash", 1)) >= 3:
				_dash_trail_t -= delta
				if _dash_trail_t <= 0.0:
					_dash_trail_t = 0.06
					_spawn_dash_flame_patch()
			if _dash_time <= 0.0:
				state = HeroState.IDLE
				if _rig != null:
					_rig.impulse_squash(Vector2(1.08, 0.93))
					_rig.impulse_lean(-_dash_dir.x * 0.08)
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
			velocity = _skill_dir * 540.0
			_move_vel = Vector2.ZERO
			_skill_time -= delta
			if _skill_time <= 0.0:
				state = HeroState.IDLE
				if _rig != null:
					_rig.impulse_squash(Vector2(1.06, 0.95))
		_:
			is_backpedaling = false
			var base_spd: float = AzlanBalance.get_f("movement", "move_speed", move_speed)
			var speed: float = base_spd * RunData.get_move_speed_mult()
			if _ult_active:
				speed *= AzlanBalance.get_f("movement", "ult_move_mult", 1.22)
			if combat_enabled and input_dir.length_squared() > 0.01:
				var aim_dir: Vector2 = Vector2.from_angle(facing_angle)
				if input_dir.normalized().dot(aim_dir) < -0.25:
					is_backpedaling = true
			if _combo.is_attacking():
				var atk_bp: float = AzlanBalance.get_f("movement", "attack_backpedal_mult", 0.30)
				var atk_mv: float = AzlanBalance.get_f("movement", "attack_move_mult", 0.36)
				speed *= atk_bp if is_backpedaling else atk_mv
			elif is_backpedaling:
				speed *= AzlanBalance.get_f("movement", "backpedal_mult", BACKPEDAL_SPEED_MULT)
			var target_vel: Vector2 = input_dir * speed
			var accel_r: float = AzlanBalance.get_f("movement", "accel_rate", 18.0)
			var decel_r: float = AzlanBalance.get_f("movement", "decel_rate", 16.0)
			var rate: float = accel_r if input_dir != Vector2.ZERO else decel_r
			_move_vel = _move_vel.lerp(target_vel, 1.0 - exp(-rate * delta))
			velocity = _move_vel + _impulse
			if not _combo.is_attacking():
				state = HeroState.MOVING if input_dir.length_squared() > 0.01 else HeroState.IDLE
			# Segurar ataque ou buffer encadeia fluidamente assim que a janela de cancelamento abre
			if combat_enabled and not input_locked and (Input.is_action_pressed("attack") or _buf_attack_t > 0.0):
				if not _combo.is_attacking() or _combo.can_cancel():
					if _try_attack():
						_buf_attack_t = 0.0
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


func _tick_timers(delta: float) -> void:
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	_buf_attack_t = maxf(0.0, _buf_attack_t - delta)
	_buf_dash_t = maxf(0.0, _buf_dash_t - delta)
	_buf_active_t = maxf(0.0, _buf_active_t - delta)
	if _ult_active:
		_ult_time -= delta
		if _ult_time <= 0.0:
			_end_ultimate()


# ─── Animação 2.5D + Rig Unificado ────────────────────────────────────────────


func _attack_anim_for_move(prefix: String, move: ComboMove, dir: String) -> String:
	return AzlanAnimData.attack_anim_for_move(prefix, move, dir)


func _skill_anim_for_active(prefix: String, dir: String) -> String:
	return AzlanAnimData.skill_anim_for_active(prefix, dir)


func _move_profile_for_anim(anim_name: String) -> Dictionary:
	return AzlanAnimData.move_profile_for_anim(anim_name)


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
	if _ult_active or combat_enabled:
		queue_redraw()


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
func _try_attack() -> bool:
	if state == HeroState.DASHING or state == HeroState.SKILL or state == HeroState.DEAD:
		return false
	if _ult_active and _beast_claws != null:
		return _combo.request_attack(_beast_claws, RunData.get_attack_speed_mult() * 1.15)
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null:
		return false
	return _combo.request_attack(weapon, RunData.get_attack_speed_mult())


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
	if _rig != null and get_parent() != null and (_atk_crit_flag or _atk_anim_key.begins_with("axe_") or _atk_anim_key.begins_with("sword_atk_thrust") or _atk_anim_key.begins_with("spear_atk_lunge")):
		var glint_pos: Vector2 = global_position + _rig.get_weapon_tip_local(_atk_anim_key, 0, ATTACK_ORIGIN)
		PixelFX.spawn(get_parent(), "parry", glint_pos, {
			"scale": Vector2(0.46, 0.46),
			"speed_scale": 2.4,
			"modulate": Color(1.45, 1.18, 0.55, 0.92) if _atk_crit_flag else Color(1.15, 1.25, 1.38, 0.78),
			"z_index": 7,
		})
	if move.movement_impulse.x != 0.0:
		var imp_scale: float = AzlanBalance.get_f("combat", "combo_impulse_scale", 4.2)
		_impulse = aim_dir * move.movement_impulse.x * imp_scale
	match _move_shape(move):
		"claw_left", "claw_right":
			AudioManager.play_variant("claw_swipe", 2, 0.86, 0.09)
		"claw_cross", "claw_pounce":
			AudioManager.play_variant("claw_swipe", 2, 0.96, 0.07)
		"thrust", "rapid_thrust", "thrust_long":
			AudioManager.play("spear_thrust_%d" % (3 if _move_shape(move) == "thrust_long" else (2 if _move_shape(move) == "rapid_thrust" else 1)), 0.85, 0.05)
		"spin":
			AudioManager.play("axe_swing_3", 0.92, 0.04)
		_:
			if weapon.weapon_type == WeaponData.WeaponType.AXE:
				AudioManager.play("axe_swing_%d" % clampi(index + 1, 1, 3), 0.88, 0.05)
			else:
				AudioManager.play("sword_swing_%d" % clampi(index + 1, 1, 3), 0.80, 0.06)


func _on_move_hit(move: ComboMove, weapon: WeaponData, _index: int) -> void:
	var origin: Vector2 = global_position
	var shape: String = _move_shape(move)
	var targets: Array = []
	var fx_parent: Node = get_parent()
	var fx_pos: Vector2 = global_position + ATTACK_ORIGIN
	var is_claws: bool = weapon == _beast_claws
	var fx_col: Color = weapon.accent_color
	var fx_elem: String = ""
	if not is_claws:
		var inf: Dictionary = RunData.get_infusion(_atk_slot)
		if not inf.is_empty():
			fx_elem = "plasma" if RunData.plasma_active else String(inf.get("element", ""))
			fx_col = fx_col.lerp(RunData.ELEMENT_COLORS.get(fx_elem, fx_col), 0.72)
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
		AudioManager.play("ground_slam", 0.85, 0.05)
		PixelFX.spawn(fx_parent, "ground-slam", fx_pos, {
			"pivot_override": Vector2(144, 164),
			"scale": Vector2(0.88, 0.78),
			"modulate": Color(1.35, 0.65, 0.38, 0.95) if is_claws else Color(1.15, 0.98, 0.82, 0.9),
			"speed_scale": 1.9,
			"z_index": 5,
		})

	var arc_rad: float = _move_arc(move, weapon)
	targets = WeaponHitResolver.resolve_targets_and_fx(get_tree(), fx_parent, origin, fx_pos, _atk_facing, shape, weapon, move, style_tag, _atk_index, fx_col, fx_elem, _atk_crit_flag, arc_rad)

	if targets.is_empty():
		return

	var hit_result: Dictionary = WeaponHitResolver.apply_hits(self, targets, origin, weapon, move, _atk_slot, is_claws, _atk_crit_flag, _atk_kb_mult, _ult_active, ULT_HEAL_PER_HIT, ULT_HEAL_CAP_PER_SWING)
	var any_crit: bool = bool(hit_result["any_crit"])
	var healed: float = float(hit_result["healed"])
	_dealt_since_switch = true
	var is_heavy_hit: bool = (not is_claws and weapon.weapon_type == WeaponData.WeaponType.AXE) or shape in ["claw_cross", "claw_pounce", "thrust_long", "spin"]
	if any_crit:
		AudioManager.play("crit", 0.82, 0.05)
	elif is_heavy_hit:
		AudioManager.play_variant("hit_heavy", 2, 0.82, 0.07)
	else:
		AudioManager.play_variant("hit", 3, 0.78, 0.08)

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
	var wkey: String = "claws" if is_claws else AzlanBalance.weapon_key_for(weapon)
	var hs: float = AzlanBalance.get_move_hitstop(wkey, _atk_index, float(m_cfg.get("hitstop", 0.0)) * AzlanBalance.get_f("combat", "hitstop_scale", 1.0))
	if any_crit:
		hs = maxf(hs, 0.042 * AzlanBalance.get_f("combat", "hitstop_scale", 1.0))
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
	_dash_total_time = AzlanBalance.get_f("dash", "duration", DASH_TIME) * [1.0, 1.2, 1.35][clampi(lvl - 1, 0, 2)]
	_dash_time = _dash_total_time
	_iframes = maxf(_iframes, _dash_time + 0.06)
	dash_cd = get_dash_cooldown_max()
	state = HeroState.DASHING
	AudioManager.play("dash", 0.72)
	EnvUtil.make_dust_burst(get_parent(), global_position, -_dash_dir, Color(0.95, 0.8, 0.55, 0.75), 10)
	PixelFX.spawn(get_parent(), "dash-dust", global_position, {
		"scale": Vector2(0.72, 0.72),
		"modulate": Color(1.0, 0.92, 0.8, 0.78),
		"speed_scale": 1.8,
		"additive": false,
		"z_index": 3,
	})
	_ghost_t = 0.0
	_dash_trail_t = 0.0
	if lvl >= 3:
		_spawn_dash_flame_patch()
	if _rig != null:
		_rig.impulse_squash(Vector2(1.12, 0.89))
		_rig.impulse_lean(_dash_dir.x * 0.12)
		var sm_col := Color(1.0, 0.42, 0.2, 1.0) if _ult_active else Color(1.0, 0.82, 0.5, 1.0)
		_rig.trigger_smear(_dash_dir, 24.0, _dash_total_time, sm_col)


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
	var vul_dur: float = 5.0 if lvl >= 3 else 4.0
	var dmg: float = (16.0 + RunData.get_attribute("DEX") * 2.0 + RunData.get_attribute("FOR") * 0.8) * dmg_mult * RunData.get_forge_damage_mult()
	var targets: Array = Combat.enemies_in_line(get_tree(), global_position, _skill_dir, ACTIVE_LENGTH, width)
	if _ult_active:
		SlashFX.spawn(get_parent(), tip_pos, "claw_cross", facing_angle, deg_to_rad(150.0), 120.0, Color(1.0, 0.35, 0.18))
		SlashFX.spawn(get_parent(), tip_pos, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.28, 0.16))
	else:
		SlashFX.spawn(get_parent(), tip_pos, "active_thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.45, 0.3))
	if lvl >= 3:
		BurstFX.spawn(get_parent(), global_position + _skill_dir * (ACTIVE_LENGTH * 0.55) + Vector2(0, -34), Color(1.0, 0.58, 0.24), 72.0, 12, true, 0.32)
	AudioManager.play("active", 0.8)
	for e in targets:
		e.apply_vulnerable(vul_dur)
		e.take_hit(dmg, {"knockback": _skill_dir * 240.0, "color": Color(1.0, 0.5, 0.4)})
	RunData.active_skill_hits += targets.size()
	if not targets.is_empty():
		_dealt_since_switch = true
		add_shake(4.0)
		kick_camera(_skill_dir * 4.0)


func _spawn_dash_flame_patch() -> void:
	if get_parent() == null:
		return
	PixelFX.spawn(get_parent(), "fire-ring", global_position, {
		"scale": Vector2(0.55, 0.42),
		"modulate": Color(1.35, 0.65, 0.22, 0.9),
		"speed_scale": 1.8,
		"z_index": 2,
	})
	var patch_dmg: float = (10.0 + RunData.get_attribute("DEX") * 1.2) * RunData.get_forge_damage_mult()
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 58.0):
		e.apply_burn(6.0 * RunData.get_elemental_damage_mult(), 2.5)
		e.take_hit(patch_dmg, {"color": Color(1.0, 0.52, 0.18)})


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
	if lvl >= 3:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -24), Color(1.0, 0.85, 0.32), 115.0, 18, true, 0.32)
		var wave_dmg: float = (14.0 + RunData.get_attribute("FOR") * 1.4) * RunData.get_forge_damage_mult()
		for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 115.0):
			var away: Vector2 = (e.global_position - global_position).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
			e.take_hit(wave_dmg, {"crit": true, "knockback": away * 240.0, "color": Color(1.0, 0.86, 0.32)})


# ─── Ultimate: Desafiando a Morte ────────────────────────────────────────────
func _add_ult_charge(amount: float) -> void:
	var gain: float = amount * RunData.get_ult_charge_mult()
	RunData.ultimate_charge = clampf(RunData.ultimate_charge + gain, 0.0, 100.0)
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
	if _rig != null:
		_rig.impulse_squash(Vector2(0.9, 1.08))
		_rig.trigger_white_flash(0.06)
	if state != HeroState.DEAD:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.5, 0.25), 50.0, 10, false, 0.35)
	if _rig != null:
		_rig.set_manual_frame(_anim_prefix() + "idle_" + _facing_dir, 0)
	queue_redraw()
	EventBus.emit_signal("ultimate_deactivated")


func _on_before_die() -> void:
	_cancel_attack()
	if _ult_active:
		_end_ultimate()

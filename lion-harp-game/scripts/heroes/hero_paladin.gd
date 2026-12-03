# scripts/heroes/hero_paladin.gd
# Aldric — Bastião Sagrado (4º herói jogável, Demo HD-2D 1.0, GDD v3.0 §5):
#   Dash     Investida de Escudo — Espaço; avança empurrando inimigos (esmagamento contra parede = dano bônus + stun)
#   Passiva  Aura Retributiva    — Sofrer golpe (inclusive no escudo) carrega a Ultimate e irradia pulsos sagrados
#   Ativa    Julgamento          — Q / RMB; pilar radiante com dano em área + atordoamento + Escudo de Absorção
#   Ultimate Santuário Inviolável — R; invulnerável por 4,0 s criando cúpula protetora que fere e repele inimigos
class_name HeroPaladin
extends HeroBase

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const PALADIN_SHEET_DIR: String = "res://assets/sprites/game2d/paladin/"
const SPRITE_SCALE: float = 0.5

const DASH_SPEED: float = 760.0
const DASH_TIME: float = 0.20
const DASH_COOLDOWNS: Array = [1.40, 1.15, 0.90]
const SWITCH_COOLDOWN: float = 0.20
const ACTIVE_COOLDOWNS: Array = [7.5, 6.0, 4.8]
const ACTIVE_TIME: float = 0.26
const ULT_DURATION: float = 4.0
const AURA_INTERVAL: float = 1.6

var dash_cd: float = 0.0
var active_cd: float = 0.0

var _switch_cd: float = 0.0
var _dash_time: float = 0.0
var _dash_total_time: float = DASH_TIME
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_hit_ids: Dictionary = {}

var _ult_active: bool = false
var _ult_time: float = 0.0
var _ult_tick: float = 0.0
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _aura_t: float = 1.0
var _retaliate_cd: float = 0.0
var _switch_flash: float = 0.0
var _ghost_t: float = 0.0

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0

var _tex_default: Texture2D


func _ready() -> void:
	move_speed = 210.0
	_init_common_nodes(16.0)
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)


func _build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 25.0
	p.shadow_alpha = 0.48
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.walk_bob_amp = 2.0
	p.walk_lean_amp = 0.07
	p.backpedal_bob_amp = 1.6
	p.backpedal_lean_amp = -0.04
	p.idle_breath_amp = 0.013
	p.idle_breath_speed = 2.4
	p.idle_sway_px = 0.65
	p.walk_sway_px = 1.0
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 250.0
	p.spring_damping = 22.0
	p.step_dust_color = Color(0.95, 0.82, 0.42, 0.38)
	p.ghost_color = Color(1.0, 0.88, 0.36, 0.45)
	p.move_profiles = {
		"paladin_attack": {
			"windup_pow": 1.65, "hold_ratio": 0.36,
			"squash_windup": Vector2(1.10, 0.90), "squash_impact": Vector2(1.26, 0.78),
			"recoil_windup": -4.5, "recoil_impact": 11.0, "lean_impact": 0.14,
			"smear_px": 20.0, "smear_dur": 0.085, "shudder": 0.0, "ghosts": 1,
			"hitstop": 0.02, "cam_kick": 3.4, "zoom_punch": 0.015, "impact_dust": 3,
		},
	}
	return p


func _build_nodes() -> void:
	_tex_default = load(SPRITE_DIR + "paladin.png")
	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_rig.add_sheet_set("paladin_", PALADIN_SHEET_DIR, 9.0, 10.5, _tex_default, _tex_default, 4)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("paladin_idle_down")
	_rig.sync_frame_anchor()

	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING:
		return
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, _anim_profile.step_dust_color, 4)


func is_invulnerable() -> bool:
	return super.is_invulnerable() or _ult_active


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_ult_duration() -> float:
	return ULT_DURATION


func get_dash_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var base: float = float(DASH_COOLDOWNS[lv - 1])
	return maxf(0.45, base * maxf(0.55, 1.0 - float(RunData.get_attribute("DEX")) * 0.014))


func get_active_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	return float(ACTIVE_COOLDOWNS[lv - 1])


func reduce_skill_cooldowns(sec: float) -> void:
	dash_cd = maxf(0.0, dash_cd - sec)
	active_cd = maxf(0.0, active_cd - sec)


# Passiva: Aura Retributiva — carrega Ultimate e irradia pulso ao sofrer golpe (mesmo no escudo)
func _on_damage_received(raw_amount: float, _source: String = "") -> void:
	if state == HeroState.DEAD:
		return
	var pas_lv: int = clampi(int(RunData.kit_levels.get("passive", 1)), 1, 3)
	var mult: float = 1.0 if pas_lv == 1 else (1.25 if pas_lv == 2 else 1.55)
	if not _ult_active:
		_add_ult_charge(minf(18.0, maxf(3.0, raw_amount * 0.70)) * mult)
	if _retaliate_cd <= 0.0 and combat_enabled:
		_retaliate_cd = 0.85
		_emit_retribution_pulse(true)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked or state == HeroState.DEAD or not combat_enabled:
		return
	if event.is_action_pressed("dash"):
		_try_dash()
	elif event.is_action_pressed("active_skill"):
		_try_active()
	elif event.is_action_pressed("ultimate"):
		_try_ultimate()
	elif event.is_action_pressed("weapon_slot_1"):
		_try_switch(0)
	elif event.is_action_pressed("weapon_slot_2"):
		_try_switch(1)
	elif event.is_action_pressed("weapon_slot_3"):
		_try_switch(2)
	elif event.is_action_pressed("weapon_next"):
		_try_switch_cycle(1)
	elif event.is_action_pressed("weapon_prev"):
		_try_switch_cycle(-1)


func _physics_process(delta: float) -> void:
	if state == HeroState.DEAD:
		return
	_tick_timers(delta)
	_update_interactable()
	_update_aim()
	_update_camera(delta)

	if input_locked:
		velocity = Vector2.ZERO
		is_backpedaling = false
		_animate(delta)
		return

	if combat_enabled and not _ult_active and Input.is_action_pressed("attack"):
		_try_attack()

	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _dash_time > 0.0:
		velocity = _dash_dir * DASH_SPEED
		is_backpedaling = false
		state = HeroState.DASHING
	elif _skill_time > 0.0:
		velocity = Vector2.ZERO
		is_backpedaling = false
	else:
		var spd: float = move_speed * RunData.get_move_speed_mult() * (1.12 if _ult_active else 1.0)
		is_backpedaling = combat_enabled and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
		if is_backpedaling:
			spd *= BACKPEDAL_SPEED_MULT
		var target_vel: Vector2 = move_in.normalized() * spd if move_in.length() > 0.1 else Vector2.ZERO
		var accel: float = 26.0 if target_vel.length_squared() > 0.0 else 20.0
		_move_vel = _move_vel.lerp(target_vel, 1.0 - exp(-accel * delta))
		_impulse = _impulse.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
		velocity = _move_vel + _impulse
		if state != HeroState.ATTACKING and state != HeroState.SKILL:
			state = HeroState.MOVING if _move_vel.length() > 14.0 else HeroState.IDLE
	move_and_slide()
	if _dash_time > 0.0:
		_process_shield_charge_hits()
	_animate(delta)


func _process(delta: float) -> void:
	if _rig != null and state != HeroState.DEAD:
		_rig.sync_frame_anchor()
	if not combat_enabled or state == HeroState.DEAD:
		return
	var regen: float = RunData.get_regen_per_second()
	if regen > 0.0 and RunData.hp < RunData.max_hp:
		heal(regen * delta, false)


func _tick_timers(delta: float) -> void:
	_iframes = maxf(0.0, _iframes - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	_retaliate_cd = maxf(0.0, _retaliate_cd - delta)

	if _dash_time > 0.0:
		_dash_time -= delta
		if _dash_time <= 0.0:
			state = HeroState.IDLE
	if _skill_time > 0.0:
		_skill_time -= delta
		if _skill_time <= 0.0:
			state = HeroState.IDLE

	if combat_enabled:
		_aura_t -= delta
		if _aura_t <= 0.0:
			_aura_t = AURA_INTERVAL
			_emit_retribution_pulse(false)

	if _ult_active:
		_ult_time -= delta
		_ult_tick -= delta
		if _ult_tick <= 0.0:
			_ult_tick = 0.5
			_pulse_sanctuary()
		if _ult_time <= 0.0:
			_end_ultimate()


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

	var action_active: bool = is_atk or is_skill or dashing
	_rig.check_locomotion_transition(moving, action_active)
	_rig.check_turn_pop(action_active)

	var m_cfg: Dictionary = _anim_profile.move_profiles.get("paladin_attack", {})
	if is_atk:
		_rig.set_action_pose("paladin_attack_" + _facing_dir, _combo.get_move_progress(), _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.05, 0.0, -1)
	elif is_skill:
		_rig.set_action_pose("paladin_attack_" + _facing_dir, 1.0 - _skill_time / ACTIVE_TIME, 0.35, m_cfg, 0.0, 2.5, -1)
	elif dashing:
		_rig.set_manual_frame("paladin_walk_" + _facing_dir, 1, 2.5, _dash_dir.x * 0.18, -1)
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.03
			_rig.spawn_ghost(get_parent(), global_position, Color(1.0, 0.88, 0.36, 0.45), 0.20, -1.0)
	else:
		var loco_anim: String = "paladin_" + (("walkback_" if is_backpedaling else "walk_") if moving else "idle_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.40)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.0, -1)

	var tint := Color.WHITE
	if dashing:
		tint = Color(1.35, 1.25, 0.85, 0.92)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.62)

	var outline_w: float = 0.0
	var outline_col := Color(1.0, 0.86, 0.34, 0.9)
	var rim_col := Color(1.0, 0.86, 0.34, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.8
		outline_col = Color(1.0, 0.92, 0.44, 0.95)
		rim_col = Color(1.0, 0.88, 0.38, 0.36 + 0.16 * sin(pulse_t * 9.0))
	elif get_shield_hp() > 0.0:
		outline_w = 1.2
		outline_col = Color(1.0, 0.88, 0.40, 0.85)
		rim_col = Color(1.0, 0.86, 0.35, 0.24 + 0.10 * sin(pulse_t * 7.0))

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.15 if _ult_active else 1.0)
	if combat_enabled or _ult_active or get_shield_hp() > 0.0:
		queue_redraw()


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
	if get_shield_hp() > 0.0:
		draw_arc(Vector2(0, -14), 28.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.38, 0.55), 2.5)
	if _ult_active:
		draw_circle(Vector2.ZERO, 175.0, Color(1.0, 0.88, 0.38, 0.08))
		draw_arc(Vector2.ZERO, 175.0, 0.0, TAU, 48, Color(1.0, 0.90, 0.45, 0.55), 3.0)


# ─── Combate (Maça Sagrada, Martelo da Aurora e Lança do Bastião) ───────────
func _try_attack() -> void:
	if state == HeroState.DASHING or state == HeroState.SKILL:
		return
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null or weapon.combo_moves.is_empty():
		return
	_combo.request_attack(weapon, RunData.get_attack_speed_mult())


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, _duration: float) -> void:
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_facing = facing_angle
	state = HeroState.ATTACKING
	if move.movement_impulse.length_squared() > 0.0:
		_impulse += Vector2.from_angle(_atk_facing) * move.movement_impulse.x * 2.0
	if weapon.weapon_type == WeaponData.WeaponType.SPEAR:
		AudioManager.play("thrust", 0.5, 0.05)
	else:
		AudioManager.play("swing_heavy", 0.5, 0.05)


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var origin: Vector2 = global_position + ATTACK_ORIGIN
	var base_dmg: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var is_crit: bool = randf() < RunData.get_crit_chance()
	var dmg: float = base_dmg * (1.75 if is_crit else 1.0)
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var col: Color = RunData.ELEMENT_COLORS.get(String(inf.get("element", "")), weapon.accent_color)

	if weapon.weapon_type == WeaponData.WeaponType.SPEAR:
		var targets: Array = Combat.enemies_in_line(get_tree(), global_position, dir, weapon.reach, 30.0)
		for e in targets:
			if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
				continue
			Combat.hit_with_weapon(self, e, dmg, _atk_slot, is_crit, dir * weapon.knockback)
		if world != null:
			var tip: Vector2 = origin + dir * (weapon.reach * 0.72)
			PixelFX.spawn(world, "thrust", tip, {"rotation": dir.angle(), "scale": Vector2(0.85, 0.75), "modulate": col, "z_index": 5})
	elif weapon.weapon_type == WeaponData.WeaponType.HAMMER:
		var slam_pos: Vector2 = global_position + dir * (weapon.reach * 0.68)
		var arc_targets: Array = Combat.enemies_in_arc(get_tree(), global_position, _atk_facing, deg_to_rad(155.0), weapon.reach)
		var splash_targets: Array = Combat.enemies_in_arc(get_tree(), slam_pos, 0.0, TAU, 78.0)
		var hit_map: Dictionary = {}
		for e in arc_targets:
			hit_map[e.get_instance_id()] = e
		for e2 in splash_targets:
			hit_map[e2.get_instance_id()] = e2
		for eid in hit_map:
			var en: Node = hit_map[eid]
			if not Combat.has_line_of_sight(get_tree(), global_position, (en as Node2D).global_position):
				continue
			Combat.hit_with_weapon(self, en, dmg, _atk_slot, is_crit, dir * weapon.knockback)
			if index >= 2 and en.has_method("apply_stun") and not en.dead:
				en.apply_stun(0.45)
		PixelFX.spawn(world, "hammer-smash", slam_pos, {"rotation": _atk_facing, "scale": Vector2(0.95, 0.95), "modulate": col, "z_index": 5})
		BurstFX.spawn(world, slam_pos, col, 72.0, 12, true, 0.30)
		if index >= 2:
			AudioManager.play_at("explosion", slam_pos, 0.72, 0.1)
	else:
		# Maça Sagrada: arco largo + golpe final concede micro-escudo
		var targets_m: Array = Combat.enemies_in_arc(get_tree(), global_position, _atk_facing, deg_to_rad(138.0), weapon.reach)
		for e in targets_m:
			if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
				continue
			Combat.hit_with_weapon(self, e, dmg, _atk_slot, is_crit, dir * weapon.knockback)
		var hit_tip: Vector2 = origin + dir * (weapon.reach * 0.65)
		var fx_name: String = "ground-slam" if index >= 2 else "heavy-cleave"
		PixelFX.spawn(world, fx_name, hit_tip, {"rotation": _atk_facing, "scale": Vector2(0.9, 0.9), "modulate": col, "z_index": 5})
		if index >= 2 and not targets_m.is_empty():
			add_shield(4.0, 45.0, 5.0)


func _on_move_finished(_move: ComboMove) -> void:
	_atk_move = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


# ─── Habilidades do Bastião Sagrado ─────────────────────────────────────────
func _try_dash() -> void:
	if dash_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL:
		return
	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_dir = move_in.normalized() if move_in.length() > 0.1 else Vector2.from_angle(facing_angle)
	_combo.cancel(false)
	_atk_move = null
	_dash_hit_ids.clear()
	_dash_total_time = DASH_TIME
	_dash_time = DASH_TIME
	dash_cd = get_dash_cooldown_max()
	_iframes = maxf(_iframes, DASH_TIME + 0.06)
	state = HeroState.DASHING
	AudioManager.play("shield_block", 0.78, 0.08)
	if get_parent() != null:
		PixelFX.spawn(get_parent(), "dash-dust", global_position, {"rotation": _dash_dir.angle(), "scale": Vector2(0.75, 0.75), "modulate": Color(1.0, 0.88, 0.42), "z_index": 3})


func _process_shield_charge_hits() -> void:
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var base_dmg: float = (14.0 + float(RunData.get_attribute("FOR")) * 1.1 + float(RunData.get_attribute("CON")) * 0.6) * (1.0 + (lv - 1) * 0.25)
	var world: Node = get_parent()
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 52.0):
		var eid: int = e.get_instance_id()
		if _dash_hit_ids.has(eid):
			continue
		_dash_hit_ids[eid] = true
		var en := e as Node2D
		var ahead: Vector2 = en.global_position + _dash_dir * 42.0
		var wall_crush: bool = world != null and world.has_method("is_point_blocked") and bool(world.is_point_blocked(ahead))
		var total_dmg: float = base_dmg + (14.0 + lv * 4.0 if wall_crush else 0.0)
		var dealt: float = e.take_hit(total_dmg, {"crit": wall_crush, "knockback": _dash_dir * 320.0})
		if dealt > 0.0 and RunData.has_method("record_damage"):
			RunData.record_damage("Investida de Escudo", dealt)
		if wall_crush and e.has_method("apply_stun") and not e.dead:
			e.apply_stun(1.0)
			if not _ult_active:
				_add_ult_charge(12.0)
			PixelFX.spawn(world, "ground-slam", en.global_position, {"scale": Vector2(0.9, 0.9), "modulate": Color(1.0, 0.86, 0.34), "z_index": 5})
			BurstFX.spawn(world, en.global_position, Color(1.0, 0.86, 0.34), 68.0, 12, true, 0.30)
			AudioManager.play_at("explosion", en.global_position, 0.72, 0.06)


func _try_active() -> void:
	if active_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL:
		return
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	_combo.cancel(true)
	_atk_move = null
	_skill_dir = Vector2.from_angle(facing_angle)
	_skill_time = ACTIVE_TIME
	active_cd = get_active_cooldown_max()
	state = HeroState.SKILL

	var world: Node = get_parent()
	var center: Vector2 = global_position + _skill_dir * 68.0
	var radius: float = 138.0 + (lv - 1) * 14.0
	var dmg: float = (24.0 + float(RunData.get_attribute("FOR")) * 1.4 + float(RunData.get_attribute("WIS")) * 1.2) * (1.0 + (lv - 1) * 0.28)
	var shield_amt: float = 22.0 + float(RunData.get_attribute("CON")) * 1.3 + float(lv - 1) * 8.0
	add_shield(shield_amt, 52.0, 7.5)
	heal(8.0 + float(lv) * 4.0, true)

	for e in Combat.enemies_in_arc(get_tree(), center, 0.0, TAU, radius):
		if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
			continue
		var dealt: float = e.take_hit(dmg, {"crit": lv >= 2, "knockback": (_skill_dir * 180.0)})
		if dealt > 0.0:
			RunData.active_skill_hits += 1
			if RunData.has_method("record_damage"):
				RunData.record_damage("Julgamento", dealt)
		if e.has_method("apply_stun") and not e.dead:
			e.apply_stun(0.85 + float(lv - 1) * 0.2)
	if world != null:
		PixelFX.spawn(world, "magic-circle-cast", center, {"scale": Vector2(1.1, 1.1), "modulate": Color(1.0, 0.88, 0.36), "z_index": 4})
		PixelFX.spawn(world, "ground-slam", center, {"scale": Vector2(1.0, 1.0), "modulate": Color(1.0, 0.78, 0.28), "z_index": 5})
		BurstFX.spawn(world, center, Color(1.0, 0.84, 0.34), radius, 18, true, 0.42)
	AudioManager.play_at("explosion", center, 0.78, 0.05)
	AudioManager.play_at("shield_block", global_position, 0.72, 0.04)


func _emit_retribution_pulse(strong: bool) -> void:
	var world: Node = get_parent()
	if world == null or not combat_enabled:
		return
	var pas_lv: int = clampi(int(RunData.kit_levels.get("passive", 1)), 1, 3)
	var rad: float = 128.0 + float(pas_lv - 1) * 18.0 + (22.0 if strong else 0.0)
	var dmg: float = (4.5 + float(pas_lv) * 2.5 + float(RunData.get_attribute("CON")) * 0.45) * (1.8 if strong else 1.0)
	var hit_any: bool = false
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, rad):
		if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
			continue
		var push_d: Vector2 = ((e as Node2D).global_position - global_position).normalized()
		var dealt: float = e.take_hit(dmg, {"crit": strong, "knockback": push_d * (140.0 if strong else 65.0)})
		if dealt > 0.0 and RunData.has_method("record_damage"):
			RunData.record_damage("Aura Retributiva", dealt)
		hit_any = true
	if hit_any or strong:
		PixelFX.spawn(world, "heal-aoe", global_position, {"scale": Vector2(0.85, 0.85), "modulate": Color(1.0, 0.88, 0.42), "z_index": 4})


func _add_ult_charge(amount: float) -> void:
	if _ult_active:
		return
	RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + amount * RunData.get_ult_charge_mult())
	EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)


func _try_ultimate() -> void:
	if _ult_active or RunData.ultimate_charge < 100.0:
		return
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	_combo.cancel(true)
	_atk_move = null
	_ult_active = true
	_ult_time = ULT_DURATION
	_ult_tick = 0.05
	_iframes = maxf(_iframes, ULT_DURATION)
	add_shield(30.0, 60.0, ULT_DURATION + 3.0)
	EventBus.ultimate_activated.emit()
	AudioManager.play("ultimate", 0.92, 0.04)
	if get_parent() != null:
		PixelFX.spawn(get_parent(), "magic-circle-cast", global_position, {"scale": Vector2(1.25, 1.25), "modulate": Color(1.0, 0.90, 0.44), "z_index": 4})


func _pulse_sanctuary() -> void:
	var world: Node = get_parent()
	if world == null:
		return
	heal(2.5, false)
	add_shield(6.0, 60.0, 4.0)
	var dmg: float = 12.0 + float(RunData.get_attribute("FOR")) * 0.9 + float(RunData.get_attribute("WIS")) * 0.9
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 175.0):
		if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
			continue
		var push_d: Vector2 = ((e as Node2D).global_position - global_position).normalized()
		var dealt: float = e.take_hit(dmg, {"crit": false, "knockback": push_d * 185.0})
		if dealt > 0.0 and RunData.has_method("record_damage"):
			RunData.record_damage("Santuário Inviolável", dealt)
	PixelFX.spawn(world, "heal-aoe", global_position, {"scale": Vector2(1.05, 1.05), "modulate": Color(1.0, 0.90, 0.42), "z_index": 4})


func _end_ultimate() -> void:
	_ult_active = false
	_ult_time = 0.0
	EventBus.ultimate_deactivated.emit()


func _try_switch(slot: int) -> void:
	if _switch_cd > 0.0:
		return
	if RunData.switch_weapon(slot):
		_switch_cd = SWITCH_COOLDOWN


func _try_switch_cycle(direction: int) -> void:
	if _switch_cd > 0.0:
		return
	if RunData.cycle_weapon(direction):
		_switch_cd = SWITCH_COOLDOWN


func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	if not combat_enabled:
		return
	_combo.cancel(true)
	_atk_move = null
	_switch_flash = 0.25
	AudioManager.play("switch", 0.5, 0.08)


func _on_before_die() -> void:
	_combo.cancel(true)
	_atk_move = null
	_ult_active = false

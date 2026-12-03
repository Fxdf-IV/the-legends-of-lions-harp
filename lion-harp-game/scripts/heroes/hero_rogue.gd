# scripts/heroes/hero_rogue.gd
# Kael — Assassino de Sombras (3º herói jogável, GDD v3.0 §5):
#   Dash     Passo de Sombra   — Espaço; dash longo com 2 cargas (3 no Nv 3), atravessa inimigos
#   Passiva  Oportunista       — Crítico garantido pelas costas, contra HP cheio ou saindo de Stealth
#   Ativa    Bomba de Fumaça   — Q / RMB; dano em área + lentidão/vulnerabilidade + Stealth (invisibilidade)
#   Ultimate X-Strike          — R; inalvejável por 1,6 s executando 4 cortes cruzados em X de alto dano
class_name HeroRogue
extends HeroBase

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const ROGUE_SHEET_DIR: String = "res://assets/sprites/game2d/rogue/"
const SPRITE_SCALE: float = 0.5

const DASH_SPEED: float = 900.0
const DASH_TIME: float = 0.16
const DASH_COOLDOWNS: Array = [1.05, 0.85, 0.70]
const SWITCH_COOLDOWN: float = 0.18
const ACTIVE_COOLDOWNS: Array = [6.5, 5.2, 4.0]
const ACTIVE_TIME: float = 0.22
const ULT_DURATION: float = 1.6
const ULT_CHARGE_PER_CRIT: float = 4.5
const ULT_CHARGE_PER_KILL: float = 2.0

var dash_cd: float = 0.0
var dash_charges: int = 2
var active_cd: float = 0.0
var stealth_time: float = 0.0

var _switch_cd: float = 0.0
var _dash_time: float = 0.0
var _dash_total_time: float = DASH_TIME
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _ult_slash_step: int = 0
var _ult_slash_t: float = 0.0
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _switch_flash: float = 0.0
var _ghost_t: float = 0.0

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0

var _tex_default: Texture2D


func _ready() -> void:
	move_speed = 255.0
	_init_common_nodes(13.0)
	_build_nodes()
	dash_charges = get_max_dash_charges()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 21.0
	p.shadow_alpha = 0.45
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.walk_bob_amp = 2.6
	p.walk_lean_amp = 0.11
	p.backpedal_bob_amp = 2.1
	p.backpedal_lean_amp = -0.05
	p.idle_breath_amp = 0.016
	p.idle_breath_speed = 3.2
	p.idle_sway_px = 0.85
	p.walk_sway_px = 1.2
	p.turn_hysteresis = 0.12
	p.spring_stiffness = 290.0
	p.spring_damping = 21.0
	p.step_dust_color = Color(0.75, 0.35, 0.42, 0.36)
	p.ghost_color = Color(0.55, 0.95, 0.72, 0.45)
	p.move_profiles = {
		"rogue_attack": {
			"windup_pow": 1.35, "hold_ratio": 0.28,
			"squash_windup": Vector2(1.08, 0.93), "squash_impact": Vector2(1.22, 0.82),
			"recoil_windup": -3.0, "recoil_impact": 8.0, "lean_impact": 0.12,
			"smear_px": 18.0, "smear_dur": 0.075, "shudder": 0.0, "ghosts": 1,
			"hitstop": 0.0, "cam_kick": 2.2, "zoom_punch": 0.0, "impact_dust": 0,
		},
	}
	return p


func _build_nodes() -> void:
	_tex_default = load(SPRITE_DIR + "rogue.png")
	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_rig.add_sheet_set("rogue_", ROGUE_SHEET_DIR, 12.0, 13.0, _tex_default, _tex_default, 4)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("rogue_idle_down")
	_rig.sync_frame_anchor()

	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING or is_stealthed():
		return
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, _anim_profile.step_dust_color, 3)


func get_max_dash_charges() -> int:
	return 3 if int(RunData.kit_levels.get("dash", 1)) >= 3 else 2


func is_stealthed() -> bool:
	return stealth_time > 0.0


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
	return maxf(0.32, base * maxf(0.55, 1.0 - float(RunData.get_attribute("DEX")) * 0.015))


func get_active_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	return float(ACTIVE_COOLDOWNS[lv - 1])


func reduce_skill_cooldowns(sec: float) -> void:
	dash_cd = maxf(0.0, dash_cd - sec)
	active_cd = maxf(0.0, active_cd - sec)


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
		var spd: float = move_speed * RunData.get_move_speed_mult() * (1.22 if is_stealthed() else 1.0)
		is_backpedaling = combat_enabled and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
		if is_backpedaling:
			spd *= BACKPEDAL_SPEED_MULT
		var target_vel: Vector2 = move_in.normalized() * spd if move_in.length() > 0.1 else Vector2.ZERO
		var accel: float = 30.0 if target_vel.length_squared() > 0.0 else 22.0
		_move_vel = _move_vel.lerp(target_vel, 1.0 - exp(-accel * delta))
		_impulse = _impulse.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
		velocity = _move_vel + _impulse
		if state != HeroState.ATTACKING and state != HeroState.SKILL:
			state = HeroState.MOVING if _move_vel.length() > 14.0 else HeroState.IDLE
	move_and_slide()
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
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	stealth_time = maxf(0.0, stealth_time - delta)

	# Recarga de cargas do Passo de Sombra
	var max_c: int = get_max_dash_charges()
	if dash_charges < max_c:
		dash_cd -= delta
		if dash_cd <= 0.0:
			dash_charges += 1
			dash_cd = get_dash_cooldown_max() if dash_charges < max_c else 0.0
	else:
		dash_cd = 0.0

	if _dash_time > 0.0:
		_dash_time -= delta
		if _dash_time <= 0.0:
			state = HeroState.IDLE
	if _skill_time > 0.0:
		_skill_time -= delta
		if _skill_time <= 0.0:
			state = HeroState.IDLE
	if _ult_active:
		_ult_time -= delta
		_ult_slash_t -= delta
		if _ult_slash_t <= 0.0 and _ult_slash_step < 4:
			_ult_slash_t = 0.34
			_execute_x_strike_wave(_ult_slash_step)
			_ult_slash_step += 1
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

	var m_cfg: Dictionary = _anim_profile.move_profiles.get("rogue_attack", {})
	if is_atk:
		_rig.set_action_pose("rogue_attack_" + _facing_dir, _combo.get_move_progress(), _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.05, 0.0, -1)
	elif is_skill:
		_rig.set_action_pose("rogue_attack_" + _facing_dir, 1.0 - _skill_time / ACTIVE_TIME, 0.3, m_cfg, 0.0, 2.0, -1)
	elif dashing:
		_rig.set_manual_frame("rogue_walk_" + _facing_dir, 1, 2.0, _dash_dir.x * 0.2, -1)
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.025
			_rig.spawn_ghost(get_parent(), global_position, Color(0.45, 0.92, 0.72, 0.45), 0.18, -1.0)
	else:
		var loco_anim: String = "rogue_" + (("walkback_" if is_backpedaling else "walk_") if moving else "idle_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.45)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.25 if is_stealthed() else 1.0, -1)

	var tint := Color.WHITE
	if is_stealthed():
		tint = Color(0.68, 0.92, 0.85, 0.48)
	elif dashing:
		tint = Color(1.3, 1.5, 1.4, 0.82)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)

	var outline_w: float = 0.0
	var outline_col := Color(0.45, 0.95, 0.72, 0.9)
	var rim_col := Color(0.45, 0.95, 0.72, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.6
		outline_col = Color(1.0, 0.35, 0.45, 0.95)
		rim_col = Color(1.0, 0.38, 0.48, 0.35 + 0.15 * sin(pulse_t * 11.0))
	elif is_stealthed():
		outline_w = 1.2
		outline_col = Color(0.45, 0.96, 0.74, 0.85)
		rim_col = Color(0.45, 0.96, 0.74, 0.30 + 0.12 * sin(pulse_t * 9.0))

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.3 if _ult_active else 1.0)
	if combat_enabled or _ult_active or is_stealthed():
		queue_redraw()


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
	if is_stealthed():
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(0.45, 0.95, 0.72, 0.45), 2.2)


# ─── Combate (Adagas + Arco + Besta + Oportunista) ──────────────────────────
func _try_attack() -> void:
	if state == HeroState.DASHING or state == HeroState.SKILL or _ult_active:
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
		_impulse += Vector2.from_angle(_atk_facing) * move.movement_impulse.x * 2.2
	AudioManager.play("swing", 0.4, 0.2)


func _is_opportunist_crit(enemy: Node, was_stealthed: bool) -> bool:
	if was_stealthed:
		return true
	if enemy == null or not is_instance_valid(enemy):
		return false
	var hp_now: float = float(enemy.get("hp"))
	var hp_max: float = maxf(1.0, float(enemy.get("max_hp")))
	if hp_now >= hp_max * 0.95:
		return true
	var e_fv: Variant = enemy.get("_facing_vec")
	if e_fv is Vector2:
		var from_e: Vector2 = (global_position - (enemy as Node2D).global_position).normalized()
		if from_e.dot((e_fv as Vector2).normalized()) < -0.35:
			return true
	return false


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var was_stealth: bool = is_stealthed()
	if was_stealth:
		stealth_time = 0.0

	var pas_lv: int = clampi(int(RunData.kit_levels.get("passive", 1)), 1, 3)
	var opp_mult: float = 1.0 if pas_lv == 1 else (1.25 if pas_lv == 2 else 1.45)
	var base_dmg: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var base_crit: bool = randf() < (RunData.get_crit_chance() + 0.05)
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var origin: Vector2 = global_position + ATTACK_ORIGIN
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var col: Color = RunData.ELEMENT_COLORS.get(String(inf.get("element", "")), weapon.accent_color)

	if weapon.weapon_type == WeaponData.WeaponType.DAGGER:
		var targets: Array = Combat.enemies_in_arc(get_tree(), global_position, _atk_facing, deg_to_rad(115.0), weapon.reach)
		SlashFX.spawn(world, origin + dir * 32.0, "swing_horizontal" if index % 2 == 0 else "swing_vertical", _atk_facing, deg_to_rad(115.0), weapon.reach, col)
		var any_crit := false
		for e in targets:
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var opp: bool = _is_opportunist_crit(e, was_stealth)
			var is_crit: bool = base_crit or opp
			var mult: float = (2.0 if is_crit else 1.0) * (opp_mult if opp else 1.0)
			if is_crit:
				any_crit = true
			var away: Vector2 = ((e as Node2D).global_position - global_position).normalized()
			Combat.hit_with_weapon(self, e, base_dmg * mult, _atk_slot, is_crit, away * weapon.knockback)
		if any_crit:
			_add_ult_charge(ULT_CHARGE_PER_CRIT * (1.8 if pas_lv >= 3 else 1.0))
		if not targets.is_empty():
			AudioManager.play_at("crit" if any_crit else "hit", global_position, 0.55, 0.14)
	else:
		var is_xbow: bool = weapon.weapon_type == WeaponData.WeaponType.CROSSBOW
		var is_crit_r: bool = base_crit or was_stealth
		var mult_r: float = (2.0 if is_crit_r else 1.0) * (opp_mult if was_stealth else 1.0)
		var count: int = 3 if (not is_xbow and index == 2) else 1
		for i in range(count):
			var off_a: float = (float(i) - float(count - 1) * 0.5) * 0.16
			HeroProjectile.spawn(world, origin + dir * 22.0, dir.rotated(off_a), 760.0 if is_xbow else 650.0, base_dmg * mult_r * (0.75 if count > 1 else 1.0), _atk_slot, self, {
				"crit": is_crit_r, "pierce": 2 if is_xbow else 0, "color": col, "knockback": weapon.knockback, "radius": 8.0, "life": 1.1,
			})
		if is_crit_r:
			_add_ult_charge(ULT_CHARGE_PER_CRIT)
		AudioManager.play_at("thrust" if is_xbow else "swing", origin, 0.45, 0.15)


func _on_move_finished() -> void:
	_atk_move = null
	_atk_weapon = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


func _cancel_attack() -> void:
	_combo.cancel(false)
	_atk_move = null
	_atk_weapon = null


# ─── Habilidades ─────────────────────────────────────────────────────────────
func _try_dash() -> void:
	if dash_charges <= 0 or state == HeroState.DASHING or state == HeroState.DEAD:
		return
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(facing_angle)
	_cancel_attack()
	dash_charges -= 1
	if dash_cd <= 0.0:
		dash_cd = get_dash_cooldown_max()
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	_dash_dir = dir.normalized()
	_dash_total_time = DASH_TIME * (1.2 if lv >= 2 else 1.0)
	_dash_time = _dash_total_time
	_iframes = maxf(_iframes, _dash_total_time + 0.06)
	state = HeroState.DASHING
	AudioManager.play("dash", 0.72, 0.1)
	if get_parent() != null:
		PixelFX.spawn(get_parent(), "dash-dust", global_position, {"scale": Vector2(0.7, 0.7), "modulate": Color(0.55, 0.95, 0.75, 0.75), "speed_scale": 1.9, "z_index": 3})


func _try_active() -> void:
	if active_cd > 0.0 or state == HeroState.DASHING or state == HeroState.DEAD:
		return
	_cancel_attack()
	state = HeroState.SKILL
	_skill_time = ACTIVE_TIME
	_skill_dir = Vector2.from_angle(facing_angle)
	active_cd = get_active_cooldown_max()

	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	stealth_time = 2.5 if lv < 2 else (3.2 if lv == 2 else 3.8)
	var radius: float = 155.0 if lv < 3 else 195.0
	var dmg: float = (20.0 + float(RunData.get_attribute("DEX")) * 2.2) * RunData.get_forge_damage_mult() * (1.3 if lv >= 2 else 1.0)
	if get_parent() != null:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -18), Color(0.45, 0.88, 0.68), radius, 22, true, 0.48)
	AudioManager.play_at("explosion", global_position, 0.65, 0.15)

	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if (e as Node2D).global_position.distance_to(global_position) <= radius + float(e.get("radius")):
			var dealt: float = e.take_hit(dmg, {"color": Color(0.55, 0.95, 0.75)})
			RunData.record_damage("Bomba de Fumaça", dealt)
			RunData.active_skill_hits += 1
			if e.has_method("apply_chill"):
				e.apply_chill(0.45, 3.0)
			if e.has_method("apply_vulnerable"):
				e.apply_vulnerable(3.5)
	EventBus.emit_signal("hint_requested", "BOMBA DE FUMAÇA! Furtivo por %.1f s (próximo golpe = Crítico Oportunista)." % stealth_time, 2.5)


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
	_cancel_attack()
	_switch_flash = 0.18
	AudioManager.play("switch", 0.5, 0.08)


func _add_ult_charge(amount: float) -> void:
	if _ult_active:
		return
	RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + amount * RunData.get_ult_charge_mult())
	EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)


func _on_enemy_killed(_enemy: Node) -> void:
	_add_ult_charge(ULT_CHARGE_PER_KILL)


func _try_ultimate() -> void:
	if _ult_active or RunData.ultimate_charge < 100.0:
		return
	_cancel_attack()
	_ult_active = true
	_ult_time = ULT_DURATION
	_ult_slash_step = 0
	_ult_slash_t = 0.04
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	AudioManager.play("ultimate", 0.95, 0.0)
	add_shake(8.0)
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "X-STRIKE! Inalvejável desferindo cortes cruzados em área!", 2.5)


func _execute_x_strike_wave(step_idx: int) -> void:
	var world: Node = get_parent()
	if world == null:
		return
	var ang: float = facing_angle + (PI * 0.25 if step_idx % 2 == 0 else -PI * 0.25)
	var dmg: float = (34.0 + float(RunData.get_attribute("DEX")) * 2.8 + float(RunData.get_attribute("FOR")) * 1.4) * RunData.get_forge_damage_mult()
	SlashFX.spawn(world, global_position + ATTACK_ORIGIN, "swing_horizontal", ang, deg_to_rad(180.0), 195.0, Color(1.0, 0.38, 0.48))
	BurstFX.spawn(world, global_position + Vector2(0, -24), Color(1.0, 0.42, 0.52), 185.0, 14, true, 0.28)
	AudioManager.play_at("crit", global_position, 0.65, 0.14)
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 210.0):
		var dealt: float = e.take_hit(dmg, {"crit": true, "color": Color(1.0, 0.45, 0.55)})
		RunData.record_damage("X-Strike", dealt)


func _end_ultimate() -> void:
	_ult_active = false


func _on_before_die() -> void:
	_cancel_attack()
	_ult_active = false

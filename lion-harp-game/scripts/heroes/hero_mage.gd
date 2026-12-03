# scripts/heroes/hero_mage.gd
# Lyra — Arcanista (2º herói jogável, GDD v3.0 §5):
#   Dash     Blink Arcano       — Espaço; teleporte instantâneo seguro com i-frames (escala com INT)
#   Passiva  Fluxo Arcano       — magias geram Acúmulos de Mana; ao atingir o teto, a próxima Ativa dobra poder/raio
#   Ativa    Onda de Choque     — Q / botão direito; explosão circular com repulsão (WIS/INT) + Vulnerabilidade
#   Ultimate Chuva de Meteoros  — R; por 5 s faz chover meteoros em área que deixam chamas no solo
class_name HeroMage
extends HeroBase

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const MAGE_SHEET_DIR: String = "res://assets/sprites/game2d/mage/"
const SPRITE_SCALE: float = 0.5

const BLINK_BASE_DIST: float = 225.0
const BLINK_COOLDOWNS: Array = [1.1, 0.85, 0.65]
const BLINK_IFRAMES: float = 0.28
const SWITCH_COOLDOWN: float = 0.2
const ACTIVE_COOLDOWNS: Array = [5.5, 4.2, 3.2]
const ACTIVE_TIME: float = 0.24
const ULT_DURATION: float = 5.0
const ULT_METEOR_INTERVAL: float = 0.48
const ULT_CHARGE_PER_STACK: float = 4.0
const ULT_CHARGE_PER_KILL: float = 2.0

var dash_cd: float = 0.0
var active_cd: float = 0.0
var mana_stacks: int = 0

var _switch_cd: float = 0.0
var _ult_active: bool = false
var _ult_time: float = 0.0
var _meteor_t: float = 0.0
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _switch_flash: float = 0.0
var _blink_flash: float = 0.0

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0

var _tex_default: Texture2D


func _ready() -> void:
	move_speed = 240.0
	_init_common_nodes(14.0)
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 22.0
	p.shadow_alpha = 0.48
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.walk_bob_amp = 2.4
	p.walk_lean_amp = 0.07
	p.backpedal_bob_amp = 2.0
	p.backpedal_lean_amp = -0.04
	p.idle_breath_amp = 0.018
	p.idle_breath_speed = 2.8
	p.idle_sway_px = 0.9
	p.walk_sway_px = 1.15
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 260.0
	p.spring_damping = 21.0
	p.step_dust_color = Color(0.55, 0.85, 1.0, 0.36)
	p.ghost_color = Color(0.45, 0.88, 1.0, 0.45)
	p.move_profiles = {
		"mage_attack": {
			"windup_pow": 1.45, "hold_ratio": 0.30,
			"squash_windup": Vector2(0.94, 1.07), "squash_impact": Vector2(1.16, 0.86),
			"recoil_windup": -3.5, "recoil_impact": -6.0, "lean_impact": -0.08,
			"smear_px": 14.0, "smear_dur": 0.08, "shudder": 0.0, "ghosts": 0,
			"hitstop": 0.0, "cam_kick": 1.8, "zoom_punch": 0.0, "impact_dust": 0,
		},
	}
	return p


func _build_nodes() -> void:
	_tex_default = load(SPRITE_DIR + "mage.png")
	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_rig.add_sheet_set("mage_", MAGE_SHEET_DIR, 10.5, 11.0, _tex_default, _tex_default, 4)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("mage_idle_down")
	_rig.sync_frame_anchor()

	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING:
		return
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, _anim_profile.step_dust_color, 3)


func get_mana_stack_cap() -> int:
	return 4 if int(RunData.kit_levels.get("passive", 1)) >= 2 else 5


func is_arcane_flow_ready() -> bool:
	return mana_stacks >= get_mana_stack_cap()


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_ult_duration() -> float:
	return ULT_DURATION


func get_dash_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var base: float = float(BLINK_COOLDOWNS[lv - 1])
	return maxf(0.32, base * maxf(0.55, 1.0 - float(RunData.get_attribute("INT")) * 0.018))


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

	if combat_enabled and Input.is_action_pressed("attack"):
		_try_attack()

	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _skill_time > 0.0:
		velocity = Vector2.ZERO
		is_backpedaling = false
	else:
		var spd: float = move_speed * RunData.get_move_speed_mult()
		is_backpedaling = combat_enabled and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
		if is_backpedaling:
			spd *= BACKPEDAL_SPEED_MULT
		var target_vel: Vector2 = move_in.normalized() * spd if move_in.length() > 0.1 else Vector2.ZERO
		var accel: float = 28.0 if target_vel.length_squared() > 0.0 else 20.0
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
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	_blink_flash = maxf(0.0, _blink_flash - delta)
	if _skill_time > 0.0:
		_skill_time -= delta
		if _skill_time <= 0.0:
			state = HeroState.IDLE
	if _ult_active:
		_ult_time -= delta
		_meteor_t -= delta
		if _meteor_t <= 0.0:
			_meteor_t = ULT_METEOR_INTERVAL
			_spawn_meteor_strike()
		if _ult_time <= 0.0:
			_end_ultimate()


func _animate(delta: float) -> void:
	if state == HeroState.DEAD or _rig == null:
		return
	var is_atk: bool = _atk_move != null
	var is_skill: bool = state == HeroState.SKILL
	var moving: bool = state == HeroState.MOVING

	if is_atk:
		_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	elif is_skill:
		_update_direction_25d(_skill_dir, true, true)
	elif combat_enabled:
		_update_direction_25d(Vector2.from_angle(facing_angle), true, false)
	elif moving:
		_update_direction_25d(velocity, false, false)

	var action_active: bool = is_atk or is_skill
	_rig.check_locomotion_transition(moving, action_active)
	_rig.check_turn_pop(action_active)

	var m_cfg: Dictionary = _anim_profile.move_profiles.get("mage_attack", {})
	if is_atk:
		_rig.set_action_pose("mage_attack_" + _facing_dir, _combo.get_move_progress(), _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.04, 0.0, -1)
	elif is_skill:
		_rig.set_action_pose("mage_attack_" + _facing_dir, 1.0 - _skill_time / ACTIVE_TIME, 0.3, m_cfg, 0.0, 2.0, -1)
	else:
		var loco_anim: String = "mage_" + (("walkback_" if is_backpedaling else "walk_") if moving else "idle_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.45)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.15 if _ult_active else 1.0, -1)

	var tint := Color.WHITE
	if _blink_flash > 0.0:
		tint = Color(0.7, 1.35, 1.6, 0.9)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)

	var outline_w: float = 0.0
	var outline_col := Color(0.45, 0.88, 1.0, 0.9)
	var rim_col := Color(0.45, 0.85, 1.0, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.5
		outline_col = Color(1.0, 0.48, 0.22, 0.95)
		rim_col = Color(1.0, 0.52, 0.24, 0.35 + 0.14 * sin(pulse_t * 10.0))
	elif combat_enabled and is_arcane_flow_ready():
		outline_w = 1.35
		outline_col = Color(0.45, 0.92, 1.0, 0.92)
		rim_col = Color(0.45, 0.92, 1.0, 0.35 + 0.15 * sin(pulse_t * 9.0))
	elif _switch_flash > 0.0:
		outline_w = 1.3
		outline_col = Color(0.7, 0.95, 1.0, 0.9)
		rim_col = Color(0.6, 0.9, 1.0, 0.45)

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.3 if _ult_active else 1.0)
	if combat_enabled or _ult_active:
		queue_redraw()


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
	if _ult_active:
		draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, Color(1.0, 0.52, 0.22, 0.55), 3.0)
	elif combat_enabled and is_arcane_flow_ready():
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(0.45, 0.92, 1.0, 0.42), 2.2)


# ─── Conjuração / Combo ──────────────────────────────────────────────────────
func _try_attack() -> void:
	if state == HeroState.SKILL:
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
	if _rig != null:
		_rig.impulse_recoil(-Vector2.from_angle(_atk_facing) * 3.5)
	AudioManager.play("swing", 0.35, 0.16)


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var damage: float = Combat.base_weapon_damage(weapon, move.damage_multiplier) * RunData.get_elemental_damage_mult() * 0.78
	var is_crit: bool = randf() < RunData.get_crit_chance()
	if is_crit:
		damage *= 2.0
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var origin: Vector2 = global_position + ATTACK_ORIGIN + dir * 24.0
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var col: Color = RunData.ELEMENT_COLORS.get(String(inf.get("element", "")), weapon.accent_color)

	match weapon.weapon_type:
		WeaponData.WeaponType.TOME:
			HeroProjectile.spawn(world, origin, dir, 460.0, damage, _atk_slot, self, {
				"crit": is_crit, "aoe_radius": 78.0 if index < 2 else 108.0, "color": col, "knockback": weapon.knockback, "radius": 12.0, "life": 1.0,
			})
		WeaponData.WeaponType.ORB:
			var count: int = 2 if index == 1 else (3 if index == 2 else 1)
			var spread: float = 0.22
			for i in range(count):
				var off_ang: float = (float(i) - float(count - 1) * 0.5) * spread
				HeroProjectile.spawn(world, origin, dir.rotated(off_ang), 620.0, damage * (0.75 if count > 1 else 1.0), _atk_slot, self, {
					"crit": is_crit, "pierce": 1 if index == 2 else 0, "color": col, "knockback": weapon.knockback, "radius": 9.0, "life": 0.95,
				})
		_:
			var count_s: int = 1 if index == 0 else (2 if index == 1 else 3)
			var spread_s: float = 0.18
			for i in range(count_s):
				var off_ang_s: float = (float(i) - float(count_s - 1) * 0.5) * spread_s
				HeroProjectile.spawn(world, origin, dir.rotated(off_ang_s), 560.0, damage * (0.85 if count_s > 1 else 1.0), _atk_slot, self, {
					"crit": is_crit, "pierce": 1, "color": col, "knockback": weapon.knockback, "radius": 10.0, "life": 0.9,
				})

	_gain_mana_stack()
	AudioManager.play_at("zap" if weapon.weapon_type == WeaponData.WeaponType.ORB else "fire", origin, 0.35, 0.15)


func _gain_mana_stack() -> void:
	var cap: int = get_mana_stack_cap()
	var gain: int = 2 if (float(RunData.get_attribute("CHA")) > 0 and randf() < float(RunData.get_attribute("CHA")) * 0.04) else 1
	var prev: int = mana_stacks
	mana_stacks = mini(cap, mana_stacks + gain)
	if mana_stacks > prev:
		_add_ult_charge(ULT_CHARGE_PER_STACK)
		if mana_stacks >= cap and prev < cap:
			EventBus.emit_signal("hint_requested", "Fluxo Arcano carregado! Sua próxima Onda de Choque [Q] tem poder dobrado.", 3.0)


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
	if dash_cd > 0.0:
		return
	_cancel_attack()
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var blink_dir: Vector2 = move_in.normalized() if move_in.length() > 0.1 else Vector2.from_angle(facing_angle)
	var max_dist: float = (BLINK_BASE_DIST + float(RunData.get_attribute("INT")) * 4.0) * (1.2 if lv >= 2 else 1.0)
	var start_pos: Vector2 = global_position
	var dest: Vector2 = start_pos

	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	var dist_try: float = max_dist
	while dist_try >= 24.0:
		var cand: Vector2 = start_pos + blink_dir * dist_try
		var blocked: bool = false
		if dungeon != null and dungeon.has_method("is_point_blocked"):
			blocked = bool(dungeon.is_point_blocked(cand))
		elif has_method("test_move") and test_move(global_transform, blink_dir * dist_try):
			blocked = true
		if not blocked:
			dest = cand
			break
		dist_try -= 16.0

	if lv >= 3 and get_parent() != null:
		var pulse_dmg: float = (20.0 + float(RunData.get_attribute("INT")) * 2.5) * RunData.get_elemental_damage_mult()
		BurstFX.spawn(get_parent(), start_pos + Vector2(0, -20), Color(0.55, 0.85, 1.0), 95.0, 18, true, 0.35)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(start_pos) <= 95.0 + float(e.get("radius")):
				var bd: float = e.take_hit(pulse_dmg, {"crit": true, "color": Color(0.55, 0.88, 1.0)})
				RunData.record_damage("Blink Arcano", bd)

	if get_parent() != null:
		BurstFX.spawn(get_parent(), start_pos + Vector2(0, -24), Color(0.45, 0.85, 1.0), 48.0, 10, false, 0.28)
		BurstFX.spawn(get_parent(), dest + Vector2(0, -24), Color(0.65, 0.95, 1.0), 62.0, 14, true, 0.32)
	global_position = dest
	_move_vel = Vector2.ZERO
	_impulse = Vector2.ZERO
	_iframes = maxf(_iframes, BLINK_IFRAMES)
	_blink_flash = 0.22
	dash_cd = get_dash_cooldown_max()
	AudioManager.play_at("dodge", dest, 0.75, 0.12)


func _try_active() -> void:
	if active_cd > 0.0:
		return
	_cancel_attack()
	state = HeroState.SKILL
	_skill_time = ACTIVE_TIME
	_skill_dir = Vector2.from_angle(facing_angle)
	active_cd = get_active_cooldown_max()

	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	var empowered: bool = is_arcane_flow_ready()
	if empowered:
		mana_stacks = 0
		if lv >= 3:
			active_cd *= 0.65
	var mult: float = (2.0 if empowered else 1.0) * (1.25 if lv >= 2 else 1.0)
	var radius: float = (165.0 + float(RunData.get_attribute("WIS")) * 4.0) * (1.35 if empowered else 1.0)
	var dmg: float = (26.0 + float(RunData.get_attribute("INT")) * 3.0) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult() * mult
	var push_str: float = 280.0 + float(RunData.get_attribute("WIS")) * 14.0

	if get_parent() != null:
		var fx_col := Color(0.45, 0.95, 1.0) if not empowered else Color(0.85, 0.55, 1.0)
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -20), fx_col, radius, 24, true, 0.42)
	AudioManager.play_at("explosion" if empowered else "zap", global_position, 0.8, 0.08)
	add_shake(6.5 if empowered else 4.0)

	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var dvec: Vector2 = (e as Node2D).global_position - global_position
		if dvec.length() <= radius + float(e.get("radius")):
			if Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
				var kb: Vector2 = dvec.normalized() * push_str if dvec.length() > 0.1 else Vector2.RIGHT * push_str
				var dealt: float = e.take_hit(dmg, {"crit": empowered, "knockback": kb, "color": Color(0.55, 0.92, 1.0)})
				RunData.record_damage("Onda de Choque", dealt)
				RunData.active_skill_hits += 1
				if e.has_method("apply_vulnerable"):
					e.apply_vulnerable(4.0 if lv >= 2 else 3.0)
				if empowered and lv >= 3 and e.has_method("apply_stun"):
					e.apply_stun(1.2)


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
	_switch_flash = 0.20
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
	_ult_active = true
	_ult_time = ULT_DURATION
	_meteor_t = 0.05
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	add_shake(8.0)
	AudioManager.play("ultimate", 0.95, 0.0)
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "CHUVA DE METEOROS! Bombardeio arcano ativo por 5 s.", 3.0)


func _spawn_meteor_strike() -> void:
	var world: Node = get_parent()
	if world == null:
		return
	var target_pos: Vector2 = global_position + Vector2.from_angle(facing_angle) * 220.0
	var best: Node2D = null
	var best_d: float = 520.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			var d: float = (e as Node2D).global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = e as Node2D
	if best != null:
		target_pos = best.global_position + Vector2(randf_range(-28, 28), randf_range(-28, 28))
	Telegraph.spawn_circle(world, target_pos, 96.0, 0.32, Color(1.0, 0.45, 0.18))
	var dmg: float = (45.0 + float(RunData.get_attribute("INT")) * 3.5) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult()
	var tw: Tween = create_tween()
	tw.tween_interval(0.32)
	tw.tween_callback(func():
		if not is_inside_tree() or get_parent() == null:
			return
		BurstFX.spawn(world, target_pos, Color(1.0, 0.48, 0.18), 100.0, 20, true, 0.44, "fire-ring")
		AudioManager.play_at("explosion", target_pos, 0.72, 0.12)
		add_shake(5.0)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(target_pos) <= 98.0 + float(e.get("radius")):
				var md: float = e.take_hit(dmg, {"crit": true, "color": Color(1.0, 0.52, 0.2)})
				RunData.record_damage("Chuva de Meteoros", md)
		HazardZone.spawn(world, target_pos, 66.0, 2.6, 8.0 * RunData.get_elemental_damage_mult(), 0.55, Color(1.0, 0.45, 0.18), false)
	)


func _end_ultimate() -> void:
	_ult_active = false


func _on_before_die() -> void:
	_cancel_attack()
	_ult_active = false

# scripts/heroes/hero_cleric.gd
# Elara — Oráculo de Luz (5º herói jogável, GDD v3.0 §5):
#   Dash     Passo Etéreo       — Espaço; atravessa inimigos intangível (escala com WIS)
#   Passiva  Conduíte Divino    — Curar ou acertar a Ativa carrega o próximo golpe radiante (escala +WIS)
#   Ativa    Chama Guia         — Q / RMB; explosão radiante que cura e marca alvos (+cura & ult por golpe)
#   Ultimate Intervenção Divina — R; pilar de luz móvel por 5,0 s curando HP/escudo e ferindo inimigos
class_name HeroCleric
extends HeroBase

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const CLERIC_SHEET_DIR: String = "res://assets/sprites/game2d/cleric/"
const SPRITE_SCALE: float = 0.5

const DASH_SPEED: float = 840.0
const DASH_TIME: float = 0.22
const DASH_COOLDOWNS: Array = [1.20, 0.96, 0.78]
const SWITCH_COOLDOWN: float = 0.20
const ACTIVE_COOLDOWNS: Array = [6.0, 4.8, 3.8]
const ACTIVE_TIME: float = 0.24
const ULT_DURATION: float = 5.0

var dash_cd: float = 0.0
var active_cd: float = 0.0
var conduit_charged: bool = false

var _switch_cd: float = 0.0
var _dash_time: float = 0.0
var _dash_total_time: float = DASH_TIME
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _ult_tick: float = 0.0
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _switch_flash: float = 0.0
var _ghost_t: float = 0.0
var _marked_ids: Dictionary = {}  # instance_id -> tempo restante de marca da Chama Guia

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0

var _tex_default: Texture2D


func _ready() -> void:
	move_speed = 225.0
	_init_common_nodes(14.0)
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)


func _build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 22.0
	p.shadow_alpha = 0.44
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.walk_bob_amp = 2.2
	p.walk_lean_amp = 0.07
	p.backpedal_bob_amp = 1.8
	p.backpedal_lean_amp = -0.04
	p.idle_breath_amp = 0.015
	p.idle_breath_speed = 2.6
	p.idle_sway_px = 0.75
	p.walk_sway_px = 1.0
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 265.0
	p.spring_damping = 21.0
	p.step_dust_color = Color(1.0, 0.92, 0.56, 0.36)
	p.ghost_color = Color(1.0, 0.94, 0.62, 0.45)
	p.move_profiles = {
		"cleric_attack": {
			"windup_pow": 1.30, "hold_ratio": 0.28,
			"squash_windup": Vector2(1.06, 0.94), "squash_impact": Vector2(1.18, 0.86),
			"recoil_windup": -2.5, "recoil_impact": 6.5, "lean_impact": 0.09,
			"smear_px": 14.0, "smear_dur": 0.07, "shudder": 0.0, "ghosts": 1,
			"hitstop": 0.0, "cam_kick": 2.0, "zoom_punch": 0.0, "impact_dust": 0,
		},
	}
	return p


func _build_nodes() -> void:
	_tex_default = load(SPRITE_DIR + "cleric.png")
	_anim_profile = _build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	_rig.add_sheet_set("cleric_", CLERIC_SHEET_DIR, 10.0, 11.5, _tex_default, _tex_default, 4)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("cleric_idle_down")
	_rig.sync_frame_anchor()

	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING:
		return
	EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, _anim_profile.step_dust_color, 3)


func is_conduit_charged() -> bool:
	return conduit_charged


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_ult_duration() -> float:
	return ULT_DURATION


func get_dash_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var base: float = float(DASH_COOLDOWNS[lv - 1])
	var wis_red: float = float(RunData.get_attribute("WIS")) * 0.018
	var dex_red: float = float(RunData.get_attribute("DEX")) * 0.008
	return maxf(0.42, base * maxf(0.55, 1.0 - wis_red - dex_red))


func get_active_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	var base: float = float(ACTIVE_COOLDOWNS[lv - 1])
	return maxf(2.6, base * maxf(0.70, 1.0 - float(RunData.get_attribute("WIS")) * 0.01))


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
		var spd: float = move_speed * RunData.get_move_speed_mult() * (1.15 if _ult_active else 1.0)
		is_backpedaling = combat_enabled and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
		if is_backpedaling:
			spd *= BACKPEDAL_SPEED_MULT
		var target_vel: Vector2 = move_in.normalized() * spd if move_in.length() > 0.1 else Vector2.ZERO
		var accel: float = 28.0 if target_vel.length_squared() > 0.0 else 21.0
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

	for eid in _marked_ids.keys():
		var t_rem: float = float(_marked_ids[eid]) - delta
		if t_rem <= 0.0:
			_marked_ids.erase(eid)
		else:
			_marked_ids[eid] = t_rem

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
		_ult_tick -= delta
		if _ult_tick <= 0.0:
			_ult_tick = 0.45
			_pulse_intervention()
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

	var m_cfg: Dictionary = _anim_profile.move_profiles.get("cleric_attack", {})
	if is_atk:
		_rig.set_action_pose("cleric_attack_" + _facing_dir, _combo.get_move_progress(), _combo.get_hit_frac(), m_cfg, cos(_atk_facing) * 0.05, 0.0, -1)
	elif is_skill:
		_rig.set_action_pose("cleric_attack_" + _facing_dir, 1.0 - _skill_time / ACTIVE_TIME, 0.35, m_cfg, 0.0, 2.0, -1)
	elif dashing:
		_rig.set_manual_frame("cleric_walk_" + _facing_dir, 1, 2.0, _dash_dir.x * 0.16, -1)
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.025
			_rig.spawn_ghost(get_parent(), global_position, Color(1.0, 0.94, 0.62, 0.45), 0.18, -1.0)
	else:
		var loco_anim: String = "cleric_" + (("walkback_" if is_backpedaling else "walk_") if moving else "idle_") + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else 1.0), 1.0), 0.75, 1.40)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.0, -1)

	var tint := Color.WHITE
	if dashing:
		tint = Color(1.35, 1.32, 0.95, 0.72)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.60)

	var outline_w: float = 0.0
	var outline_col := Color(1.0, 0.92, 0.52, 0.9)
	var rim_col := Color(1.0, 0.92, 0.52, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.8
		outline_col = Color(1.0, 0.96, 0.62, 0.95)
		rim_col = Color(1.0, 0.94, 0.55, 0.38 + 0.14 * sin(pulse_t * 9.0))
	elif conduit_charged:
		outline_w = 1.3
		outline_col = Color(1.0, 0.88, 0.38, 0.9)
		rim_col = Color(1.0, 0.90, 0.42, 0.28 + 0.10 * sin(pulse_t * 8.0))

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.2 if _ult_active else 1.0)
	if combat_enabled or _ult_active or conduit_charged:
		queue_redraw()


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
	if _ult_active:
		draw_circle(Vector2.ZERO, 165.0, Color(1.0, 0.94, 0.55, 0.09))
		draw_arc(Vector2.ZERO, 165.0, 0.0, TAU, 48, Color(1.0, 0.94, 0.58, 0.58), 3.0)


# ─── Combate (Chama Sagrada, Raio Guiado, Maça do Oráculo & Conduíte) ───────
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
		_impulse += Vector2.from_angle(_atk_facing) * move.movement_impulse.x * 1.8
	if weapon.weapon_type == WeaponData.WeaponType.MACE:
		AudioManager.play("swing", 0.55, 0.08)
	else:
		AudioManager.play("fire" if weapon.weapon_type == WeaponData.WeaponType.STAFF else "zap", 0.52, 0.08)


func _trigger_mark_synergy(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var eid: int = enemy.get_instance_id()
	if _marked_ids.has(eid):
		heal(3.0, false)
		_add_ult_charge(5.0)


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var origin: Vector2 = global_position + ATTACK_ORIGIN
	var base_dmg: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	if conduit_charged:
		var pas_lv: int = clampi(int(RunData.kit_levels.get("passive", 1)), 1, 3)
		var pas_mult: float = 1.45 if pas_lv == 1 else (1.65 if pas_lv == 2 else 1.90)
		base_dmg *= pas_mult + float(RunData.get_attribute("WIS")) * 0.015
		conduit_charged = false
	var is_crit: bool = randf() < RunData.get_crit_chance()
	var dmg: float = base_dmg * (1.75 if is_crit else 1.0)
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var col: Color = RunData.ELEMENT_COLORS.get(String(inf.get("element", "")), weapon.accent_color)

	if weapon.weapon_type == WeaponData.WeaponType.MACE:
		# Maça do Oráculo: arco médio + finalizador cura e recarrega Conduíte
		var targets: Array = Combat.enemies_in_arc(get_tree(), global_position, _atk_facing, deg_to_rad(130.0), weapon.reach)
		for e in targets:
			if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
				continue
			Combat.hit_with_weapon(self, e, dmg, _atk_slot, is_crit, dir * weapon.knockback)
			_trigger_mark_synergy(e)
		var hit_tip: Vector2 = origin + dir * (weapon.reach * 0.65)
		PixelFX.spawn(world, "heavy-cleave" if index < 2 else "ground-slam", hit_tip, {"rotation": _atk_facing, "scale": Vector2(0.85, 0.85), "modulate": col, "z_index": 5})
		if index >= 2 and not targets.is_empty():
			heal(3.0, false)
			conduit_charged = true
			_add_ult_charge(4.0)
	elif weapon.weapon_type == WeaponData.WeaponType.ORB:
		# Raio Guiado: projétil luminoso veloz
		var spd: float = 650.0 + (80.0 if index >= 2 else 0.0)
		HeroProjectile.spawn(world, origin + dir * 24.0, dir, spd, dmg, _atk_slot, self, {
			"crit": is_crit, "pierce": 1 if index >= 2 else 0, "aoe_radius": 34.0 if index >= 2 else 0.0,
			"color": col, "knockback": weapon.knockback, "life": 1.1,
		})
	else:
		# Chama Sagrada (weapon_type == 8): pilar solar no ponto mirado (ignora cobertura)
		var target_pos: Vector2 = global_position + dir * minf(weapon.reach * 0.68, 210.0)
		var rad: float = 68.0 if index < 2 else 88.0
		for e in Combat.enemies_in_arc(get_tree(), target_pos, 0.0, TAU, rad):
			Combat.hit_with_weapon(self, e, dmg, _atk_slot, is_crit, dir * weapon.knockback)
			_trigger_mark_synergy(e)
		PixelFX.spawn(world, "magic-circle-cast", target_pos, {"scale": Vector2(0.95 if index < 2 else 1.15, 0.95 if index < 2 else 1.15), "modulate": col, "z_index": 5})
		BurstFX.spawn(world, target_pos, col, rad, 12, true, 0.30)
		if index >= 2:
			AudioManager.play_at("fire", target_pos, 0.68, 0.08)


func _on_move_finished(_move: ComboMove) -> void:
	_atk_move = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


# ─── Habilidades do Oráculo de Luz ──────────────────────────────────────────
func _try_dash() -> void:
	if dash_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL:
		return
	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_dir = move_in.normalized() if move_in.length() > 0.1 else Vector2.from_angle(facing_angle)
	_combo.cancel(false)
	_atk_move = null
	_dash_total_time = DASH_TIME
	_dash_time = DASH_TIME
	dash_cd = get_dash_cooldown_max()
	_iframes = maxf(_iframes, DASH_TIME + 0.08)
	state = HeroState.DASHING
	AudioManager.play("dash", 0.72, 0.08)
	if get_parent() != null:
		PixelFX.spawn(get_parent(), "dash-dust", global_position, {"rotation": _dash_dir.angle(), "scale": Vector2(0.75, 0.75), "modulate": Color(1.0, 0.94, 0.62), "z_index": 3})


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
	var center: Vector2 = global_position + _skill_dir * 120.0
	var rad: float = 135.0 + float(lv - 1) * 18.0
	var dmg: float = (22.0 + float(RunData.get_attribute("CHA")) * 1.4 + float(RunData.get_attribute("WIS")) * 1.2) * (1.0 + (lv - 1) * 0.28)
	var heal_amt: float = 10.0 + float(RunData.get_attribute("CHA")) * 1.0 + float(lv * 4)
	heal(heal_amt, true)
	conduit_charged = true
	_add_ult_charge(10.0)

	for e in Combat.enemies_in_arc(get_tree(), center, 0.0, TAU, rad):
		var dealt: float = e.take_hit(dmg, {"crit": lv >= 2, "knockback": _skill_dir * 150.0})
		if dealt > 0.0:
			RunData.active_skill_hits += 1
			if RunData.has_method("record_damage"):
				RunData.record_damage("Chama Guia", dealt)
		if is_instance_valid(e) and not e.dead:
			_marked_ids[e.get_instance_id()] = 6.0
			if e.has_method("apply_vulnerable"):
				e.apply_vulnerable(4.0 + float(lv - 1))
	if world != null:
		PixelFX.spawn(world, "magic-circle-cast", center, {"scale": Vector2(1.15, 1.15), "modulate": Color(1.0, 0.94, 0.56), "z_index": 5})
		BurstFX.spawn(world, center, Color(1.0, 0.92, 0.52), rad, 18, true, 0.42)
	AudioManager.play_at("heal", global_position, 0.75, 0.05)
	AudioManager.play_at("explosion", center, 0.65, 0.08)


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
	_iframes = maxf(_iframes, 0.5)
	conduit_charged = true
	EventBus.ultimate_activated.emit()
	AudioManager.play("ultimate", 0.90, 0.04)
	if get_parent() != null:
		PixelFX.spawn(get_parent(), "magic-circle-cast", global_position, {"scale": Vector2(1.3, 1.3), "modulate": Color(1.0, 0.95, 0.60), "z_index": 4})


func _pulse_intervention() -> void:
	var world: Node = get_parent()
	if world == null:
		return
	heal(4.5, false)
	add_shield(5.0, 40.0, 3.0)
	var dmg: float = 13.0 + float(RunData.get_attribute("WIS")) * 1.1 + float(RunData.get_attribute("CHA")) * 0.9
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, 165.0):
		var push_d: Vector2 = ((e as Node2D).global_position - global_position).normalized()
		var dealt: float = e.take_hit(dmg, {"crit": false, "knockback": push_d * 140.0})
		if dealt > 0.0 and RunData.has_method("record_damage"):
			RunData.record_damage("Intervenção Divina", dealt)
	PixelFX.spawn(world, "heal-aoe", global_position, {"scale": Vector2(1.1, 1.1), "modulate": Color(1.0, 0.94, 0.56), "z_index": 4})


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

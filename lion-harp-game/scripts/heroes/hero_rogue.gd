# scripts/heroes/hero_rogue.gd
# Konan — Elfa Assassina de Sombras (Herói #03, GDD v3.0 §5 · docs/personagens/heroi_03_konan.md):
#   Dash     Passo de Sombra   — Espaço; arrancada com 2 cargas (3 no Nv 3), atravessa inimigos
#   Passiva  Oportunista       — Crítico garantido pelas costas, contra HP cheio ou saindo da furtividade
#   Ativa    Bomba de Fumaça   — Q / RMB; dano em área + lentidão/vulnerabilidade + furtividade
#   Ultimate X-Strike          — R; inalvejável por 1,6 s: três cortes em X e um encerramento
# Folhas e perfis de golpe em KonanAnimData; efeitos em KonanVFX.
class_name HeroRogue
extends HeroBase

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const DASH_SPEED: float = 900.0
const DASH_TIME: float = 0.16
const DASH_RECOVER: float = 0.16   # pouso derrapando; andar ou atacar interrompe
const DASH_COOLDOWNS: Array = [1.05, 0.85, 0.70]
const SWITCH_COOLDOWN: float = 0.18
const ACTIVE_COOLDOWNS: Array = [6.5, 5.2, 4.0]
const ACTIVE_TIME: float = 0.44
const ACTIVE_POP: float = 0.17       # a esfera toca o chão e estoura
const ULT_DURATION: float = 1.6
const ULT_WAVE: float = 0.34         # cada corte em X
const ULT_WAVES: int = 4             # três X + encerramento
const ULT_HIT: float = 0.12          # do início do corte ao contato
const ULT_FINALE_HIT: float = 0.24
const ULT_REACH: float = 210.0
const ULT_CHARGE_PER_CRIT: float = 4.5
const ULT_CHARGE_PER_FLANK: float = 2.5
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
var _ult_hits: int = 0
var _dash_recover: float = 0.0
var _skill_time: float = 0.0
var _skill_popped: bool = true
var _attack_queued: bool = false  # ataque apertado antes de a bomba sair da mão
var _skill_dir: Vector2 = Vector2.RIGHT
var _ghost_t: float = 0.0

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0
var _atk_anim: String = "slash_a"
var _ambush_move: ComboMove = null


func _ready() -> void:
	move_speed = 255.0
	_init_common_nodes(13.0)
	_build_nodes()
	dash_charges = get_max_dash_charges()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_nodes() -> void:
	_anim_profile = KonanAnimData.build_anim_profile()
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	KonanAnimData.populate_rig(_rig)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("idle_down")
	_rig.sync_frame_anchor()

	# Execução pelas costas: golpe próprio, fora do combo, para o salto ter tempo de ler
	_ambush_move = ComboMove.new()
	_ambush_move.body_animation = "backstab"
	_ambush_move.duration = 0.46
	_ambush_move.damage_frame = 11
	_ambush_move.can_cancel_after_frame = 20
	_ambush_move.movement_impulse = Vector2(62, 0)
	_ambush_move.damage_multiplier = 1.9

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
	if input_locked or state == HeroState.DEAD:
		return
	if event.is_action_pressed("interact") and current_interactable != null and is_instance_valid(current_interactable):
		current_interactable.interact(self)
		get_viewport().set_input_as_handled()
		return
	if not combat_enabled:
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
		# Planta os pés até a esfera estourar; depois já escorrega para dentro da fumaça
		_move_vel = move_in.limit_length(1.0) * move_speed * (0.55 if _skill_popped else 0.0)
		velocity = _move_vel
		is_backpedaling = false
	else:
		var spd: float = move_speed * get_sprint_mult() * RunData.get_move_speed_mult() * (1.22 if is_stealthed() else 1.0)
		is_backpedaling = combat_enabled and not is_sprinting and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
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
	_update_sprint(delta)
	_iframes = maxf(0.0, _iframes - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_dash_recover = maxf(0.0, _dash_recover - delta)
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
			_dash_recover = DASH_RECOVER
	if _skill_time > 0.0:
		_skill_time -= delta
		if not _skill_popped and ACTIVE_TIME - _skill_time >= ACTIVE_POP:
			_skill_popped = true
			_detonate_smoke_bomb()
		if _skill_time <= 0.0:
			state = HeroState.IDLE
		elif _skill_popped and _attack_queued:
			_attack_queued = false
			_try_attack()
	if _ult_active:
		_ult_time -= delta
		var ult_t: float = ULT_DURATION - _ult_time
		while _ult_hits < ULT_WAVES and ult_t >= float(_ult_hits) * ULT_WAVE + (ULT_HIT if _ult_hits < ULT_WAVES - 1 else ULT_FINALE_HIT):
			_execute_x_strike_wave(_ult_hits)
			_ult_hits += 1
		if _ult_time <= 0.0:
			_end_ultimate()


func _animate(delta: float) -> void:
	if state == HeroState.DEAD or _rig == null:
		return
	var is_atk: bool = _atk_move != null
	var is_skill: bool = state == HeroState.SKILL
	var dashing: bool = state == HeroState.DASHING
	var moving: bool = state == HeroState.MOVING
	var landing: bool = _dash_recover > 0.0 and not moving and not is_atk and not is_skill and not dashing and not _ult_active

	if is_atk:
		_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	elif is_skill:
		_update_direction_25d(_skill_dir, true, true)
	elif dashing or landing:
		_update_direction_25d(_dash_dir, true, true)
	elif _ult_active:
		_update_direction_25d(Vector2.from_angle(facing_angle), true, false)
	elif combat_enabled:
		_update_direction_25d(_loco_facing_vec(), true, false)
	elif moving:
		_update_direction_25d(velocity, false, false)

	var action_active: bool = is_atk or is_skill or dashing or landing or _ult_active
	_rig.check_locomotion_transition(moving, action_active)
	_rig.check_turn_pop(action_active)

	if is_atk:
		var pr: float = _combo.get_move_progress()
		var hf: float = _combo.get_hit_frac()
		_rig.set_action_pose("%s_%s" % [_atk_anim, _facing_dir], pr, hf, _move_cfg(_atk_anim),
			cos(_atk_facing) * float(_move_cfg(_atk_anim).get("lean_impact", 0.05)) * _strike_curve(pr, hf))
	elif is_skill:
		_rig.set_action_pose("smoke_" + _facing_dir, 1.0 - _skill_time / ACTIVE_TIME, ACTIVE_POP / ACTIVE_TIME, _move_cfg("smoke"))
	elif dashing:
		# A arrancada ocupa os quadros 0–3; o pouso (4–5) fica para depois do deslocamento
		var dp: float = 1.0 - _dash_time / maxf(_dash_total_time, 0.01)
		_rig.set_manual_frame("dash_" + _facing_dir, clampi(int(dp * 4.0), 0, 3), 2.0 * sin(dp * PI))
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.03
			_rig.spawn_ghost(get_parent(), global_position, Color(0.42, 0.47, 0.58, 0.42), 0.22, -1.0)
	elif landing:
		_rig.set_manual_frame("dash_" + _facing_dir, 4 if _dash_recover > DASH_RECOVER * 0.5 else 5)
	elif _ult_active:
		_animate_ultimate(delta)
	else:
		var pfx: String = KonanAnimData.loco_prefix(RunData.get_active_weapon(), is_stealthed(), is_sprinting)
		var loco_anim: String = pfx + _loco_verb(moving) + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / _loco_ref_speed(), 0.75, 1.45)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.0, -1)

	var tint := Color.WHITE
	if is_stealthed():
		tint = Color(0.62, 0.68, 0.82, 0.46)
	elif dashing:
		tint = Color(0.62, 0.68, 0.80, 0.72)
	elif _iframes > 0.0 and not _ult_active and not landing and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)

	# Carmesim só na ultimate; na furtividade, um fio frio de luar mantém a leitura
	var outline_w: float = 0.0
	var outline_col := Color(0.61, 0.64, 0.69, 0.0)
	var rim_col := Color(0.61, 0.64, 0.69, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.2
		outline_col = Color(0.79, 0.36, 0.40, 0.85)
		rim_col = Color(0.79, 0.36, 0.40, 0.30 + 0.12 * sin(pulse_t * 11.0))
	elif is_stealthed():
		# Pulsa mais rápido quando a furtividade está acabando
		var beat: float = 14.0 if stealth_time < 0.7 else 5.0
		outline_w = 1.0
		outline_col = Color(0.61, 0.66, 0.76, 0.55 + 0.2 * sin(pulse_t * beat))
		rim_col = Color(0.61, 0.66, 0.76, 0.16)

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.3 if _ult_active else 1.0)
	if combat_enabled or _ult_active or is_stealthed():
		queue_redraw()


func _move_cfg(anim: String) -> Dictionary:
	return _anim_profile.move_profiles.get(anim, {})


# Peso do corpo no golpe: recua um pouco na preparação, entra no contato e devolve.
func _strike_curve(progress: float, hit_frac: float) -> float:
	if progress < hit_frac:
		return -0.4 * sin(progress / maxf(hit_frac, 0.01) * PI * 0.5)
	var r: float = clampf((progress - hit_frac) / maxf(1.0 - hit_frac, 0.01), 0.0, 1.0)
	return pow(1.0 - r, 1.6)


func _animate_ultimate(delta: float) -> void:
	var t: float = ULT_DURATION - _ult_time
	var wave: int = mini(int(t / ULT_WAVE), ULT_WAVES - 1)
	var wt: float = t - float(wave) * ULT_WAVE
	if wave < ULT_WAVES - 1:
		# Os cortes alternam de lado: o corpo gira de um X para o outro
		var flip: bool = _facing_left != (wave % 2 == 1) if _facing_dir != "side" else _facing_left
		_rig.set_action_pose("xstrike_" + _facing_dir, wt / ULT_WAVE, ULT_HIT / ULT_WAVE, _move_cfg("xstrike"), 0.0, 0.0, 1 if flip else 0)
	else:
		var dur: float = ULT_DURATION - ULT_WAVE * float(ULT_WAVES - 1)
		_rig.set_action_pose("xstrike_end_" + _facing_dir, wt / dur, ULT_FINALE_HIT / dur, _move_cfg("xstrike_end"))
	_ghost_t -= delta
	if _ghost_t <= 0.0 and wave < ULT_WAVES - 1:
		_ghost_t = 0.055
		_rig.spawn_ghost(get_parent(), global_position, Color(0.60, 0.26, 0.31, 0.40), 0.24, -1.0)


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)


# ─── Combate (Adagas + Facas + Besta Leve + Oportunista) ──────────────────────────
func _try_attack() -> void:
	if state == HeroState.DASHING or _ult_active:
		return
	if state == HeroState.SKILL:
		if not _skill_popped:
			_attack_queued = true
			return
		_skill_time = 0.0  # fumaça no ar: o golpe corta a recuperação do arremesso
		state = HeroState.IDLE
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null or weapon.combo_moves.is_empty():
		return
	if not _combo.is_attacking() and weapon.weapon_type == WeaponData.WeaponType.DAGGER and _can_ambush(weapon):
		_combo.cancel()
		_combo._start_move(_ambush_move, weapon, 0, maxf(0.2, RunData.get_attack_speed_mult()))
		return
	_combo.request_attack(weapon, RunData.get_attack_speed_mult())


# Emboscada: saindo da fumaça, ou com um alvo de costas ao alcance das adagas.
func _can_ambush(weapon: WeaponData) -> bool:
	if is_stealthed():
		return true
	for e in Combat.enemies_in_arc(get_tree(), global_position, facing_angle, deg_to_rad(90.0), weapon.reach):
		if _is_behind(e):
			return true
	return false


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, _duration: float) -> void:
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_facing = facing_angle
	_atk_anim = KonanAnimData.attack_anim(move, weapon, move == _ambush_move)
	_dash_recover = 0.0
	state = HeroState.ATTACKING
	var aim: Vector2 = Vector2.from_angle(_atk_facing)
	if move.movement_impulse.length_squared() > 0.0:
		_impulse += aim * move.movement_impulse.x * 3.2
	var cfg: Dictionary = _move_cfg(_atk_anim)
	if _rig != null:
		_rig.impulse_squash(cfg.get("squash_windup", Vector2(0.95, 1.05)))
		_rig.impulse_recoil(aim * float(cfg.get("recoil_windup", -2.0)))
	AudioManager.play("swing", 0.4, 0.2)


func _is_behind(enemy: Node) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	var e_fv: Variant = enemy.get("_facing_vec")
	if e_fv is Vector2 and (e_fv as Vector2).length_squared() > 0.01:
		var from_e: Vector2 = (global_position - (enemy as Node2D).global_position).normalized()
		return from_e.dot((e_fv as Vector2).normalized()) < -0.35
	return false


func _is_opportunist_crit(enemy: Node, was_stealthed: bool) -> bool:
	if was_stealthed:
		return true
	if enemy == null or not is_instance_valid(enemy):
		return false
	if float(enemy.get("hp")) >= maxf(1.0, float(enemy.get("max_hp"))) * 0.95:
		return true
	return _is_behind(enemy)


# Oportunista escala com FOR (principal) e DEX (menor), por cima do nível da passiva.
func get_opportunist_mult() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("passive", 1)), 1, 3)
	var base: float = 1.0 if lv == 1 else (1.25 if lv == 2 else 1.45)
	return base + float(RunData.get_attribute("FOR")) * 0.010 + float(RunData.get_attribute("DEX")) * 0.004


func _charge_from_crit(opportunist: bool) -> void:
	var gain: float = ULT_CHARGE_PER_CRIT + (ULT_CHARGE_PER_FLANK if opportunist else 0.0)
	_add_ult_charge(gain * (1.8 if int(RunData.kit_levels.get("passive", 1)) >= 3 else 1.0))


# Chamado por HeroProjectile no contato: faca e virote também acertam pelas costas.
func modify_projectile_hit(enemy: Node, dmg: float, crit: bool, ambush: bool) -> Dictionary:
	var opp: bool = _is_opportunist_crit(enemy, ambush)
	if opp:
		dmg *= get_opportunist_mult() * (1.0 if crit else 2.0)
		crit = true
		KonanVFX.opportunist_hit(get_parent(), (enemy as Node2D).global_position, ambush)
	if crit:
		_charge_from_crit(opp)
	return {"damage": dmg, "crit": crit}


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var was_stealth: bool = is_stealthed()
	stealth_time = 0.0

	var base_dmg: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var base_crit: bool = randf() < (RunData.get_crit_chance() + 0.05)
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var cfg: Dictionary = _move_cfg(_atk_anim)
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var element: String = String(inf.get("element", ""))
	if _rig != null:
		_rig.impulse_squash(cfg.get("squash_impact", Vector2(1.08, 0.93)))
		_rig.impulse_recoil(dir * float(cfg.get("recoil_impact", 3.0)))
		_rig.trigger_smear(dir, float(cfg.get("smear_px", 14.0)), float(cfg.get("smear_dur", 0.08)), KonanVFX.COL_STEEL)
	kick_camera(dir * float(cfg.get("cam_kick", 1.5)))

	if weapon.weapon_type == WeaponData.WeaponType.DAGGER:
		_strike_daggers(world, weapon, base_dmg, base_crit, was_stealth, dir, cfg, RunData.ELEMENT_COLORS.get(element, KonanVFX.COL_STEEL))
	else:
		_launch_projectiles(world, weapon, index, base_dmg, base_crit, was_stealth, dir, RunData.ELEMENT_COLORS.get(element, KonanVFX.COL_STEEL))


func _strike_daggers(world: Node, weapon: WeaponData, base_dmg: float, base_crit: bool, was_stealth: bool, dir: Vector2, cfg: Dictionary, col: Color) -> void:
	var fx_pos: Vector2 = global_position + ATTACK_ORIGIN + dir * 14.0
	match _atk_anim:
		"stab":
			KonanVFX.flurry(world, fx_pos, _atk_facing, weapon.reach, col)
		"slash_b":
			KonanVFX.slash(world, fx_pos, _atk_facing, weapon.reach, true, col)
		_:
			KonanVFX.slash(world, fx_pos, _atk_facing, weapon.reach, false, col)
	var any_hit := false
	var any_crit := false
	var any_opp := false
	for e in Combat.enemies_in_arc(get_tree(), global_position, _atk_facing, deg_to_rad(115.0), weapon.reach):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var opp: bool = _is_opportunist_crit(e, was_stealth)
		var is_crit: bool = base_crit or opp
		var e_pos: Vector2 = (e as Node2D).global_position
		if opp:
			KonanVFX.opportunist_hit(world, e_pos, _atk_anim == "backstab")
		any_hit = true
		any_crit = any_crit or is_crit
		any_opp = any_opp or opp
		var mult: float = (2.0 if is_crit else 1.0) * (get_opportunist_mult() if opp else 1.0)
		Combat.hit_with_weapon(self, e, base_dmg * mult, _atk_slot, is_crit, (e_pos - global_position).normalized() * weapon.knockback)
	if any_crit:
		_charge_from_crit(any_opp)
	if any_hit:
		AudioManager.play_at("crit" if any_crit else "hit", global_position, 0.55, 0.14)
		GameManager.hitstop(float(cfg.get("hitstop", 0.03)) * (1.25 if any_crit else 1.0))
		add_shake(3.4 if any_crit else 1.6)


func _launch_projectiles(world: Node, weapon: WeaponData, index: int, base_dmg: float, base_crit: bool, was_stealth: bool, dir: Vector2, col: Color) -> void:
	var is_xbow: bool = weapon.weapon_type == WeaponData.WeaponType.CROSSBOW
	var is_finisher: bool = index == weapon.combo_moves.size() - 1
	var crit_r: bool = base_crit or was_stealth
	var count: int = 3 if (is_finisher and not is_xbow) else 1
	var pierce: int = (3 if is_finisher else 1) if is_xbow else 0
	var anim: String = "%s_%s" % [_atk_anim, _facing_dir]
	var from: Vector2 = global_position + ATTACK_ORIGIN + dir * 22.0
	if _rig != null:
		from = _rig.to_global(_rig.get_weapon_tip_local(anim, int(KonanAnimData.IMPACT_FRAME.get(_atk_anim, 3)), ATTACK_ORIGIN + Vector2(absf(dir.x), dir.y) * 22.0))
		# De frente e de costas o braço abre para o lado: o disparo volta para a linha da mira,
		# senão passa ao lado do alvo que está exatamente onde o jogador apontou.
		var line: Vector2 = global_position + ATTACK_ORIGIN
		var side: Vector2 = dir.orthogonal()
		var max_side: float = lerpf(22.0, 12.0, absf(dir.y))
		from = line + dir * maxf((from - line).dot(dir), 10.0) + side * clampf((from - line).dot(side), -max_side, max_side)
	for i in range(count):
		var off_a: float = (float(i) - float(count - 1) * 0.5) * 0.17
		HeroProjectile.spawn(world, from, dir.rotated(off_a), 880.0 if is_xbow else 720.0, base_dmg * (2.0 if crit_r else 1.0) * (0.75 if count > 1 else 1.0), _atk_slot, self, {
			"crit": crit_r, "ambush": was_stealth, "pierce": pierce, "color": col, "knockback": weapon.knockback, "radius": 8.0, "life": 1.1,
			"sheet": "proj-konan-bolt" if is_xbow else "proj-konan-knife", "body_scale": 1.25 if is_xbow else 1.15,
		})
	AudioManager.play_at("thrust" if is_xbow else "swing", from, 0.5, 0.15)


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
	if not _skill_popped:
		_skill_popped = true
		_detonate_smoke_bomb()
	_skill_time = 0.0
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
		KonanVFX.shadow_step(get_parent(), global_position, _dash_dir)
	if _rig != null:
		_rig.impulse_squash(Vector2(1.12, 0.90))
		_rig.trigger_smear(_dash_dir, 22.0, _dash_total_time, KonanVFX.COL_SHADOW)


func _try_active() -> void:
	if active_cd > 0.0 or _ult_active or state == HeroState.DASHING or state == HeroState.DEAD:
		return
	_cancel_attack()
	state = HeroState.SKILL
	_skill_time = ACTIVE_TIME
	_skill_popped = false
	_attack_queued = false
	_dash_recover = 0.0
	_skill_dir = Vector2.from_angle(facing_angle)
	active_cd = get_active_cooldown_max()

	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	stealth_time = 2.5 if lv < 2 else (3.2 if lv == 2 else 3.8)
	AudioManager.play("swing", 0.45, 0.1)
	EventBus.emit_signal("hint_requested", "BOMBA DE FUMAÇA! Furtiva por %.1f s (próximo golpe = Crítico Oportunista)." % stealth_time, 2.5)


func _detonate_smoke_bomb() -> void:
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	var radius: float = 155.0 if lv < 3 else 195.0
	var dmg: float = (20.0 + float(RunData.get_attribute("DEX")) * 2.2) * RunData.get_forge_damage_mult() * (1.3 if lv >= 2 else 1.0)
	if get_parent() != null:
		KonanVFX.smoke_bomb(get_parent(), global_position, radius)
	AudioManager.play_at("explosion", global_position, 0.65, 0.15)
	add_shake(3.5)

	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if (e as Node2D).global_position.distance_to(global_position) <= radius + float(e.get("radius")):
			var dealt: float = e.take_hit(dmg, {"color": Color(0.80, 0.83, 0.88)})
			RunData.record_damage("Bomba de Fumaça", dealt)
			RunData.active_skill_hits += 1
			if e.has_method("apply_chill"):
				e.apply_chill(0.45, 3.0)
			if e.has_method("apply_vulnerable"):
				e.apply_vulnerable(3.5)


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
	_ult_hits = 0
	_dash_recover = 0.0
	_skill_time = 0.0
	_skill_popped = true
	if state == HeroState.SKILL:
		state = HeroState.IDLE
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	AudioManager.play("ultimate", 0.95, 0.0)
	add_shake(8.0)
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "X-STRIKE! Inalvejável, retalhando tudo em volta!", 2.5)


func _execute_x_strike_wave(step_idx: int) -> void:
	var world: Node = get_parent()
	if world == null:
		return
	var finale: bool = step_idx == ULT_WAVES - 1
	var dmg: float = (34.0 + float(RunData.get_attribute("DEX")) * 2.8 + float(RunData.get_attribute("FOR")) * 1.4) * RunData.get_forge_damage_mult() * (1.6 if finale else 0.8)
	if finale:
		KonanVFX.x_finale(world, global_position)
	else:
		KonanVFX.x_strike(world, global_position + ATTACK_ORIGIN, step_idx, ULT_REACH)
	AudioManager.play_at("explosion" if finale else "crit", global_position, 0.7, 0.14)
	add_shake(9.0 if finale else 4.5)
	if _rig != null:
		_rig.impulse_squash(Vector2(1.12, 0.89))
	var any_hit := false
	for e in Combat.enemies_in_arc(get_tree(), global_position, 0.0, TAU, ULT_REACH):
		var away: Vector2 = ((e as Node2D).global_position - global_position).normalized()
		var dealt: float = e.take_hit(dmg, {"crit": true, "color": KonanVFX.COL_CRIMSON.lightened(0.2), "knockback": away * (220.0 if finale else 40.0)})
		RunData.record_damage("X-Strike", dealt)
		any_hit = true
	if any_hit:
		GameManager.hitstop(0.07 if finale else 0.03)


func _end_ultimate() -> void:
	_ult_active = false


func _on_before_die() -> void:
	_cancel_attack()
	_ult_active = false

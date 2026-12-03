# scripts/enemies/boss_zombie_elite.gd
# Chefe do protótipo: Zumbi Elite. Três padrões com antecipação no chão e recuperação:
#   1. Investida Sepulcral — linha marcada, depois avanço em alta velocidade
#   2. Anel de Almas       — círculo marcado ao redor do chefe, depois rajada radial de orbes
#   3. Túmulos Abertos     — círculos sob o herói explodem após o aviso
# Abaixo de 50% de vida entra em fúria: padrões mais rápidos, mais orbes e invocação de zumbis.
class_name BossZombieElite
extends Enemy

enum Phase {APPROACH, TELEGRAPH, ACTION, RECOVER}

const CHARGE_SPEED: float = 760.0
const CHARGE_LENGTH: float = 520.0
const CHARGE_WIDTH: float = 70.0
const SLAM_RADIUS: float = 85.0
const RING_RADIUS: float = 150.0

var boss_id: String = "zombie_elite"
var enraged: bool = false
var _phase: Phase = Phase.APPROACH
var _phase_t: float = 0.0
var _pattern: int = 0
var _pattern_order: Array = [0, 1, 2]
var _charge_dir: Vector2 = Vector2.RIGHT
var _charge_hit: bool = false
var _slam_points: Array = []
var _slam_followup_done: bool = false
var _ring_waves_left: int = 0
var _charges_left: int = 0
var _hazard_drop_t: float = 0.0
var _spiral_angle: float = 0.0
var _ghost_t: float = 0.0
var _tele_shudder_t: float = 0.0
var _rage_embers: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	boss_id = type_id if type_id != "boss" else "zombie_elite"
	knockback_resist = 0.08
	_pattern_order.shuffle()
	_phase_t = 1.5
	if _mat != null:
		var out_c := Color(0.55, 0.35, 0.95, 0.9)
		if boss_id == "armored_knight":
			out_c = Color(0.45, 0.82, 1.0, 0.95)
		elif boss_id == "plague_lord":
			out_c = Color(0.45, 0.95, 0.35, 0.95)
		_mat.set_shader_parameter("outline_width", 1.8)
		_mat.set_shader_parameter("outline_color", out_c)
		_mat.set_shader_parameter("dissolve_edge_color", out_c)


func _front_shield_mult() -> float:
	return 0.50 if (boss_id == "armored_knight" and _phase != Phase.RECOVER) else 1.0


func _think(delta: float) -> void:
	_phase_t -= delta
	if not enraged and hp <= max_hp * 0.5:
		_enrage()
	match _phase:
		Phase.APPROACH:
			var to_t: Vector2 = _target.global_position - global_position
			var stealthed: bool = _target != null and is_instance_valid(_target) and _target.has_method("is_stealthed") and bool(_target.call("is_stealthed"))
			if stealthed:
				_desired = to_t.normalized() * (move_speed * 0.45) if to_t.length() > 140.0 else Vector2.ZERO
				_phase_t += delta * 0.65
			else:
				_desired = to_t.normalized() * move_speed if to_t.length() > 140.0 else Vector2.ZERO
				if _phase_t <= 0.0:
					_start_pattern()
		Phase.TELEGRAPH:
			_desired = Vector2.ZERO
			_tele_shudder_t -= delta
			if _tele_shudder_t <= 0.0 and _rig != null:
				_tele_shudder_t = 0.14
				_rig.trigger_shudder(1.6, 0.08, Vector2.RIGHT)
			if _pattern == 2 and boss_id != "armored_knight" and not _slam_followup_done and _phase_t <= 0.45 and _target != null and is_instance_valid(_target) and not _slam_points.is_empty():
				if _target.global_position.distance_to(_slam_points[0]) > 95.0:
					_slam_followup_done = true
					var tp: Vector2 = _target.global_position
					_slam_points.append(tp)
					var tele_col2: Color = Color(0.52, 0.95, 0.32) if boss_id == "plague_lord" else Color(1.0, 0.2, 0.15)
					Telegraph.spawn_circle(get_parent(), tp, SLAM_RADIUS, maxf(0.28, _phase_t), tele_col2)
			if _phase_t <= 0.0:
				_execute_pattern()
		Phase.ACTION:
			_desired = Vector2.ZERO
			if _pattern == 0:
				_desired = _charge_dir * CHARGE_SPEED
				if boss_id == "plague_lord":
					_hazard_drop_t -= delta
					if _hazard_drop_t <= 0.0:
						_hazard_drop_t = 0.14
						HazardZone.spawn(get_parent(), global_position, 50.0, 5.0, 7.0, 0.65, Color(0.48, 0.95, 0.30), true)
				if not _charge_hit and global_position.distance_to(_target.global_position) < radius + 26.0:
					_charge_hit = true
					if _target.has_method("take_damage"):
						_target.take_damage(22, self)
				if get_slide_collision_count() > 0:
					_phase_t = 0.0
					EventBus.emit_signal("screen_shake_requested", 8.0)
					if _rig != null:
						_rig.impulse_squash(Vector2(1.24, 0.78))
						_rig.trigger_shudder(4.0, 0.14, _charge_dir)
				if _phase_t <= 0.0 and boss_id == "armored_knight" and _charges_left > 1:
					_charges_left -= 1
					_charge_hit = false
					if _target != null and is_instance_valid(_target):
						var nd: Vector2 = (_target.global_position - global_position).normalized()
						if nd != Vector2.ZERO:
							_charge_dir = nd
							_facing_vec = nd
					_phase_t = (CHARGE_LENGTH * 0.75) / CHARGE_SPEED
					AudioManager.play("dash", 0.95, 0.05)
					if _rig != null:
						_rig.trigger_smear(_charge_dir, 26.0, _phase_t, Color(0.45, 0.85, 1.0, 1.0))
					return
			elif _pattern == 1 and _ring_waves_left > 0 and _phase_t <= 0.25:
				_fire_ring(_ring_waves_left % 2 == 1)
				_ring_waves_left -= 1
				_phase_t = 0.45 if _ring_waves_left > 0 else 0.3
				return
			if _phase_t <= 0.0:
				_phase = Phase.RECOVER
				_phase_t = 0.9 if enraged else 1.3
				if _rig != null:
					_rig.impulse_squash(Vector2(1.14, 0.84))
		Phase.RECOVER:
			# Janela de punição: parado e visivelmente cansado
			_desired = Vector2.ZERO
			if _phase_t <= 0.0:
				_phase = Phase.APPROACH
				_phase_t = 0.8 if enraged else 1.4


func _next_pattern() -> int:
	if _pattern_order.is_empty():
		_pattern_order = [0, 1, 2]
		_pattern_order.shuffle()
	if _target != null and is_instance_valid(_target):
		var d: float = global_position.distance_to(_target.global_position)
		if d < 165.0 and _pattern_order.size() > 1 and int(_pattern_order.back()) == 0:
			var alt_idx: int = _pattern_order.size() - 2
			var tmp: int = int(_pattern_order[alt_idx])
			_pattern_order[alt_idx] = 0
			_pattern_order[_pattern_order.size() - 1] = tmp
		elif d > 440.0 and 0 in _pattern_order and int(_pattern_order.back()) != 0:
			_pattern_order.erase(0)
			return 0
	return int(_pattern_order.pop_back())


func _start_pattern() -> void:
	_pattern = _next_pattern()
	_phase = Phase.TELEGRAPH
	_tele_shudder_t = 0.0
	_slam_followup_done = false
	var world: Node = get_parent()
	var tele_time: float = 0.75 if enraged else 1.0
	AudioManager.play("telegraph", 0.7, 0.0)
	match _pattern:
		0:
			_charge_dir = (_target.global_position - global_position).normalized()
			if _charge_dir == Vector2.ZERO:
				_charge_dir = Vector2.RIGHT
			Telegraph.spawn_line(world, global_position, global_position + _charge_dir * CHARGE_LENGTH, CHARGE_WIDTH, tele_time)
		1:
			Telegraph.spawn_circle(world, global_position, RING_RADIUS, tele_time, Color(0.75, 0.3, 1.0))
		2:
			_slam_points.clear()
			if boss_id == "armored_knight":
				var tele_knight := Color(0.42, 0.84, 1.0)
				Telegraph.spawn_circle(world, global_position, 120.0, tele_time, tele_knight)
				Telegraph.spawn_circle(world, global_position, 210.0, tele_time + 0.12, tele_knight)
				tele_time += 0.12
			else:
				var count: int = (4 if boss_id == "plague_lord" else 3) if (enraged or boss_id != "zombie_elite") else 1
				var tele_col: Color = Color(0.52, 0.95, 0.32) if boss_id == "plague_lord" else Color(1.0, 0.2, 0.15)
				for i in range(count):
					var off: Vector2 = Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(90.0, 175.0)
					var p: Vector2 = _target.global_position + off
					_slam_points.append(p)
					Telegraph.spawn_circle(world, p, SLAM_RADIUS, tele_time + 0.1, tele_col)
				tele_time += 0.1
	_phase_t = tele_time
	if _rig != null:
		_rig.impulse_squash(Vector2(0.92, 1.12))
		_rig.trigger_hit_flash(Color(1.0, 0.35, 0.45, 1.0), 0.16)


func _execute_pattern() -> void:
	_phase = Phase.ACTION
	match _pattern:
		0:
			_charge_hit = false
			_charges_left = 2 if (boss_id == "armored_knight" and enraged) else 1
			_hazard_drop_t = 0.0
			_phase_t = (CHARGE_LENGTH * 0.75 if boss_id == "armored_knight" and enraged else CHARGE_LENGTH) / CHARGE_SPEED
			AudioManager.play("dash", 1.0, 0.0)
			if _rig != null:
				_rig.impulse_squash(Vector2(1.20, 0.84))
				_rig.impulse_lean(_charge_dir.x * 0.16)
				_rig.trigger_smear(_charge_dir, 26.0, _phase_t, Color(0.85, 0.4, 1.0, 1.0))
		1:
			_ring_waves_left = (4 if boss_id == "plague_lord" else 3) if enraged else (3 if boss_id == "plague_lord" else 2)
			_phase_t = 0.25
		2:
			if boss_id == "armored_knight":
				_seismic_shockwave()
			else:
				for p in _slam_points:
					_slam(p)
			_phase_t = 0.35
			EventBus.emit_signal("screen_shake_requested", 9.0)
			if _rig != null:
				_rig.impulse_squash(Vector2(1.26, 0.78))
				_rig.trigger_shudder(3.6, 0.14, Vector2.DOWN)


func _seismic_shockwave() -> void:
	var c := Color(0.45, 0.85, 1.0)
	BurstFX.spawn(get_parent(), global_position, c, 210.0, 26, true, 0.55)
	for sc in [0.95, 1.45]:
		PixelFX.spawn(get_parent(), "ground-slam", global_position, {
			"scale": Vector2(sc, sc * 0.9),
			"modulate": Color(0.55, 1.0, 1.45, 0.95),
			"speed_scale": 1.6,
			"z_index": 5,
		})
	AudioManager.play("explosion", 0.8)
	GameManager.hitstop(0.045)
	if _target != null and is_instance_valid(_target) and _target.global_position.distance_to(global_position) <= 210.0:
		if _target.has_method("take_damage"):
			_target.take_damage(26, self)


func _fire_ring(offset: bool) -> void:
	var count: int = (20 if boss_id == "plague_lord" else 18) if enraged else (16 if boss_id != "zombie_elite" else 14)
	var start: float = (PI / count) if offset else 0.0
	if boss_id == "armored_knight":
		# Cavaleiro dispara leque frontal focado e rápido
		var aim_a: float = (_target.global_position - global_position).angle() if (_target != null and is_instance_valid(_target)) else 0.0
		var origin_k: Vector2 = global_position + Vector2(0, -_height * 0.5)
		var fan: int = 9 if enraged else 7
		for i in range(fan):
			var a: float = aim_a + lerpf(-0.75, 0.75, float(i) / maxf(1.0, fan - 1.0))
			Projectile.spawn(get_parent(), origin_k, Vector2.from_angle(a) * 275.0, 12, "boss_orb", 11.0, Color(0.45, 0.85, 1.0))
	else:
		var origin: Vector2 = global_position + Vector2(0, -_height * 0.5)
		var is_plague: bool = boss_id == "plague_lord"
		var orb_spd: float = (230.0 if is_plague else 210.0) if enraged else 185.0
		if is_plague:
			_spiral_angle += 0.38
			start += _spiral_angle
		var orb_tint: Color = Color(0.48, 0.96, 0.32) if is_plague else Color(0.85, 0.4, 1.0)
		for i in range(count):
			var dir: Vector2 = Vector2.from_angle(start + TAU * i / count)
			Projectile.spawn(get_parent(), origin, dir * orb_spd, 11 if is_plague else 10, "boss_orb", 11.0, orb_tint)
	if _rig != null:
		_rig.impulse_squash(Vector2(1.16, 0.86))
	AudioManager.play_at("enemy_shot", global_position, 0.9, 0.0)


func _slam(p: Vector2) -> void:
	var col := Color(0.5, 0.95, 0.3) if boss_id == "plague_lord" else Color(1.0, 0.3, 0.2)
	BurstFX.spawn(get_parent(), p, col, SLAM_RADIUS, 16, true, 0.45, "dark-explosion")
	PixelFX.spawn(get_parent(), "ground-slam", p, {
		"scale": Vector2(0.78, 0.72),
		"modulate": Color(0.65, 1.35, 0.45, 0.95) if boss_id == "plague_lord" else Color(1.15, 0.42, 1.35, 0.95),
		"speed_scale": 1.7,
		"z_index": 5,
	})
	if boss_id == "plague_lord":
		HazardZone.spawn(get_parent(), p, 68.0, 4.2, 8.0, 0.65, Color(0.48, 0.95, 0.30), true)
	AudioManager.play_at("explosion", p, 0.75)
	GameManager.hitstop(0.038)
	if _target != null and is_instance_valid(_target) and _target.global_position.distance_to(p) <= SLAM_RADIUS:
		if _target.has_method("take_damage"):
			_target.take_damage(26 if boss_id == "plague_lord" else 24, self)


func _enrage() -> void:
	enraged = true
	move_speed *= 1.25
	_tint = Color(1.25, 0.85, 0.85)
	_rage_embers = EnvUtil.make_embers(Color(0.95, 0.35, 1.0, 0.85), Color(1.0, 0.2, 0.25, 0.0), 18, Vector2(30, 18), 55.0, 1.2)
	_rage_embers.position = Vector2(0, -_height * 0.45)
	add_child(_rage_embers)
	PixelFX.spawn(get_parent(), "fire-ring", global_position, {"scale": Vector2(1.1, 1.0), "modulate": Color(1.2, 0.45, 1.4, 1.0), "speed_scale": 1.5})
	if _rig != null:
		_rig.impulse_squash(Vector2(1.3, 0.74))
		_rig.trigger_white_flash(0.14)
		_rig.trigger_shudder(4.2, 0.2, Vector2.UP)
	AudioManager.play("boss_roar", 1.0, 0.0)
	AudioManager.set_boss_enraged(true)
	if get_parent() != null:
		BurstFX.spawn(get_parent(), global_position, Color(1.0, 0.35, 0.85), 145.0, 22, true, 0.55)
	EventBus.emit_signal("screen_shake_requested", 10.0)
	if display_name != "":
		EventBus.emit_signal("hint_requested", "%s entrou em FÚRIA!" % display_name, 3.0)
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and dungeon.has_method("spawn_enemy_near"):
		var spawn_t: String = "shielded" if boss_id == "armored_knight" else ("runner" if boss_id == "plague_lord" else "common")
		for i in range(4):
			dungeon.spawn_enemy_near(spawn_t, global_position, 120.0)


func take_hit(amount: float, info: Dictionary = {}) -> float:
	if _phase == Phase.RECOVER:
		amount *= 1.25
	return super.take_hit(amount, info)


func _contact_damage_check(delta: float) -> void:
	_contact_cd -= delta
	if _contact_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	if global_position.distance_to(_target.global_position) < radius + 18.0:
		_contact_cd = 1.0
		if _target.has_method("take_damage"):
			_target.take_damage(10, self)


func _compute_separation() -> Vector2:
	return Vector2.ZERO


func _get_visual_state() -> Dictionary:
	var pulse: float = 0.5 + 0.5 * sin(_bob_t * 3.5)
	match _phase:
		Phase.TELEGRAPH:
			return {
				"extra_scale": Vector2(0.94, 1.10),
				"outline_w": 2.2,
				"outline_col": Color(1.0, 0.25, 0.35, 0.95),
				"rim_col": Color(1.0, 0.3, 0.4, 0.4 + 0.25 * pulse),
				"action_active": true,
			}
		Phase.ACTION:
			return {
				"extra_scale": Vector2(1.12, 0.90),
				"outline_w": 2.0,
				"outline_col": Color(0.95, 0.4, 1.0, 0.95),
				"rim_col": Color(0.95, 0.5, 1.0, 0.45),
				"action_active": true,
			}
		Phase.RECOVER:
			var pant: float = sin(_bob_t * 1.3) * 0.04
			return {
				"extra_scale": Vector2(1.13 + pant, 0.82 - pant),
				"outline_w": 1.8,
				"outline_col": Color(0.45, 0.95, 1.0, 0.9),
				"rim_col": Color(0.45, 0.95, 1.0, 0.25 + 0.15 * pulse),
				"action_active": false,
			}
		_:
			var base_col := Color(1.0, 0.3, 0.5, 0.95) if enraged else Color(0.55, 0.35, 0.95, 0.85)
			return {
				"extra_scale": Vector2.ONE,
				"outline_w": 2.0 if enraged else 1.6,
				"outline_col": base_col,
				"rim_col": Color(base_col.r, base_col.g, base_col.b, 0.25 if enraged else 0.0),
				"action_active": false,
			}


func _animate(delta: float) -> void:
	super._animate(delta)
	if dead or _rig == null:
		return
	if _sprite != null and _sprite.sprite_frames != null:
		var desired_anim: String = "idle"
		var speed_scale: float = 1.0
		match _phase:
			Phase.TELEGRAPH, Phase.ACTION:
				desired_anim = "attack"
				speed_scale = 1.35 if enraged else 1.0
			Phase.APPROACH:
				desired_anim = "walk" if velocity.length() > 10.0 else "idle"
			Phase.RECOVER:
				desired_anim = "idle"
				speed_scale = 1.0
		if _sprite.sprite_frames.has_animation(desired_anim):
			if _sprite.animation != desired_anim or (desired_anim == "attack" and not _sprite.is_playing()):
				_sprite.play(desired_anim)
			_sprite.speed_scale = speed_scale
			_rig.sync_frame_anchor()
	if _phase == Phase.ACTION and _pattern == 0:
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.045
			_rig.spawn_ghost(get_parent(), global_position, Color(0.75, 0.35, 1.0, 0.5), 0.22, -1.0)


func _on_death() -> void:
	RunData.bosses_killed += 1
	AudioManager.play("boss_roar", 1.0, 0.0)
	if enraged:
		AudioManager.set_boss_enraged(false)
	GameManager.hitstop(0.08)
	EventBus.emit_signal("screen_shake_requested", 14.0)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -80), Color(0.8, 0.4, 1.0), 220.0, 40, true, 0.9, "dark-explosion")
	EventBus.emit_signal("boss_defeated", boss_id)


func _exit_tree() -> void:
	if enraged:
		AudioManager.set_boss_enraged(false)

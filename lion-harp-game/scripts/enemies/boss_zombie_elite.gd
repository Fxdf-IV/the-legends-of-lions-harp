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
var _ring_waves_left: int = 0
var _ghost_t: float = 0.0
var _rage_embers: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	knockback_resist = 0.08
	_pattern_order.shuffle()
	_phase_t = 1.5
	if _mat != null:
		_mat.set_shader_parameter("outline_width", 1.8)
		_mat.set_shader_parameter("outline_color", Color(0.55, 0.35, 0.95, 0.9))
		_mat.set_shader_parameter("dissolve_edge_color", Color(0.75, 0.3, 1.0, 1.0))


func _think(delta: float) -> void:
	_phase_t -= delta
	if not enraged and hp <= max_hp * 0.5:
		_enrage()
	match _phase:
		Phase.APPROACH:
			var to_t: Vector2 = _target.global_position - global_position
			_desired = to_t.normalized() * move_speed if to_t.length() > 140.0 else Vector2.ZERO
			if _phase_t <= 0.0:
				_start_pattern()
		Phase.TELEGRAPH:
			_desired = Vector2.ZERO
			if _phase_t <= 0.0:
				_execute_pattern()
		Phase.ACTION:
			_desired = Vector2.ZERO
			if _pattern == 0:
				_desired = _charge_dir * CHARGE_SPEED
				if not _charge_hit and global_position.distance_to(_target.global_position) < radius + 26.0:
					_charge_hit = true
					if _target.has_method("take_damage"):
						_target.take_damage(22, self)
				if get_slide_collision_count() > 0:
					_phase_t = 0.0
					EventBus.emit_signal("screen_shake_requested", 8.0)
			elif _pattern == 1 and _ring_waves_left > 0 and _phase_t <= 0.25:
				_fire_ring(_ring_waves_left % 2 == 1)
				_ring_waves_left -= 1
				_phase_t = 0.45 if _ring_waves_left > 0 else 0.3
				return
			if _phase_t <= 0.0:
				_phase = Phase.RECOVER
				_phase_t = 0.9 if enraged else 1.3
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
	return _pattern_order.pop_back()


func _start_pattern() -> void:
	_pattern = _next_pattern()
	_phase = Phase.TELEGRAPH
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
			var count: int = 3 if enraged else 1
			for i in range(count):
				var off: Vector2 = Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(90.0, 170.0)
				var p: Vector2 = _target.global_position + off
				_slam_points.append(p)
				Telegraph.spawn_circle(world, p, SLAM_RADIUS, tele_time + 0.1)
			tele_time += 0.1
	_phase_t = tele_time
	_flash_t = 0.15


func _execute_pattern() -> void:
	_phase = Phase.ACTION
	match _pattern:
		0:
			_charge_hit = false
			_phase_t = CHARGE_LENGTH / CHARGE_SPEED
			AudioManager.play("dash", 1.0, 0.0)
		1:
			_ring_waves_left = 3 if enraged else 2
			_phase_t = 0.25
		2:
			for p in _slam_points:
				_slam(p)
			_phase_t = 0.35
			EventBus.emit_signal("screen_shake_requested", 9.0)


func _fire_ring(offset: bool) -> void:
	var count: int = 18 if enraged else 14
	var start: float = (PI / count) if offset else 0.0
	var origin: Vector2 = global_position + Vector2(0, -_height * 0.5)
	for i in range(count):
		var dir: Vector2 = Vector2.from_angle(start + TAU * i / count)
		Projectile.spawn(get_parent(), origin, dir * (210.0 if enraged else 180.0), 10, "boss_orb", 11.0)
	AudioManager.play("enemy_shot", 0.9, 0.0)


func _slam(p: Vector2) -> void:
	BurstFX.spawn(get_parent(), p, Color(1.0, 0.3, 0.2), SLAM_RADIUS, 16, true, 0.45, "dark-explosion")
	AudioManager.play("explosion", 0.7)
	GameManager.hitstop(0.038)
	if _target != null and is_instance_valid(_target) and _target.global_position.distance_to(p) <= SLAM_RADIUS:
		if _target.has_method("take_damage"):
			_target.take_damage(24, self)


func _enrage() -> void:
	enraged = true
	move_speed *= 1.25
	_tint = Color(1.25, 0.85, 0.85)
	_rage_embers = EnvUtil.make_embers(Color(0.95, 0.35, 1.0, 0.85), Color(1.0, 0.2, 0.25, 0.0), 18, Vector2(30, 18), 55.0, 1.2)
	_rage_embers.position = Vector2(0, -_height * 0.45)
	add_child(_rage_embers)
	PixelFX.spawn(get_parent(), "fire-ring", global_position, {"scale": Vector2(1.1, 1.0), "modulate": Color(1.2, 0.45, 1.4, 1.0), "speed_scale": 1.5})
	AudioManager.play("boss_roar", 1.0, 0.0)
	EventBus.emit_signal("screen_shake_requested", 12.0)
	EventBus.emit_signal("hint_requested", "O Zumbi Elite entrou em fúria!", 2.5)
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and dungeon.has_method("spawn_enemy_near"):
		for i in range(4):
			dungeon.spawn_enemy_near("common", global_position, 120.0)


func take_hit(amount: float, info: Dictionary = {}) -> float:
	# Recuperação é a janela de punição: dano extra
	if _phase == Phase.RECOVER:
		amount *= 1.25
	return super.take_hit(amount, info)


func _contact_damage_check(delta: float) -> void:
	# O contato do chefe causa dano reduzido fora da investida
	_contact_cd -= delta
	if _contact_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	if global_position.distance_to(_target.global_position) < radius + 18.0:
		_contact_cd = 1.0
		if _target.has_method("take_damage"):
			_target.take_damage(10, self)


func _compute_separation() -> Vector2:
	return Vector2.ZERO


func _animate(delta: float) -> void:
	super._animate(delta)
	if dead or _sprite == null or _mat == null:
		return
	var pulse: float = 0.5 + 0.5 * sin(_bob_t * 3.5)
	match _phase:
		Phase.TELEGRAPH:
			_sprite.scale = Vector2(_scale * 0.94, _scale * 1.1)
			_mat.set_shader_parameter("outline_width", 2.2)
			_mat.set_shader_parameter("outline_color", Color(1.0, 0.25, 0.35, 0.95))
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.3, 0.4, 0.4 + 0.25 * pulse))
		Phase.ACTION:
			_sprite.scale = Vector2(_scale * 1.12, _scale * 0.9)
			_mat.set_shader_parameter("outline_width", 2.0)
			_mat.set_shader_parameter("outline_color", Color(0.95, 0.4, 1.0, 0.95))
			_mat.set_shader_parameter("rim_color", Color(0.95, 0.5, 1.0, 0.45))
			if _pattern == 0:
				_ghost_t -= delta
				if _ghost_t <= 0.0:
					_ghost_t = 0.045
					var ghost := Sprite2D.new()
					ghost.texture = _sprite.texture
					ghost.flip_h = _sprite.flip_h
					ghost.scale = _sprite.scale
					ghost.offset = _sprite.offset
					ghost.modulate = Color(0.75, 0.35, 1.0, 0.5)
					ghost.material = EnvUtil.additive_material()
					get_parent().add_child(ghost)
					ghost.global_position = global_position
					var tw: Tween = ghost.create_tween()
					tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
					tw.tween_callback(ghost.queue_free)
		Phase.RECOVER:
			var pant: float = sin(_bob_t * 1.3) * 0.035
			_sprite.scale = Vector2(_scale * (1.13 + pant), _scale * (0.82 - pant))
			_mat.set_shader_parameter("outline_width", 1.8)
			_mat.set_shader_parameter("outline_color", Color(0.45, 0.95, 1.0, 0.9))
			_mat.set_shader_parameter("rim_color", Color(0.45, 0.95, 1.0, 0.25 + 0.15 * pulse))
		_:
			var base_col := Color(1.0, 0.3, 0.5, 0.95) if enraged else Color(0.55, 0.35, 0.95, 0.85)
			_mat.set_shader_parameter("outline_width", 2.0 if enraged else 1.6)
			_mat.set_shader_parameter("outline_color", base_col)
			_mat.set_shader_parameter("rim_color", Color(base_col.r, base_col.g, base_col.b, 0.25 if enraged else 0.0))


func _on_death() -> void:
	RunData.boss_defeated = true
	AudioManager.play("boss_roar", 1.0, 0.0)
	GameManager.hitstop(0.08)
	EventBus.emit_signal("screen_shake_requested", 14.0)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -80), Color(0.8, 0.4, 1.0), 220.0, 40, true, 0.9, "dark-explosion")
	EventBus.emit_signal("boss_defeated", boss_id)

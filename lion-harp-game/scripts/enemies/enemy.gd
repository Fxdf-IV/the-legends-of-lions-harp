# scripts/enemies/enemy.gd
# Inimigo genérico da horda 2D: perseguidor, corredor, atirador e elite.
# Comportamento e números vêm de TYPES; o chefe herda desta classe.
class_name Enemy
extends CharacterBody2D

const SPRITE_DIR: String = "res://assets/sprites/game2d/"

static var _tex_cache: Dictionary = {}

const TYPES: Dictionary = {
	"common": {"name": "Zumbi", "hp": 24.0, "speed": 72.0, "damage": 8, "xp": 1, "tex": "zombie_common", "scale": 0.42, "radius": 16.0, "tint": Color(1, 1, 1)},
	"runner": {"name": "Esqueleto Ágil", "hp": 14.0, "speed": 128.0, "damage": 6, "xp": 1, "tex": "zombie_runner", "scale": 0.38, "radius": 14.0, "tint": Color(0.92, 1.0, 0.85)},
	"ranged": {"name": "Arauto Sombrio", "hp": 18.0, "speed": 64.0, "damage": 7, "xp": 2, "tex": "zombie_common", "scale": 0.42, "radius": 16.0, "tint": Color(0.62, 0.82, 1.35), "ranged": true},
	"elite": {"name": "Zumbi Couraçado", "hp": 160.0, "speed": 58.0, "damage": 15, "xp": 8, "tex": "zombie_elite", "scale": 0.55, "radius": 22.0, "tint": Color(1, 1, 1), "elite": true},
	"boss": {"name": "Zumbi Elite", "hp": 2200.0, "speed": 70.0, "damage": 20, "xp": 40, "tex": "boss_zombie_elite", "scale": 0.95, "radius": 34.0, "tint": Color(1, 1, 1), "elite": true},
}

const CONTACT_COOLDOWN: float = 0.8
const RANGED_MIN: float = 210.0
const RANGED_MAX: float = 330.0
const SHOT_INTERVAL: float = 2.6
const SHOT_SPEED: float = 230.0

# ─── Estado público ──────────────────────────────────────────────────────────
var type_id: String = "common"
var display_name: String = ""
var max_hp: float = 24.0
var hp: float = 24.0
var move_speed: float = 72.0
var contact_damage: int = 8
var xp_value: int = 1
var radius: float = 16.0
var is_elite: bool = false
var is_ranged: bool = false
var dead: bool = false
var knockback_resist: float = 1.0

# ─── Estado interno ──────────────────────────────────────────────────────────
var _target: Node2D = null
var _sprite: Sprite2D
var _mat: ShaderMaterial = null
var _tint: Color = Color.WHITE
var _scale: float = 0.42
var _tex_name: String = ""
var _desired: Vector2 = Vector2.ZERO
var _knock: Vector2 = Vector2.ZERO
var _sep: Vector2 = Vector2.ZERO
var _contact_cd: float = 0.0
var _shot_cd: float = 0.0
var _frame_offset: int = 0
var _bob_t: float = 0.0
var _flash_t: float = 0.0
var _height: float = 80.0
var _squash: Vector2 = Vector2.ONE
var _was_drawing_status: bool = false
var _hit_jitter: float = 0.0
var _embers: CPUParticles2D = null

# Status
var _burn_time: float = 0.0
var _burn_damage: float = 0.0
var _burn_tick: float = 0.0
var _vuln_time: float = 0.0
var _plasma_time: float = 0.0


func setup(p_type: String, hp_scale: float, target: Node2D) -> void:
	type_id = p_type
	var cfg: Dictionary = TYPES.get(p_type, TYPES["common"])
	display_name = cfg["name"]
	max_hp = float(cfg["hp"]) * hp_scale
	hp = max_hp
	move_speed = float(cfg["speed"]) * randf_range(0.92, 1.08)
	contact_damage = int(cfg["damage"])
	xp_value = int(cfg["xp"])
	radius = float(cfg["radius"])
	_tex_name = cfg["tex"]
	_scale = float(cfg["scale"])
	_tint = cfg["tint"]
	is_elite = bool(cfg.get("elite", false))
	is_ranged = bool(cfg.get("ranged", false))
	knockback_resist = 0.35 if is_elite else 1.0
	_target = target
	_shot_cd = randf_range(1.0, SHOT_INTERVAL)


func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var shape := CircleShape2D.new()
	shape.radius = radius * 0.8
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	add_child(EnvUtil.make_shadow(radius * 1.25, 0.45))
	_sprite = Sprite2D.new()
	if not _tex_cache.has(_tex_name):
		_tex_cache[_tex_name] = load(SPRITE_DIR + _tex_name + ".png")
	var tex: Texture2D = _tex_cache[_tex_name]
	_sprite.texture = tex
	_sprite.scale = Vector2(_scale, _scale)
	if tex != null:
		_sprite.offset = Vector2(0, -tex.get_height() * 0.5)
		_height = tex.get_height() * _scale
	_mat = EnvUtil.make_entity_material()
	_mat.set_shader_parameter("tint_color", _tint)
	if is_elite and type_id != "boss":
		_mat.set_shader_parameter("outline_width", 1.5)
		_mat.set_shader_parameter("outline_color", Color(1.0, 0.72, 0.25, 0.95))
	_sprite.material = _mat
	add_child(_sprite)
	_frame_offset = randi() % 4
	_bob_t = randf() * TAU


func set_target(target: Node2D) -> void:
	_target = target


# ─── Loop ────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if dead:
		return
	_update_status(delta)
	if dead:
		return
	if _target != null and is_instance_valid(_target):
		_think(delta)
	else:
		_desired = Vector2.ZERO
	if (Engine.get_physics_frames() + _frame_offset) % 4 == 0:
		_sep = _compute_separation()
	velocity = _desired + _sep + _knock
	move_and_slide()
	_knock = _knock.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	_contact_damage_check(delta)
	_animate(delta)


func _think(delta: float) -> void:
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir: Vector2 = to_target / maxf(dist, 0.001)
	if is_ranged:
		if dist < RANGED_MIN:
			_desired = -dir * move_speed
		elif dist > RANGED_MAX:
			_desired = dir * move_speed
		else:
			_desired = dir.orthogonal() * move_speed * 0.35
		_shot_cd -= delta
		if _shot_cd <= 0.0 and dist < RANGED_MAX + 160.0:
			_shot_cd = SHOT_INTERVAL * randf_range(0.85, 1.15)
			_shoot(dir)
	else:
		_desired = dir * move_speed


func _shoot(dir: Vector2) -> void:
	_flash_t = 0.25
	var origin: Vector2 = global_position + Vector2(0, -_height * 0.55)
	var aim: Vector2 = ((_target.global_position + Vector2(0, -30)) - origin).normalized()
	if aim == Vector2.ZERO:
		aim = dir
	Projectile.spawn(get_parent(), origin, aim * SHOT_SPEED, contact_damage, "projectile", 9.0)
	AudioManager.play("enemy_shot", 0.6)


func _compute_separation() -> Vector2:
	var push: Vector2 = Vector2.ZERO
	var count: int = 0
	for other in get_tree().get_nodes_in_group("enemy"):
		if other == self:
			continue
		var d: Vector2 = global_position - other.global_position
		var min_d: float = radius + other.radius
		var l2: float = d.length_squared()
		if l2 < min_d * min_d and l2 > 0.01:
			var l: float = sqrt(l2)
			push += d / l * (min_d - l)
			count += 1
			if count >= 6:
				break
	return push * 5.0


func _contact_damage_check(delta: float) -> void:
	_contact_cd -= delta
	if _contact_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	if global_position.distance_to(_target.global_position) < radius + 20.0:
		_contact_cd = CONTACT_COOLDOWN
		if _target.has_method("take_damage"):
			_target.take_damage(contact_damage, self)


func _animate(delta: float) -> void:
	_bob_t += delta * (6.0 + move_speed * 0.03)
	var moving: bool = velocity.length() > 5.0
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-14.0 * delta))
	if _sprite != null:
		_sprite.rotation = sin(_bob_t) * 0.065 if moving else 0.0
		if _hit_jitter > 0.0:
			_hit_jitter = maxf(0.0, _hit_jitter - delta)
			_sprite.position.x = randf_range(-2.5, 2.5) * (_hit_jitter / 0.12)
		else:
			_sprite.position.x = 0.0
		_sprite.position.y = -absf(sin(_bob_t)) * 3.0 if moving else lerpf(_sprite.position.y, 0.0, 0.2)
		var breath: float = 1.0 + sin(_bob_t * 0.6) * 0.02 if not moving else 1.0
		_sprite.scale = Vector2(_scale * _squash.x / breath, _scale * _squash.y * breath)
		if _target != null and is_instance_valid(_target):
			_sprite.flip_h = _target.global_position.x < global_position.x
		var c: Color = _tint
		if _burn_time > 0.0 and int(_bob_t * 2.0) % 2 == 0:
			c = Color(1.5, 0.8, 0.45)
		if _mat != null:
			_mat.set_shader_parameter("tint_color", c)
			if _flash_t > 0.0:
				_flash_t = maxf(0.0, _flash_t - delta)
			_mat.set_shader_parameter("flash_amount", clampf(_flash_t / 0.09, 0.0, 1.0))
			if _plasma_time > 0.0:
				_mat.set_shader_parameter("outline_width", 1.8)
				_mat.set_shader_parameter("outline_color", Color(0.88, 0.38, 1.0, 0.95))
				_mat.set_shader_parameter("rim_color", Color(0.9, 0.45, 1.0, 0.35 + 0.15 * sin(_bob_t * 3.0)))
			elif not is_elite:
				_mat.set_shader_parameter("outline_width", 0.0)
				_mat.set_shader_parameter("rim_color", Color(1.0, 0.5, 0.2, 0.35 if _burn_time > 0.0 else 0.0))
	var needs_draw: bool = _plasma_time > 0.0 or _vuln_time > 0.0 or (is_elite and type_id != "boss" and hp < max_hp)
	if needs_draw or _was_drawing_status:
		_was_drawing_status = needs_draw
		queue_redraw()


# ─── Dano e status ───────────────────────────────────────────────────────────
func get_damage_taken_mult() -> float:
	return 1.3 if _vuln_time > 0.0 else 1.0


func take_hit(amount: float, info: Dictionary = {}) -> float:
	if dead:
		return 0.0
	var dmg: float = amount * get_damage_taken_mult()
	hp -= dmg
	_flash_t = 0.09
	_squash = Vector2(1.22, 0.8)
	var kb: Vector2 = info.get("knockback", Vector2.ZERO)
	_knock += kb * knockback_resist
	var crit: bool = bool(info.get("crit", false))
	# Golpes diretos (com empurrão) tremem o alvo e soltam faíscas no ponto de contato;
	# ticks de queimadura e saltos de raio têm a própria leitura (brasas / arco elétrico)
	if info.has("knockback"):
		_hit_jitter = 0.12
		var from_dir: Vector2 = kb.normalized() if kb.length() > 1.0 else Vector2.ZERO
		var spark_pos: Vector2 = global_position + Vector2(0, -_height * 0.5) - from_dir * radius * 0.6
		BurstFX.spawn(get_parent(), spark_pos, Color(1.0, 0.82, 0.35) if crit else Color(1.0, 0.95, 0.85), 30.0 if crit else 20.0, 7 if crit else 4, false, 0.16)
	var col: Color = Color(1.0, 0.85, 0.3) if crit else Color(1, 1, 1)
	if info.has("color"):
		col = info["color"]
	FloatText.spawn(get_parent(), global_position + Vector2(0, -_height * 0.8), ("%d!" if crit else "%d") % int(round(dmg)), col, 22 if crit else 16)
	EventBus.emit_signal("enemy_damaged", self, int(dmg))
	if hp <= 0.0:
		die()
	return dmg


func apply_burn(damage_per_tick: float, duration: float) -> void:
	_burn_damage = maxf(_burn_damage, damage_per_tick)
	_burn_time = maxf(_burn_time, duration)
	# Fogo se lê por brasas subindo (forma e movimento, não só cor)
	if _embers == null:
		_embers = EnvUtil.make_embers(Color(1.0, 0.72, 0.3, 0.95), Color(1.0, 0.25, 0.08, 0.7), 10, Vector2(radius * 0.7, 6.0), 52.0, 0.6)
		_embers.preprocess = 0.0
		_embers.position = Vector2(0, -_height * 0.35)
		add_child(_embers)
	_embers.emitting = true


func apply_vulnerable(duration: float) -> void:
	_vuln_time = maxf(_vuln_time, duration)


func mark_plasma(duration: float = 6.0) -> void:
	_plasma_time = duration


func is_plasma_marked() -> bool:
	return _plasma_time > 0.0


func clear_plasma() -> void:
	_plasma_time = 0.0


func _update_status(delta: float) -> void:
	if _vuln_time > 0.0:
		_vuln_time -= delta
	if _plasma_time > 0.0:
		_plasma_time -= delta
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			take_hit(_burn_damage, {"color": Color(1.0, 0.55, 0.2)})
		if _burn_time <= 0.0:
			_burn_damage = 0.0
			if _embers != null:
				_embers.emitting = false


func die() -> void:
	if dead:
		return
	dead = true
	if _embers != null:
		_embers.emitting = false
	remove_from_group("enemy")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	EventBus.emit_signal("enemy_killed", self)
	AudioManager.play("enemy_die", 0.55)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -radius * 1.5), Color(0.55, 0.9, 0.85), radius * 2.2, 10, false, 0.45)
	if type_id != "boss":
		PixelFX.spawn(get_parent(), "soul-rise", global_position, {
			"scale": Vector2(0.85, 0.85),
			"modulate": Color(0.7, 1.15, 1.1, 0.85),
			"speed_scale": 1.6,
			"z_index": 5,
		})
	_on_death()
	if is_elite and type_id != "boss":
		GameManager.hitstop(0.05)
		EventBus.emit_signal("screen_shake_requested", 6.0)
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -_height * 0.5), Color(1.0, 0.72, 0.3), radius * 3.2, 16, true, 0.4)
	# Pop de morte: flash branco e achatamento antes de dissolver
	if _sprite != null:
		var base_s: Vector2 = Vector2(_scale, _scale)
		_sprite.scale = base_s * Vector2(1.28, 0.78)
		var pop: Tween = create_tween()
		pop.tween_property(_sprite, "scale", base_s * Vector2(0.92, 1.08), 0.08)
		pop.tween_property(_sprite, "scale", base_s, 0.1)
	if _mat != null:
		_mat.set_shader_parameter("flash_amount", 1.0)
		_mat.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0, 1.0))
	var tw: Tween = create_tween()
	if _mat != null:
		tw.tween_method(func(v: float):
			if _mat != null:
				_mat.set_shader_parameter("dissolve_amount", v)
		, 0.0, 1.0, 0.35)
		tw.parallel().tween_method(func(v: float):
			if _mat != null:
				_mat.set_shader_parameter("flash_amount", v)
		, 1.0, 0.0, 0.16)
	else:
		tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


func _on_death() -> void:
	pass


# ─── Desenho: marcas e barra de vida (sombra usa Sprite2D dedicado) ──────────
func _draw() -> void:
	if _plasma_time > 0.0:
		# Marca de Plasma: anel tracejado girando + núcleo pulsando (lê como "carga" prestes a detonar)
		var pulse: float = 0.5 + 0.5 * sin(_bob_t * 5.0)
		var spin: float = _bob_t * 1.6
		var pc := Color(0.85, 0.35, 1.0, 0.9)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
		for i in range(6):
			var a0: float = spin + i * TAU / 6.0
			draw_arc(Vector2.ZERO, radius * 1.6, a0, a0 + TAU / 6.0 * 0.62, 8, pc, 4.0)
		draw_arc(Vector2.ZERO, radius * (1.05 + 0.15 * pulse), 0.0, TAU, 24, Color(1.0, 0.6, 1.0, 0.25 + 0.35 * pulse), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var top_p: float = -_height - 10.0 - 3.0 * pulse
		draw_colored_polygon(PackedVector2Array([Vector2(0, top_p - 7), Vector2(5, top_p), Vector2(0, top_p + 7), Vector2(-5, top_p)]), Color(0.95, 0.55, 1.0, 0.75 + 0.25 * pulse))
	if _vuln_time > 0.0:
		var top: float = -_height - 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(-6, top), Vector2(6, top), Vector2(0, top + 9)]), Color(1.0, 0.3, 0.3, 0.9))
	if is_elite and type_id != "boss" and hp < max_hp:
		var w: float = radius * 2.6
		var y: float = -_height - 8.0
		draw_rect(Rect2(-w * 0.5, y, w, 5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0.0, 1.0), 5), Color(0.9, 0.25, 0.25))

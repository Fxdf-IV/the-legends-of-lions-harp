# scripts/combat/projectile.gd
# Projétil hostil (atirador e chefe) com cache de textura, halo HDR e rastro de partículas.
class_name Projectile
extends Node2D

static var _tex_cache: Dictionary = {}
static var _pool: Array[Projectile] = []

var velocity: Vector2 = Vector2.ZERO
var damage: int = 5
var radius: float = 8.0
var life: float = 4.5
var _prev_pos: Vector2 = Vector2.ZERO
var _sprite: Sprite2D
var _halo: Sprite2D
var _trail: CPUParticles2D
var _glow: Color = Color(0.4, 1.0, 0.9)
var _spin: float = 0.0


static func _get_tex(tex_name: String) -> Texture2D:
	if not _tex_cache.has(tex_name):
		_tex_cache[tex_name] = load("res://assets/sprites/game2d/%s.png" % tex_name)
	return _tex_cache[tex_name]


static func clear_pool() -> void:
	for p in _pool:
		if is_instance_valid(p):
			p.queue_free()
	_pool.clear()


static func clear_cache() -> void:
	clear_pool()
	_tex_cache.clear()


static func spawn(parent: Node, pos: Vector2, vel: Vector2, dmg: int, tex_name: String, p_radius: float, p_tint: Color = Color(-1, 0, 0)) -> Projectile:
	var p: Projectile = null
	while not _pool.is_empty():
		var cand: Projectile = _pool.pop_back()
		if is_instance_valid(cand):
			p = cand
			break
	var is_new: bool = p == null
	if is_new:
		p = Projectile.new()
		p._sprite = Sprite2D.new()
		p._sprite.modulate = Color(1.9, 1.9, 1.9)
		p._sprite.material = EnvUtil.unshaded_material()
		p.add_child(p._sprite)
		p._halo = Sprite2D.new()
		p._halo.texture = LightUtil.radial_texture()
		p._halo.material = EnvUtil.additive_material()
		p.add_child(p._halo)
		p._trail = EnvUtil.make_embers(Color.WHITE, Color(1, 1, 1, 0), 6, Vector2(4, 4), 10.0, 0.25)
		p._trail.local_coords = false
		p._trail.gravity = Vector2.ZERO
		p.add_child(p._trail)

	p.position = pos
	p._prev_pos = pos
	p.velocity = vel
	p.damage = dmg
	p.radius = p_radius
	p.life = 4.5
	p.z_index = 8
	p._glow = p_tint if p_tint.r >= 0.0 else (Color(0.85, 0.4, 1.0) if tex_name == "boss_orb" else Color(0.4, 1.0, 0.9))
	p._spin = 4.5 if tex_name == "boss_orb" else 0.0
	p._sprite.texture = _get_tex(tex_name)
	p._sprite.modulate = Color(0.9 + p._glow.r * 1.0, 0.9 + p._glow.g * 1.0, 0.9 + p._glow.b * 1.0) if p_tint.r >= 0.0 else Color(1.9, 1.9, 1.9)
	p._sprite.rotation = 0.0
	p._halo.scale = Vector2.ONE * (p_radius / 52.0)
	p._halo.modulate = Color(p._glow.r, p._glow.g, p._glow.b, 0.55)
	p._trail.color = Color(p._glow.r, p._glow.g, p._glow.b, 0.7)
	p._trail.emitting = true
	p.visible = true
	p.set_process(true)
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	var prev_world: Vector2 = global_position if _prev_pos == Vector2.ZERO else _prev_pos
	position += velocity * delta
	if _spin != 0.0 and _sprite != null:
		_sprite.rotation += _spin * delta
	life -= delta
	if life <= 0.0:
		_release()
		return
	var cur_world: Vector2 = global_position
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and (dungeon.has_method("is_point_solid") or dungeon.has_method("is_point_blocked")):
		var use_solid: bool = dungeon.has_method("is_point_solid")
		# Varredura em 3 sub-passos ao longo do segmento para evitar tunneling em paredes finas
		for s in range(1, 4):
			var sample: Vector2 = prev_world.lerp(cur_world, float(s) / 3.0) + Vector2(0, 42)
			if (dungeon.is_point_solid(sample) if use_solid else dungeon.is_point_blocked(sample)):
				BurstFX.spawn(get_parent(), sample - Vector2(0, 42), _glow, 16.0, 5, false, 0.25)
				_release()
				return
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	if hero != null:
		var invuln: bool = hero.has_method("is_invulnerable") and bool(hero.is_invulnerable())
		if not invuln and _dist_point_to_segment(hero.global_position, prev_world + Vector2(0, 42), cur_world + Vector2(0, 42)) < radius + 18.0:
			if hero.has_method("take_damage"):
				hero.take_damage(damage, self)
			BurstFX.spawn(get_parent(), global_position, _glow, 18.0, 6, false, 0.25)
			_release()
			return
	_prev_pos = cur_world


func _release() -> void:
	set_process(false)
	if _trail != null:
		_trail.emitting = false
	if get_parent() != null:
		get_parent().remove_child(self)
	if _pool.size() < 120:
		_pool.append(self)
	else:
		queue_free()


static func _dist_point_to_segment(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return pt.distance_to(a)
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)

# scripts/combat/projectile.gd
# Projétil hostil (atirador e chefe) com cache de textura, halo HDR e rastro de partículas.
class_name Projectile
extends Node2D

static var _tex_cache: Dictionary = {}

var velocity: Vector2 = Vector2.ZERO
var damage: int = 5
var radius: float = 8.0
var life: float = 4.5
var _sprite: Sprite2D
var _glow: Color = Color(0.4, 1.0, 0.9)
var _spin: float = 0.0


static func _get_tex(tex_name: String) -> Texture2D:
	if not _tex_cache.has(tex_name):
		_tex_cache[tex_name] = load("res://assets/sprites/game2d/%s.png" % tex_name)
	return _tex_cache[tex_name]


static func spawn(parent: Node, pos: Vector2, vel: Vector2, dmg: int, tex_name: String, p_radius: float) -> Projectile:
	var p := Projectile.new()
	p.position = pos
	p.velocity = vel
	p.damage = dmg
	p.radius = p_radius
	p.z_index = 8
	if tex_name == "boss_orb":
		p._glow = Color(0.85, 0.4, 1.0)
		p._spin = 4.5
	p._sprite = Sprite2D.new()
	p._sprite.texture = _get_tex(tex_name)
	p._sprite.modulate = Color(1.9, 1.9, 1.9)
	p._sprite.material = EnvUtil.unshaded_material()
	p.add_child(p._sprite)

	var halo := Sprite2D.new()
	halo.texture = LightUtil.radial_texture()
	halo.scale = Vector2.ONE * (p_radius / 52.0)
	halo.modulate = Color(p._glow.r, p._glow.g, p._glow.b, 0.55)
	halo.material = EnvUtil.additive_material()
	p.add_child(halo)

	var trail := EnvUtil.make_embers(Color(p._glow.r, p._glow.g, p._glow.b, 0.7), Color(p._glow.r, p._glow.g, p._glow.b, 0.0), 6, Vector2(4, 4), 10.0, 0.25)
	trail.local_coords = false
	trail.gravity = Vector2.ZERO
	p.add_child(trail)

	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	position += velocity * delta
	if _spin != 0.0 and _sprite != null:
		_sprite.rotation += _spin * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and dungeon.has_method("is_point_blocked") and dungeon.is_point_blocked(global_position + Vector2(0, 42)):
		BurstFX.spawn(get_parent(), global_position, _glow, 16.0, 5, false, 0.25)
		queue_free()
		return
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	if hero != null and hero.global_position.distance_to(global_position + Vector2(0, 42)) < radius + 18.0:
		if hero.has_method("take_damage"):
			hero.take_damage(damage, self)
		BurstFX.spawn(get_parent(), global_position, _glow, 18.0, 6, false, 0.25)
		queue_free()
		return

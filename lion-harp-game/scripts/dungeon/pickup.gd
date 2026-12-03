# scripts/dungeon/pickup.gd
# Coletáveis da run: gemas de XP e moedas com sombra de contato e brilho pulsante.
class_name Pickup
extends Node2D

static var _tex_cache: Dictionary = {}
static var _pool: Array[Pickup] = []


static func clear_pool() -> void:
	for p in _pool:
		if is_instance_valid(p):
			p.queue_free()
	_pool.clear()


static func clear_cache() -> void:
	clear_pool()
	_tex_cache.clear()

var kind: String = "xp"   # "xp" | "gold"
var value: int = 1
var _vel: Vector2 = Vector2.ZERO
var _attracted: bool = false
var _t: float = 0.0
var _sprite: Sprite2D
var _glow: Sprite2D


static func _get_tex(tex_name: String) -> Texture2D:
	if not _tex_cache.has(tex_name):
		_tex_cache[tex_name] = load("res://assets/sprites/game2d/%s.png" % tex_name)
	return _tex_cache[tex_name]


static func spawn(parent: Node, pos: Vector2, p_kind: String, p_value: int) -> Pickup:
	var p: Pickup = null
	while not _pool.is_empty():
		var cand: Pickup = _pool.pop_back()
		if is_instance_valid(cand):
			p = cand
			break
	if p == null:
		p = Pickup.new()
		p.add_child(EnvUtil.make_shadow(10.0, 0.35))
		p._glow = Sprite2D.new()
		p._glow.texture = LightUtil.radial_texture()
		p._glow.scale = Vector2(0.18, 0.18)
		p._glow.position = Vector2(0, -8)
		p._glow.material = EnvUtil.additive_material()
		p.add_child(p._glow)
		p._sprite = Sprite2D.new()
		p._sprite.scale = Vector2(0.8, 0.8)
		p._sprite.modulate = Color(1.25, 1.25, 1.25)
		p._sprite.material = EnvUtil.unshaded_material()
		p.add_child(p._sprite)

	p.kind = p_kind
	p.value = p_value
	p._vel = Vector2.ZERO
	p._attracted = false
	p._t = randf() * TAU
	p.position = pos + Vector2(randf_range(-12, 12), randf_range(-8, 8))

	p._glow.modulate = Color(1.0, 0.85, 0.3, 0.35) if p_kind == "gold" else Color(0.4, 0.85, 1.0, 0.35)
	var tex_name: String = "gold"
	if p_kind == "xp":
		tex_name = "xp_gem_big" if p_value >= 5 else "xp_gem"
	p._sprite.texture = _get_tex(tex_name)
	p._sprite.position = Vector2(0, -8)
	p.visible = true
	p.set_process(true)
	if not p.is_in_group("pickup"):
		p.add_to_group("pickup")
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	_t += delta
	var pulse: float = 0.28 + 0.14 * sin(_t * 5.0)
	if _glow != null:
		_glow.modulate.a = pulse
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	if hero == null or (hero.has_method("is_dead") and hero.is_dead()):
		_sprite.position.y = -8.0 + sin(_t * 4.0) * 3.0
		return
	var target: Vector2 = hero.global_position + Vector2(0, -30)
	var to: Vector2 = target - global_position
	var d: float = to.length()
	if not _attracted and d < RunData.get_pickup_radius():
		_attracted = true
	if _attracted:
		_vel = _vel.move_toward(to.normalized() * 620.0, 2400.0 * delta)
		position += _vel * delta
		if d < 22.0:
			_collect()
	else:
		_sprite.position.y = -8.0 + sin(_t * 4.0) * 3.0


func attract() -> void:
	_attracted = true


func _collect() -> void:
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if kind == "xp":
		AudioManager.play_at("pickup", global_position, 0.35, 0.15)
		var xp_amt: int = maxi(1, int(round(float(value) * (RunData.get_xp_mult() if RunData.has_method("get_xp_mult") else 1.0))))
		if dungeon != null and dungeon.has_method("on_xp_collected"):
			dungeon.on_xp_collected(xp_amt)
	else:
		AudioManager.play_at("pickup", global_position, 0.45, 0.0)
		var gold_amt: int = maxi(1, int(round(float(value) * RunData.get_gold_mult())))
		RunData.add_gold(gold_amt)
	_release()


func _release() -> void:
	if is_in_group("pickup"):
		remove_from_group("pickup")
	set_process(false)
	if get_parent() != null:
		get_parent().remove_child(self)
	if _pool.size() < 180:
		_pool.append(self)
	else:
		queue_free()

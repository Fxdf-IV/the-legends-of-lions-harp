# scripts/vfx/burst_fx.gd
# Explosão/faíscas aditivas HDR com suporte a spritesheets pixelfx e flash de luz.
class_name BurstFX
extends Node2D

static var _pool: Array[BurstFX] = []


static func clear_pool() -> void:
	for fx in _pool:
		if is_instance_valid(fx):
			fx.queue_free()
	_pool.clear()

var color: Color = Color.WHITE
var radius: float = 60.0
var life: float = 0.4
var ring: bool = true
var _t: float = 0.0
var _parts: Array = []


static func spawn(parent: Node, pos: Vector2, p_color: Color, p_radius: float, count: int = 14, p_ring: bool = true, p_life: float = 0.4, p_fx_name: String = "") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx: BurstFX = null
	while not _pool.is_empty():
		var cand: BurstFX = _pool.pop_back()
		if is_instance_valid(cand):
			fx = cand
			break
	if fx == null:
		fx = BurstFX.new()

	fx.position = pos
	fx.color = p_color
	fx.radius = p_radius
	fx.ring = p_ring
	fx.life = p_life
	fx.z_index = 6
	fx.self_modulate = Color(1.85, 1.85, 1.85)
	fx.material = EnvUtil.additive_material()
	fx._t = 0.0
	fx._parts.clear()
	for i in range(count):
		var ang: float = randf() * TAU
		var spd: float = randf_range(0.6, 1.4) * p_radius / maxf(p_life, 0.05)
		fx._parts.append({"p": Vector2.ZERO, "v": Vector2.from_angle(ang) * spd, "s": randf_range(2.0, 4.5)})
	fx.visible = true
	parent.add_child(fx)
	fx.set_process(true)

	if p_fx_name != "":
		var sc: float = clampf(p_radius / 85.0, 0.85, 1.9)
		PixelFX.spawn(parent, p_fx_name, pos, {
			"scale": Vector2(sc, sc),
			"modulate": Color(1.25, 1.25, 1.25, 1.0),
			"speed_scale": 1.45,
			"z_index": 7,
		})
	if p_ring and p_radius >= 60.0:
		LightUtil.flash_light(parent, pos, p_color, 1.35, clampf(p_radius / 45.0, 1.6, 3.6), clampf(p_life, 0.2, 0.5))


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		_release()
		return
	for p in _parts:
		p["p"] += p["v"] * delta
		p["v"] *= 0.9
	queue_redraw()


func _draw() -> void:
	var k: float = _t / maxf(life, 0.01)
	var a: float = 1.0 - k
	if ring:
		draw_circle(Vector2.ZERO, radius * (0.3 + 0.7 * k), Color(color.r, color.g, color.b, 0.2 * a))
		draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * k), 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.75 * a), 4.0)
	for p in _parts:
		draw_circle(p["p"], float(p["s"]) * a + 0.5, Color(color.r, color.g, color.b, a))


func _release() -> void:
	set_process(false)
	if get_parent() != null:
		get_parent().remove_child(self)
	_parts.clear()
	queue_redraw()
	if _pool.size() < 64:
		_pool.append(self)
	else:
		queue_free()

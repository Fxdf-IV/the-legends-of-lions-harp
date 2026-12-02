# scripts/vfx/burst_fx.gd
# Explosão/faíscas simples: anel em expansão + partículas desenhadas à mão.
class_name BurstFX
extends Node2D

var color: Color = Color.WHITE
var radius: float = 60.0
var life: float = 0.4
var ring: bool = true
var _t: float = 0.0
var _parts: Array = []


static func spawn(parent: Node, pos: Vector2, p_color: Color, p_radius: float, count: int = 14, p_ring: bool = true, p_life: float = 0.4) -> void:
	var fx := BurstFX.new()
	fx.position = pos
	fx.color = p_color
	fx.radius = p_radius
	fx.ring = p_ring
	fx.life = p_life
	fx.z_index = 6
	fx.self_modulate = Color(1.9, 1.9, 1.9)
	for i in range(count):
		var ang: float = randf() * TAU
		var spd: float = randf_range(0.6, 1.4) * p_radius / p_life
		fx._parts.append({"p": Vector2.ZERO, "v": Vector2.from_angle(ang) * spd, "s": randf_range(2.0, 4.5)})
	parent.add_child(fx)


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	for p in _parts:
		p["p"] += p["v"] * delta
		p["v"] *= 0.9
	queue_redraw()


func _draw() -> void:
	var k: float = _t / life
	var a: float = 1.0 - k
	if ring:
		draw_circle(Vector2.ZERO, radius * (0.3 + 0.7 * k), Color(color.r, color.g, color.b, 0.25 * a))
		draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * k), 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.8 * a), 4.0)
	for p in _parts:
		draw_circle(p["p"], float(p["s"]) * a + 0.5, Color(color.r, color.g, color.b, a))

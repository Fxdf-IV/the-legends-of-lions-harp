# scripts/vfx/lightning_fx.gd
# Raio em zigue-zague entre dois pontos (Infusão de Raio).
class_name LightningFX
extends Node2D

var _points: PackedVector2Array = PackedVector2Array()
var _t: float = 0.0
var _life: float = 0.18
var _color: Color = Color(0.6, 0.85, 1.0)


static func spawn(parent: Node, from: Vector2, to: Vector2, color: Color) -> void:
	var fx := LightningFX.new()
	fx._color = color
	fx.z_index = 7
	fx.self_modulate = Color(1.9, 1.9, 1.9)
	var segs: int = maxi(4, int(from.distance_to(to) / 18.0))
	var normal: Vector2 = (to - from).orthogonal().normalized()
	for i in range(segs + 1):
		var t: float = float(i) / segs
		var p: Vector2 = from.lerp(to, t)
		if i > 0 and i < segs:
			p += normal * randf_range(-12.0, 12.0)
		fx._points.append(p)
	parent.add_child(fx)


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a: float = 1.0 - _t / _life
	if _points.size() < 2:
		return
	draw_polyline(_points, Color(_color.r, _color.g, _color.b, 0.35 * a), 7.0)
	draw_polyline(_points, Color(1, 1, 1, a), 2.0)

# scripts/vfx/lightning_fx.gd
# Raio em zigue-zague HDR com ramificações secundárias e impacto pixelfx (zap-hit).
class_name LightningFX
extends Node2D

var _points: PackedVector2Array = PackedVector2Array()
var _branch: PackedVector2Array = PackedVector2Array()
var _t: float = 0.0
var _life: float = 0.2
var _color: Color = Color(0.6, 0.85, 1.0)


static func spawn(parent: Node, from: Vector2, to: Vector2, color: Color) -> void:
	var fx := LightningFX.new()
	fx._color = color
	fx.z_index = 7
	fx.self_modulate = Color(1.9, 1.9, 1.9)
	fx.material = EnvUtil.additive_material()
	var segs: int = maxi(5, int(from.distance_to(to) / 16.0))
	var normal: Vector2 = (to - from).orthogonal().normalized()
	for i in range(segs + 1):
		var t: float = float(i) / segs
		var p: Vector2 = from.lerp(to, t)
		if i > 0 and i < segs:
			p += normal * randf_range(-14.0, 14.0)
		fx._points.append(p)
	if fx._points.size() >= 4:
		var mid: Vector2 = fx._points[fx._points.size() / 2]
		var bend: Vector2 = (to - from).normalized().rotated(randf_range(-0.9, 0.9)) * randf_range(26.0, 48.0)
		fx._branch.append(mid)
		fx._branch.append(mid + bend * 0.55 + normal * randf_range(-8.0, 8.0))
		fx._branch.append(mid + bend)
	parent.add_child(fx)
	PixelFX.spawn(parent, "zap-hit", to, {
		"scale": Vector2(0.85, 0.85),
		"modulate": Color(0.95, 1.35, 1.75, 1.0),
		"speed_scale": 1.6,
		"z_index": 8,
	})
	LightUtil.flash_light(parent, to, color, 1.1, 1.8, 0.16)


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
	draw_polyline(_points, Color(_color.r, _color.g, _color.b, 0.45 * a), 9.0)
	draw_polyline(_points, Color(1, 1, 1, a), 2.5)
	if _branch.size() >= 2:
		draw_polyline(_branch, Color(_color.r, _color.g, _color.b, 0.35 * a), 4.5)
		draw_polyline(_branch, Color(1, 1, 1, 0.85 * a), 1.4)

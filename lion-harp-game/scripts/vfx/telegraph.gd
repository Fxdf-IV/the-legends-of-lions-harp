# scripts/vfx/telegraph.gd
# Antecipação de ataque no chão em blend aditivo HDR. A área desenhada é exatamente a área de dano.
class_name Telegraph
extends Node2D

var shape: String = "circle"   # "circle" | "line"
var radius: float = 80.0
var line_to: Vector2 = Vector2.ZERO   # deslocamento local do fim da linha
var width: float = 60.0
var duration: float = 1.0
var color: Color = Color(1.0, 0.2, 0.15)
var _t: float = 0.0


static func spawn_circle(parent: Node, pos: Vector2, p_radius: float, p_duration: float, p_color: Color = Color(1.0, 0.2, 0.15)) -> Telegraph:
	var t := Telegraph.new()
	t.shape = "circle"
	t.position = pos
	t.radius = p_radius
	t.duration = p_duration
	t.color = p_color
	t.z_index = -1
	t.self_modulate = Color(1.85, 1.85, 1.85)
	t.material = EnvUtil.additive_material()
	parent.add_child(t)
	if p_radius >= 80.0:
		var sc: float = clampf(p_radius / 75.0, 0.9, 2.0)
		PixelFX.spawn(parent, "magic-circle-cast", pos + Vector2(0, 12), {
			"scale": Vector2(sc, sc * 0.65),
			"modulate": Color(p_color.r * 1.1, p_color.g * 1.1, p_color.b * 1.1, 0.55),
			"speed_scale": clampf(3.8 / maxf(p_duration, 0.4), 1.2, 4.5),
			"z_index": -1,
		})
	return t


static func spawn_line(parent: Node, from: Vector2, to: Vector2, p_width: float, p_duration: float, p_color: Color = Color(1.0, 0.2, 0.15)) -> Telegraph:
	var t := Telegraph.new()
	t.shape = "line"
	t.position = from
	t.line_to = to - from
	t.width = p_width
	t.duration = p_duration
	t.color = p_color
	t.z_index = -1
	t.self_modulate = Color(1.85, 1.85, 1.85)
	t.material = EnvUtil.additive_material()
	parent.add_child(t)
	return t


func _process(delta: float) -> void:
	_t += delta
	if _t > duration + 0.12:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var hc: bool = bool(SaveManager.get_setting("high_contrast"))
	var draw_col: Color = Color(1.0, 0.86, 0.14) if hc else color
	var k: float = clampf(_t / duration, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_t * 18.0)
	var edge: Color = Color(draw_col.r, draw_col.g, draw_col.b, 0.65 + 0.35 * pulse)
	var fill: Color = Color(draw_col.r, draw_col.g, draw_col.b, 0.14)
	var fill2: Color = Color(draw_col.r, draw_col.g, draw_col.b, 0.38)
	var edge_width: float = 4.0 if hc else 3.0
	var line_width: float = 4.0 if hc else 2.5
	if shape == "line":
		var dir: Vector2 = line_to.normalized()
		var side: Vector2 = dir.orthogonal() * width * 0.5
		var outer := PackedVector2Array([side, line_to + side, line_to - side, -side])
		draw_colored_polygon(outer, fill)
		var inner_end: Vector2 = line_to * k
		var inner := PackedVector2Array([side, inner_end + side, inner_end - side, -side])
		draw_colored_polygon(inner, fill2)
		draw_polyline(PackedVector2Array([side, line_to + side, line_to - side, -side, side]), edge, line_width)
		if hc:
			draw_polyline(PackedVector2Array([side, line_to + side, line_to - side, -side, side]), Color(1.0, 1.0, 1.0, 0.9), 1.8)
	else:
		draw_circle(Vector2.ZERO, radius, fill)
		draw_circle(Vector2.ZERO, radius * k, fill2)
		draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 40, Color(1.0, 0.9, 0.8, 0.55), 1.5)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, edge, edge_width)
		if hc:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.9), 1.8)

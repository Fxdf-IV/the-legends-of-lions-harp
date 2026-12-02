# scripts/vfx/slash_fx.gd
# Rastro do golpe desenhado com a mesma geometria usada no acerto (arco ou estocada),
# para que "o golpe visto" coincida com "o golpe aplicado".
class_name SlashFX
extends Node2D

var shape: String = "arc"      # "arc" | "thrust" | "spin"
var facing: float = 0.0        # ângulo central em radianos
var arc: float = PI * 0.66     # abertura total do arco
var radius: float = 100.0
var color: Color = Color.WHITE
var life: float = 0.18
var _t: float = 0.0


static func spawn(parent: Node, pos: Vector2, p_shape: String, p_facing: float, p_arc: float, p_radius: float, p_color: Color) -> SlashFX:
	var fx := SlashFX.new()
	fx.shape = p_shape
	fx.facing = p_facing
	fx.arc = p_arc
	fx.radius = p_radius
	fx.color = p_color
	fx.position = pos
	fx.z_index = 5
	fx.self_modulate = Color(1.9, 1.9, 1.9)
	parent.add_child(fx)
	return fx


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k: float = clampf(_t / life, 0.0, 1.0)
	var a: float = 1.0 - k
	var c: Color = Color(color.r, color.g, color.b, 0.75 * a)
	var c_soft: Color = Color(color.r, color.g, color.b, 0.22 * a)
	match shape:
		"thrust":
			var dir: Vector2 = Vector2.from_angle(facing)
			var side: Vector2 = dir.orthogonal()
			var tip: Vector2 = dir * radius
			var base_w: float = 14.0 * (1.0 - k * 0.5)
			var pts := PackedVector2Array([side * base_w + dir * 20.0, tip, -side * base_w + dir * 20.0])
			draw_colored_polygon(pts, c_soft)
			draw_line(dir * 20.0, tip, c, 4.0 * a + 1.0)
		"spin":
			draw_arc(Vector2.ZERO, radius * (0.75 + 0.25 * k), 0.0, TAU, 48, c, 10.0 * a + 2.0)
			draw_circle(Vector2.ZERO, radius * (0.75 + 0.25 * k), c_soft)
		_:
			var start: float = facing - arc * 0.5
			var end: float = facing + arc * 0.5
			var r: float = radius * (0.85 + 0.15 * k)
			draw_arc(Vector2.ZERO, r, start, end, 24, c, 9.0 * a + 2.0)
			draw_arc(Vector2.ZERO, r * 0.72, start, end, 24, c_soft, 16.0 * a + 2.0)

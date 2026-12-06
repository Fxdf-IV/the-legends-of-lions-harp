# scripts/vfx/blade_trail.gd
# Arco/ribbon procedural por shader ancorado no alcance real da hitbox do golpe.
# Diferencia Aço, Fogo (chamas), Raio (zigue-zague) e Plasma (vórtice) por forma e movimento.
class_name BladeTrailFX
extends Node2D

const SHADER: Shader = preload("res://assets/shaders/blade_trail.gdshader")

var _mat: ShaderMaterial = null
var _poly: Polygon2D = null
var _tw: Tween = null


static func _build_material(color: Color, element: String, sweep_dir: float, is_crit: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var elem_mode: int = 0
	var core := Color(1.0, 0.98, 0.92, 1.0)
	var edge := color
	match element:
		"fire":
			elem_mode = 1
			core = Color(1.0, 0.92, 0.65, 1.0)
			edge = Color(1.0, 0.42, 0.12, 1.0)
		"lightning":
			elem_mode = 2
			core = Color(0.92, 0.98, 1.0, 1.0)
			edge = Color(0.42, 0.78, 1.0, 1.0)
		"plasma":
			elem_mode = 3
			core = Color(1.0, 0.85, 1.0, 1.0)
			edge = Color(0.85, 0.28, 1.0, 1.0)
		"ice", "frost_thunder":
			elem_mode = 4
			core = Color(0.92, 1.0, 1.0, 1.0)
			edge = Color(0.38, 0.90, 1.0, 1.0)
		"poison", "acid_venom":
			elem_mode = 5
			core = Color(0.88, 1.0, 0.72, 1.0)
			edge = Color(0.42, 0.92, 0.26, 1.0)
	if is_crit and element == "":
		core = Color(1.0, 0.95, 0.65, 1.0)
		edge = Color(1.0, 0.68, 0.22, 1.0)

	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("element_mode", elem_mode)
	mat.set_shader_parameter("sweep_dir", sweep_dir)
	mat.set_shader_parameter("crit_boost", 1.0 if is_crit else 0.0)
	mat.set_shader_parameter("core_color", core)
	mat.set_shader_parameter("edge_color", edge)
	return mat


static func spawn(
	parent: Node,
	origin: Vector2,
	facing: float,
	arc_angle: float,
	inner_r: float,
	outer_r: float,
	color: Color,
	element: String = "",
	sweep_dir: float = 1.0,
	duration: float = 0.19,
	is_crit: bool = false,
	y_squash: float = 0.74
) -> BladeTrailFX:
	if parent == null or not is_instance_valid(parent):
		return null
	var fx := BladeTrailFX.new()
	fx.position = origin
	fx.z_index = 6

	var poly := Polygon2D.new()
	var segs: int = maxi(16, int(ceil(arc_angle / 0.12)))
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var start_a: float = facing - arc_angle * 0.5
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = start_a + arc_angle * t
		var dir_v := Vector2(cos(a), sin(a) * y_squash)
		pts.append(dir_v * inner_r)
		uvs.append(Vector2(t, 0.0))
	for i in range(segs, -1, -1):
		var t: float = float(i) / float(segs)
		var a: float = start_a + arc_angle * t
		var dir_v := Vector2(cos(a), sin(a) * y_squash)
		pts.append(dir_v * outer_r)
		uvs.append(Vector2(t, 1.0))

	poly.polygon = pts
	poly.uv = uvs

	var mat: ShaderMaterial = _build_material(color, element, sweep_dir, is_crit)
	poly.material = mat
	fx._poly = poly
	fx._mat = mat
	fx.add_child(poly)
	parent.add_child(fx)

	var tw: Tween = fx.create_tween()
	fx._tw = tw
	tw.tween_method(fx._set_progress, 0.0, 1.0, maxf(duration, 0.08)).set_ease(Tween.EASE_OUT)
	tw.tween_callback(fx.queue_free)
	return fx


static func spawn_lance(
	parent: Node,
	origin: Vector2,
	facing: float,
	length: float,
	half_width: float,
	color: Color,
	element: String = "",
	duration: float = 0.20,
	is_crit: bool = false
) -> BladeTrailFX:
	if parent == null or not is_instance_valid(parent):
		return null
	var fx := BladeTrailFX.new()
	fx.position = origin
	fx.z_index = 6

	var mat: ShaderMaterial = _build_material(color, element, 1.0, is_crit)
	var dir := Vector2.from_angle(facing)
	var perp := Vector2(-dir.y, dir.x)
	var segs := 14

	for side in [-1.0, 1.0]:
		var poly := Polygon2D.new()
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			pts.append(dir * (length * t))
			uvs.append(Vector2(t, 0.82))
		for i in range(segs, -1, -1):
			var t: float = float(i) / float(segs)
			var w_f: float = (0.14 + 0.86 * pow(t / 0.68, 0.75)) if t <= 0.68 else pow(maxf(0.0, (1.0 - t) / 0.32), 0.85)
			pts.append(dir * (length * t) + perp * (side * half_width * w_f))
			uvs.append(Vector2(t, 0.16))
		poly.polygon = pts
		poly.uv = uvs
		poly.material = mat
		if fx._poly == null:
			fx._poly = poly
		fx.add_child(poly)

	fx._mat = mat
	parent.add_child(fx)

	var tw: Tween = fx.create_tween()
	fx._tw = tw
	tw.tween_method(fx._set_progress, 0.0, 1.0, maxf(duration, 0.08)).set_ease(Tween.EASE_OUT)
	tw.tween_callback(fx.queue_free)
	return fx


func _set_progress(v: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", v)


func _exit_tree() -> void:
	if _tw != null and is_instance_valid(_tw):
		_tw.kill()
		_tw = null

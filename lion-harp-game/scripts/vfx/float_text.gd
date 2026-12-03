# scripts/vfx/float_text.gd
# Número/texto flutuante (dano, cura, crítico).
class_name FloatText
extends Node2D

static var _pool: Array[FloatText] = []


static func clear_pool() -> void:
	for ft in _pool:
		if is_instance_valid(ft):
			ft.queue_free()
	_pool.clear()

var _label: Label
var _t: float = 0.0
var _life: float = 0.7
var _vel: Vector2 = Vector2(0, -60)


static func spawn(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 18) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ft: FloatText = null
	while not _pool.is_empty():
		var cand: FloatText = _pool.pop_back()
		if is_instance_valid(cand):
			ft = cand
			break
	if ft == null:
		ft = FloatText.new()
		ft._label = Label.new()
		ft._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ft._label.self_modulate = Color(2.0, 2.0, 2.0)
		ft._label.size = Vector2(120, 30)
		ft._label.position = Vector2(-60, -15)
		ft.add_child(ft._label)

	ft.position = pos + Vector2(randf_range(-10, 10), 0)
	ft.z_index = 50
	ft.rotation = 0.0
	ft.modulate = Color(1, 1, 1, 1)
	ft._t = 0.0
	ft._life = 0.7
	ft._vel = Vector2(0, -60)
	ft.visible = true
	parent.add_child(ft)
	ft._setup(text, color, size)
	ft.set_process(true)


func _setup(text: String, color: Color, size: int) -> void:
	_label.text = text
	_label.add_theme_font_size_override("font_size", size)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05))
	_label.add_theme_constant_override("outline_size", 5)
	_vel.x = randf_range(-20, 20)
	# Pop de entrada (escala com rebote); críticos maiores, inclinados e mais demorados
	var big: bool = size >= 22
	scale = Vector2.ONE * (1.8 if big else 1.35)
	if big:
		rotation = randf_range(-0.14, 0.14)
		_life = 0.9
		_vel.y = -85.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * (1.12 if big else 1.0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	position += _vel * delta
	_vel.y += 90.0 * delta
	modulate.a = clampf(1.0 - (_t - _life * 0.5) / (_life * 0.5), 0.0, 1.0)
	if _t >= _life:
		_release()


func _release() -> void:
	set_process(false)
	if get_parent() != null:
		get_parent().remove_child(self)
	if _pool.size() < 96:
		_pool.append(self)
	else:
		queue_free()

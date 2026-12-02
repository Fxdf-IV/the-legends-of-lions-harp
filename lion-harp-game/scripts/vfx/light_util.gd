# scripts/vfx/light_util.gd
# Utilitários de iluminação 2D (texturas radiais geradas em código, sem asset externo).
class_name LightUtil
extends RefCounted

static var _cached: GradientTexture2D = null


static func radial_texture() -> GradientTexture2D:
	if _cached != null:
		return _cached
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_cached = t
	return t


static func make_light(color: Color, energy: float, scale: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = radial_texture()
	l.color = color
	l.energy = energy
	l.texture_scale = scale
	l.shadow_enabled = false
	return l

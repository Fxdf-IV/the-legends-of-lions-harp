# scripts/vfx/light_util.gd
# Utilitários de iluminação 2D (textura radial suave, sombras e flashes pontuais).
class_name LightUtil
extends RefCounted

static var _cached: ImageTexture = null


static func clear_cache() -> void:
	_cached = null


static func radial_texture() -> ImageTexture:
	if _cached != null:
		return _cached
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = sz * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (x + 0.5 - half) / half
			var dy: float = (y + 0.5 - half) / half
			var d: float = clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var falloff: float = pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(falloff, falloff, falloff, falloff))
	_cached = ImageTexture.create_from_image(img)
	return _cached


static func make_light(color: Color, energy: float, scale: float, shadows: bool = false) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = radial_texture()
	l.color = color
	l.energy = energy
	l.texture_scale = scale
	l.shadow_enabled = shadows
	if shadows:
		l.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
		l.shadow_filter_smooth = 2.5
		l.shadow_color = Color(0.02, 0.01, 0.04, 0.68)
	return l


static func flash_light(parent: Node, pos: Vector2, color: Color, energy: float = 1.4, scale: float = 2.2, duration: float = 0.24) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if not bool(SaveManager.get_setting("flashes")):
		energy *= 0.35
	var l: PointLight2D = make_light(color, energy, scale, false)
	l.position = pos
	parent.add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "energy", 0.0, duration)
	tw.tween_callback(l.queue_free)

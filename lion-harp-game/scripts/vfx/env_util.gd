# scripts/vfx/env_util.gd
# Utilitários HD-2D para Godot 4.6 Forward+: WorldEnvironment (Bloom/Tonemap),
# geração automática de Normal Maps para CanvasTexture, sombras, shaders e partículas.
class_name EnvUtil
extends RefCounted

static var _normal_cache: Dictionary = {}
static var _shadow_tex: ImageTexture = null
static var _add_mat: CanvasItemMaterial = null
static var _unshaded_mat: CanvasItemMaterial = null
static var _pixel_tex: ImageTexture = null
static var _entity_shader: Shader = null
static var _weapon_shader: Shader = null
static var _vignette_shader: Shader = null
static var _dof_shader: Shader = null
static var _cast_shadow_shader: Shader = null


static func clear_cache() -> void:
	_normal_cache.clear()
	_shadow_tex = null
	_add_mat = null
	_unshaded_mat = null
	_pixel_tex = null
	_entity_shader = null
	_weapon_shader = null
	_vignette_shader = null
	_dof_shader = null
	_cast_shadow_shader = null


static func add_world_environment(parent: Node, bloom: float = 0.12, intensity: float = 0.62, threshold: float = 1.18) -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = threshold
	env.glow_intensity = intensity
	env.glow_strength = 0.88
	env.glow_bloom = bloom
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.55)
	env.set_glow_level(1, 0.85)
	env.set_glow_level(2, 0.42)
	env.set_glow_level(3, 0.18)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.10
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	return we


static func add_atmospheric_vignette(parent: Node, strength: float = 0.36, tint: Color = Color(0.02, 0.01, 0.04)) -> CanvasLayer:
	if _vignette_shader == null:
		_vignette_shader = load("res://assets/shaders/ambient_vignette.gdshader")
	var layer := CanvasLayer.new()
	layer.layer = 5
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _vignette_shader != null:
		var mat := ShaderMaterial.new()
		mat.shader = _vignette_shader
		mat.set_shader_parameter("strength", strength)
		mat.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, 1.0))
		rect.material = mat
	else:
		rect.color = Color(0, 0, 0, 0)
	layer.add_child(rect)
	parent.add_child(layer)
	return layer


static func normal_canvas_tex(albedo: Texture2D, strength: float = 2.6) -> Texture2D:
	if albedo == null:
		return null
	var key: String = "%s:%.2f" % [albedo.resource_path, strength]
	if _normal_cache.has(key):
		return _normal_cache[key]
	var img: Image = albedo.get_image()
	if img == null:
		return albedo
	var copy: Image = img.duplicate()
	if copy.is_compressed():
		copy.decompress()
	if copy.get_format() != Image.FORMAT_RGBA8:
		copy.convert(Image.FORMAT_RGBA8)
	var w: int = copy.get_width()
	var h: int = copy.get_height()
	if w < 2 or h < 2:
		return albedo
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c: Color = copy.get_pixel(x, y)
			lum[y * w + x] = (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * c.a
	var nimg := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ym: int = (y - 1 + h) % h
		var yp: int = (y + 1) % h
		for x in range(w):
			var xm: int = (x - 1 + w) % w
			var xp: int = (x + 1) % w
			var dx: float = (lum[y * w + xp] - lum[y * w + xm]) * strength
			var dy: float = (lum[yp * w + x] - lum[ym * w + x]) * strength
			var n: Vector3 = Vector3(-dx, -dy, 1.0).normalized()
			nimg.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	var ntex: ImageTexture = ImageTexture.create_from_image(nimg)
	var ct := CanvasTexture.new()
	ct.diffuse_texture = albedo
	ct.normal_texture = ntex
	ct.specular_color = Color(0.28, 0.28, 0.34, 1.0)
	ct.specular_shininess = 0.25
	_normal_cache[key] = ct
	return ct


static func shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = sz * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (x + 0.5 - half) / half
			var dy: float = (y + 0.5 - half) / half
			var d: float = clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var a: float = pow(1.0 - d, 1.8) * 0.92
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func make_shadow(radius: float, alpha: float = 0.5) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = shadow_texture()
	var sc: float = radius / 32.0
	s.scale = Vector2(sc, sc * 0.42)
	s.modulate = Color(1, 1, 1, alpha)
	s.z_index = -1
	s.material = unshaded_material()
	return s


static func additive_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _add_mat


static func unshaded_material() -> CanvasItemMaterial:
	if _unshaded_mat == null:
		_unshaded_mat = CanvasItemMaterial.new()
		_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded_mat


static func pixel_particle_tex() -> ImageTexture:
	if _pixel_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	return _pixel_tex


static func make_embers(color_a: Color, color_b: Color, amount: int = 16, box: Vector2 = Vector2(28, 12), rise: float = 38.0, life: float = 1.6) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = pixel_particle_tex()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life * 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = box
	p.direction = Vector2(0, -1)
	p.spread = 28.0
	p.gravity = Vector2(0, -12.0)
	p.initial_velocity_min = rise * 0.55
	p.initial_velocity_max = rise * 1.25
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.35
	var g := Gradient.new()
	g.set_color(0, Color(color_a.r, color_a.g, color_a.b, 0.0))
	g.add_point(0.18, Color(color_a.r, color_a.g, color_a.b, color_a.a))
	g.add_point(0.75, Color(color_b.r, color_b.g, color_b.b, color_b.a))
	g.set_color(1, Color(color_b.r, color_b.g, color_b.b, 0.0))
	p.color_ramp = g
	p.material = additive_material()
	p.z_index = 4
	return p


static func make_dust_burst(parent: Node, pos: Vector2, dir: Vector2, color: Color = Color(0.78, 0.74, 0.68, 0.65), amount: int = 8) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.texture = pixel_particle_tex()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.35
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = dir.normalized() if dir.length_squared() > 0.01 else Vector2(0, -1)
	p.spread = 55.0
	p.gravity = Vector2(0, 40.0)
	p.initial_velocity_min = 35.0
	p.initial_velocity_max = 95.0
	p.damping_min = 90.0
	p.damping_max = 140.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	p.z_index = 3
	parent.add_child(p)
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(p.queue_free)


static func add_hd2d_tilt_shift(parent: Node, strength: float = 0.75) -> CanvasLayer:
	if _dof_shader == null:
		_dof_shader = load("res://assets/shaders/hd2d_tilt_shift.gdshader")
	var layer := CanvasLayer.new()
	layer.layer = 4
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dof_shader != null:
		var mat := ShaderMaterial.new()
		mat.shader = _dof_shader
		mat.set_shader_parameter("blur_strength", strength)
		rect.material = mat
	layer.add_child(rect)
	layer.add_to_group("hd2d_dof_layer")
	parent.add_child(layer)
	var dof_setting: Variant = SaveManager.get_setting("hd2d_dof")
	layer.visible = bool(dof_setting) if dof_setting != null else true
	return layer


static func refresh_hd2d_dof(tree: SceneTree) -> void:
	if tree == null:
		return
	var dof_setting: Variant = SaveManager.get_setting("hd2d_dof")
	var on: bool = bool(dof_setting) if dof_setting != null else true
	for layer in tree.get_nodes_in_group("hd2d_dof_layer"):
		if is_instance_valid(layer):
			layer.visible = on


static func make_entity_material() -> ShaderMaterial:
	if _entity_shader == null:
		_entity_shader = load("res://assets/shaders/entity_fx.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _entity_shader
	return mat


static func make_weapon_material() -> ShaderMaterial:
	if _weapon_shader == null:
		_weapon_shader = load("res://assets/shaders/weapon_infusion.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _weapon_shader
	return mat


static func make_cast_shadow_material(alpha: float = 0.40, blur_px: float = 2.2) -> ShaderMaterial:
	if _cast_shadow_shader == null:
		_cast_shadow_shader = load("res://assets/shaders/hd2d_cast_shadow.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _cast_shadow_shader
	mat.set_shader_parameter("frame_uv_bounds", Vector2(0.0, 1.0))
	mat.set_shader_parameter("shadow_color", Color(0.03, 0.02, 0.06, alpha))
	mat.set_shader_parameter("blur_px", blur_px)
	return mat


static func make_prop_cast_shadow(texture: Texture2D, tex_scale: float = 1.0, offset_y_factor: float = 0.5, alpha: float = 0.38) -> Sprite2D:
	if texture == null:
		return null
	var cs := Sprite2D.new()
	cs.texture = texture
	cs.z_index = -1
	cs.centered = true
	cs.offset = Vector2(0, -texture.get_height() * offset_y_factor)
	cs.position = Vector2(-11.0, 4.0)
	cs.skew = -0.58
	cs.scale = Vector2(tex_scale * 1.04, tex_scale * 0.46)
	cs.material = make_cast_shadow_material(alpha, 2.2)
	return cs


static func add_hd2d_directional_light(parent: Node, color: Color, energy: float, height: float = 0.40, rot_deg: float = 38.0, cast_shadows: bool = true) -> DirectionalLight2D:
	var dl := DirectionalLight2D.new()
	dl.color = color
	dl.energy = energy
	dl.height = height
	dl.rotation_degrees = rot_deg
	dl.shadow_enabled = cast_shadows
	if cast_shadows:
		dl.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		dl.shadow_filter_smooth = 2.8
		dl.shadow_color = Color(0.04, 0.03, 0.07, 0.46)
	parent.add_child(dl)
	return dl

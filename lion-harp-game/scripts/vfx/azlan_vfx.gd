# scripts/vfx/azlan_vfx.gd
# Biblioteca de VFX do Herói #01 Azlan (Guerreiro Leão):
# Aura de fumaça/calor ascendente da Forma Bestial ("Desafiando a Morte"),
# rugido de transformação, fagulhas de garra rubi/solar e brilho metálico azul-aço.
class_name AzlanVFX
extends RefCounted

const SHADER_BEAST_AURA: Shader = preload("res://assets/shaders/beast_rage_aura.gdshader")

# Paleta canônica do Guia Visual de Azlan (docs/GUIA_DESIGN_PERSONAGENS.md §3)
const COL_SOLAR_MANE := Color(0.831, 0.576, 0.318, 1.0)    # #D49351
const COL_RUBY_CORE := Color(0.910, 0.090, 0.075, 1.0)     # #E81713
const COL_RUBY_MID := Color(0.722, 0.078, 0.078, 1.0)      # #B81414
const COL_BURGUNDY_SMOKE := Color(0.451, 0.133, 0.157, 1.0)# #732228
const COL_IVORY_CLAW := Color(0.929, 0.902, 0.839, 1.0)    # #EDE6D6
const COL_STEEL_CYAN := Color(0.282, 0.847, 0.886, 1.0)    # #48D8E2

static func _make_quad_texture() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


static func _get_ember_texture() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for y in range(1, 3):
		for x in range(1, 3):
			img.set_pixel(x, y, Color.WHITE)
	img.set_pixel(1, 0, Color(1, 1, 1, 0.55))
	img.set_pixel(2, 3, Color(1, 1, 1, 0.55))
	return ImageTexture.create_from_image(img)


static func create_beast_aura(body_pivot: Node2D) -> Dictionary:
	if body_pivot == null or not is_instance_valid(body_pivot):
		return {}

	var quad_tex: ImageTexture = _make_quad_texture()

	# Halo quente suave no chão (substitui o antigo arco plano estático em _draw)
	var ground_glow := Sprite2D.new()
	ground_glow.name = "BeastGroundGlow"
	ground_glow.texture = LightUtil.radial_texture()
	ground_glow.position = Vector2(0.0, -3.0)
	ground_glow.scale = Vector2(1.42, 0.54)
	ground_glow.z_index = -2
	ground_glow.material = EnvUtil.additive_material()
	ground_glow.modulate = Color(COL_RUBY_CORE.r, 0.16, 0.10, 0.0)
	ground_glow.visible = false
	body_pivot.add_child(ground_glow)

	# Camada traseira da fumaça quente de raiva (envolvente atrás de ombros e juba)
	var back_mat := ShaderMaterial.new()
	back_mat.shader = SHADER_BEAST_AURA
	back_mat.set_shader_parameter("intensity", 0.0)
	back_mat.set_shader_parameter("front_layer", 0.0)
	back_mat.set_shader_parameter("speed_scale", 1.15)
	var back_aura := Sprite2D.new()
	back_aura.name = "BeastBackAura"
	back_aura.texture = quad_tex
	back_aura.position = Vector2(0.0, -68.0)
	back_aura.scale = Vector2(31.0, 36.5) # ~124x146 px em torno da silhueta de 99 px
	back_aura.z_index = -1
	back_aura.material = back_mat
	back_aura.visible = false
	body_pivot.add_child(back_aura)

	# Camada frontal etérea (filetes translúcidos subindo pela borda dos ombros e juba)
	var front_mat := ShaderMaterial.new()
	front_mat.shader = SHADER_BEAST_AURA
	front_mat.set_shader_parameter("intensity", 0.0)
	front_mat.set_shader_parameter("front_layer", 1.0)
	front_mat.set_shader_parameter("speed_scale", 1.38)
	var front_wisps := Sprite2D.new()
	front_wisps.name = "BeastFrontWisps"
	front_wisps.texture = quad_tex
	front_wisps.position = Vector2(0.0, -68.0)
	front_wisps.scale = Vector2(28.0, 34.0) # ~112x136 px
	front_wisps.z_index = 2
	front_wisps.material = front_mat
	front_wisps.visible = false
	body_pivot.add_child(front_wisps)

	# Partículas suaves de vapor/fumaça quente saindo das ombreiras e juba
	var smoke_puffs := CPUParticles2D.new()
	smoke_puffs.name = "BeastSmokePuffs"
	smoke_puffs.texture = LightUtil.radial_texture()
	smoke_puffs.position = Vector2(0.0, -56.0)
	smoke_puffs.z_index = -1
	smoke_puffs.amount = 18
	smoke_puffs.lifetime = 0.72
	smoke_puffs.preprocess = 0.0
	smoke_puffs.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke_puffs.emission_rect_extents = Vector2(26.0, 22.0)
	smoke_puffs.direction = Vector2(0.0, -1.0)
	smoke_puffs.spread = 28.0
	smoke_puffs.gravity = Vector2(0.0, -48.0)
	smoke_puffs.initial_velocity_min = 14.0
	smoke_puffs.initial_velocity_max = 32.0
	smoke_puffs.scale_amount_min = 0.18
	smoke_puffs.scale_amount_max = 0.42
	smoke_puffs.emitting = false
	var smoke_grad := Gradient.new()
	smoke_grad.colors = PackedColorArray([
		Color(COL_RUBY_CORE.r, COL_RUBY_CORE.g, COL_RUBY_CORE.b, 0.0),
		Color(COL_RUBY_MID.r, COL_RUBY_MID.g, COL_RUBY_MID.b, 0.28),
		Color(COL_BURGUNDY_SMOKE.r, COL_BURGUNDY_SMOKE.g, COL_BURGUNDY_SMOKE.b, 0.16),
		Color(COL_BURGUNDY_SMOKE.r, COL_BURGUNDY_SMOKE.g, COL_BURGUNDY_SMOKE.b, 0.0),
	])
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	smoke_puffs.color_ramp = smoke_grad
	body_pivot.add_child(smoke_puffs)

	# Fagulhas/brasas finas de raiva subindo pela juba solar e antebraços
	var embers := CPUParticles2D.new()
	embers.name = "BeastRageEmbers"
	embers.texture = _get_ember_texture()
	embers.position = Vector2(0.0, -50.0)
	embers.z_index = 2
	embers.amount = 20
	embers.lifetime = 0.85
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(28.0, 26.0)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 24.0
	embers.gravity = Vector2(0.0, -34.0)
	embers.initial_velocity_min = 24.0
	embers.initial_velocity_max = 54.0
	embers.scale_amount_min = 0.75
	embers.scale_amount_max = 1.45
	embers.emitting = false
	var ember_grad := Gradient.new()
	ember_grad.colors = PackedColorArray([
		Color(COL_SOLAR_MANE.r, COL_SOLAR_MANE.g, COL_SOLAR_MANE.b, 0.95),
		Color(COL_RUBY_CORE.r, COL_RUBY_CORE.g, COL_RUBY_CORE.b, 0.90),
		Color(COL_BURGUNDY_SMOKE.r, COL_BURGUNDY_SMOKE.g, COL_BURGUNDY_SMOKE.b, 0.0),
	])
	ember_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	embers.color_ramp = ember_grad
	body_pivot.add_child(embers)

	return {
		"ground_glow": ground_glow,
		"back_aura": back_aura,
		"front_wisps": front_wisps,
		"back_mat": back_mat,
		"front_mat": front_mat,
		"smoke_puffs": smoke_puffs,
		"embers": embers,
		"intensity": 0.0,
		"roar_boost": 0.0,
		"trail": Vector2.ZERO,
	}


static func pulse_beast_roar(ctx: Dictionary, strength: float = 1.0) -> void:
	if ctx.is_empty():
		return
	ctx["roar_boost"] = maxf(float(ctx.get("roar_boost", 0.0)), clampf(strength, 0.0, 1.8))


static func update_beast_aura(ctx: Dictionary, delta: float, active: bool, velocity: Vector2) -> void:
	if ctx.is_empty():
		return
	var target_i: float = 1.0 if active else 0.0
	var rate: float = 5.0 if active else 2.8
	var cur_i: float = lerpf(float(ctx.get("intensity", 0.0)), target_i, minf(1.0, delta * rate))
	if not active and cur_i < 0.015:
		cur_i = 0.0
	ctx["intensity"] = cur_i

	var roar_b: float = maxf(0.0, float(ctx.get("roar_boost", 0.0)) - delta * 2.6)
	ctx["roar_boost"] = roar_b

	var raw_trail := Vector2(
		clampf(-velocity.x / 320.0, -1.2, 1.2),
		clampf(-velocity.y / 320.0, -0.8, 0.8)
	)
	var cur_trail: Vector2 = ctx.get("trail", Vector2.ZERO).lerp(raw_trail, minf(1.0, delta * 9.0))
	ctx["trail"] = cur_trail

	var visible_now: bool = cur_i > 0.01
	var back_aura: Sprite2D = ctx.get("back_aura")
	var front_wisps: Sprite2D = ctx.get("front_wisps")
	var ground_glow: Sprite2D = ctx.get("ground_glow")
	var back_mat: ShaderMaterial = ctx.get("back_mat")
	var front_mat: ShaderMaterial = ctx.get("front_mat")
	var smoke_puffs: CPUParticles2D = ctx.get("smoke_puffs")
	var embers: CPUParticles2D = ctx.get("embers")

	if back_aura != null:
		back_aura.visible = visible_now
	if front_wisps != null:
		front_wisps.visible = visible_now
	if ground_glow != null:
		ground_glow.visible = visible_now
		if visible_now:
			var pulse_t: float = Time.get_ticks_msec() * 0.001
			var breath: float = 0.88 + 0.12 * sin(pulse_t * 6.5) + roar_b * 0.25
			ground_glow.modulate = Color(COL_RUBY_CORE.r, 0.16, 0.10, 0.34 * cur_i * clampf(breath, 0.5, 1.4))
			var gs: float = 1.38 + 0.10 * sin(pulse_t * 5.2) + roar_b * 0.18
			ground_glow.scale = Vector2(gs, gs * 0.40)

	if back_mat != null:
		back_mat.set_shader_parameter("intensity", cur_i)
		back_mat.set_shader_parameter("roar_boost", roar_b)
		back_mat.set_shader_parameter("trail_offset", cur_trail)
	if front_mat != null:
		front_mat.set_shader_parameter("intensity", cur_i)
		front_mat.set_shader_parameter("roar_boost", roar_b * 0.8)
		front_mat.set_shader_parameter("trail_offset", cur_trail)

	if smoke_puffs != null:
		smoke_puffs.emitting = active
	if embers != null:
		embers.emitting = active


static func spawn_transformation_roar(parent: Node, pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	PixelFX.spawn(parent, "fire-ring", pos, {
		"scale": Vector2(1.05, 0.72),
		"modulate": Color(COL_RUBY_CORE.r * 1.25, 0.24, 0.16, 0.92),
		"speed_scale": 1.35,
		"z_index": 3,
	})
	PixelFX.spawn(parent, "soul-rise", pos + Vector2(0.0, -8.0), {
		"scale": Vector2(0.95, 1.05),
		"modulate": Color(1.22, 0.36, 0.24, 0.85),
		"speed_scale": 1.45,
		"z_index": 6,
	})
	BurstFX.spawn(parent, pos + Vector2(0.0, -44.0), COL_RUBY_CORE, 148.0, 26, true, 0.58, "hit-spark")
	BurstFX.spawn(parent, pos + Vector2(0.0, -48.0), COL_SOLAR_MANE, 92.0, 14, false, 0.42)
	LightUtil.flash_light(parent, pos + Vector2(0.0, -44.0), COL_RUBY_CORE, 1.35, 1.85, 0.26)


static func spawn_transformation_fade(parent: Node, pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	BurstFX.spawn(parent, pos + Vector2(0.0, -46.0), COL_BURGUNDY_SMOKE, 64.0, 14, false, 0.36)
	EnvUtil.make_dust_burst(parent, pos, Vector2.UP, Color(COL_BURGUNDY_SMOKE.r, COL_BURGUNDY_SMOKE.g, COL_BURGUNDY_SMOKE.b, 0.55), 8)


static func spawn_claw_impact(parent: Node, fx_pos: Vector2, shape: String, is_crit: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if shape == "claw_pounce":
		PixelFX.spawn(parent, "ground-slam", fx_pos, {
			"pivot_override": Vector2(144, 164),
			"scale": Vector2(0.92, 0.82),
			"modulate": Color(1.25, 0.38, 0.22, 0.95),
			"speed_scale": 1.95,
			"z_index": 5,
		})
		BurstFX.spawn(parent, fx_pos, COL_RUBY_CORE, 78.0, 16, true, 0.32, "hit-spark")
		LightUtil.flash_light(parent, fx_pos, COL_RUBY_CORE, 1.05, 1.45, 0.16)
	elif shape == "claw_cross":
		BurstFX.spawn(parent, fx_pos, COL_SOLAR_MANE if is_crit else COL_RUBY_CORE, 58.0, 12, false, 0.26, "hit-spark")
		LightUtil.flash_light(parent, fx_pos, COL_RUBY_CORE, 0.72, 1.15, 0.12)
	else:
		BurstFX.spawn(parent, fx_pos, COL_IVORY_CLAW if is_crit else COL_RUBY_MID, 38.0, 7, false, 0.20)


static func spawn_iron_pounce(parent: Node, tip_pos: Vector2, mid_pos: Vector2, facing_angle: float, length: float, lvl: int, is_ult: bool) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if is_ult:
		SlashFX.spawn(parent, tip_pos, "claw_cross", facing_angle, deg_to_rad(150.0), 120.0, Color(COL_RUBY_CORE.r, 0.32, 0.18))
		SlashFX.spawn(parent, tip_pos, "active_thrust", facing_angle, 0.0, length, COL_RUBY_CORE)
		BurstFX.spawn(parent, mid_pos, COL_SOLAR_MANE, 84.0 if lvl >= 3 else 56.0, 14, lvl >= 3, 0.32)
	else:
		SlashFX.spawn(parent, tip_pos, "active_thrust", facing_angle, 0.0, length, Color(1.0, 0.45, 0.3))
		if lvl >= 3:
			BurstFX.spawn(parent, mid_pos, COL_STEEL_CYAN.lerp(COL_SOLAR_MANE, 0.45), 72.0, 12, true, 0.32)

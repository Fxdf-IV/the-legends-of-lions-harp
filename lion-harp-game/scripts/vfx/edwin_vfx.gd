# scripts/vfx/edwin_vfx.gd
# Biblioteca central de VFX para Edwin (Mago de Magia Selvagem):
# conjuração violeta, Blink Arcano, Fluxo Arcano, Onda de Choque,
# 8 magias arcanas (GDD §6.2) e os 5 resultados do Surto de Magia Selvagem.
class_name EdwinVFX
extends RefCounted

const SHADER_MIRROR: Shader = preload("res://assets/shaders/arcane_mirror.gdshader")
const SHADER_GREASE: Shader = preload("res://assets/shaders/arcane_grease.gdshader")

const COL_WILD_VIOLET := Color(0.608, 0.427, 1.0, 1.0)    # #9B6DFF
const COL_WILD_LIGHT := Color(0.780, 0.651, 1.0, 1.0)     # #C7A6FF
const COL_WILD_CYAN := Color(0.514, 0.796, 0.831, 1.0)    # #83CBD4
const COL_FIRE := Color(0.933, 0.608, 0.333, 1.0)         # #EE9B55
const COL_CHILL := Color(0.420, 0.878, 0.745, 1.0)        # #6BE0BE

const PRISMATIC_COLORS: Array[Color] = [
	Color(0.91, 0.29, 0.37),
	Color(1.00, 0.54, 0.16),
	Color(1.00, 0.89, 0.42),
	Color(0.33, 0.73, 0.18),
	Color(0.36, 0.82, 0.73),
	Color(0.61, 0.43, 1.00),
	Color(0.95, 0.45, 0.88),
]


static func spawn_cast_flash(parent: Node, pos: Vector2, color: Color = COL_WILD_VIOLET, scale_mult: float = 0.72) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	PixelFX.spawn(parent, "wild-cast-orb", pos, {
		"scale": Vector2(scale_mult, scale_mult),
		"modulate": Color(color.r * 1.25, color.g * 1.25, color.b * 1.25, 0.95),
		"speed_scale": 1.65,
		"loop": false,
		"z_index": 7,
	})
	LightUtil.flash_light(parent, pos, color, 0.95, 1.4, 0.16)


static func spawn_blink(parent: Node, from_pos: Vector2, to_pos: Vector2, empowered: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sc: float = 1.15 if empowered else 0.92
	PixelFX.spawn(parent, "arcane-blink-burst", from_pos + Vector2(0, -24), {
		"scale": Vector2(sc, sc),
		"modulate": Color(1.1, 1.0, 1.35, 0.9),
		"speed_scale": 1.5,
		"z_index": 6,
	})
	PixelFX.spawn(parent, "arcane-blink-burst", to_pos + Vector2(0, -24), {
		"scale": Vector2(sc * 1.15, sc * 1.15),
		"modulate": Color(1.2, 1.25, 1.45, 1.0),
		"speed_scale": 1.35,
		"z_index": 7,
	})
	BladeTrailFX.spawn_lance(parent, from_pos + Vector2(0, -24), (to_pos - from_pos).angle(), maxf(from_pos.distance_to(to_pos), 40.0), 18.0, COL_WILD_VIOLET, "plasma", 0.18, empowered)
	BurstFX.spawn(parent, to_pos + Vector2(0, -22), COL_WILD_CYAN if empowered else COL_WILD_VIOLET, 76.0 if empowered else 54.0, 14, true, 0.30)


static func spawn_shockwave(parent: Node, pos: Vector2, radius: float = 165.0, empowered: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sc: float = clampf(radius / 52.0, 1.6, 3.6)
	PixelFX.spawn(parent, "arcane-shockwave", pos, {
		"scale": Vector2(sc, sc),
		"modulate": Color(1.4, 1.15, 1.6, 1.0) if empowered else Color(1.15, 1.15, 1.45, 0.95),
		"speed_scale": 1.25,
		"z_index": 5,
	})
	if empowered:
		PixelFX.spawn(parent, "wild-arcane-circle", pos, {
			"scale": Vector2(sc * 0.68, sc * 0.52),
			"modulate": Color(1.25, 1.05, 1.45, 0.85),
			"loop": false,
			"speed_scale": 1.8,
			"z_index": 4,
		})
	BurstFX.spawn(parent, pos + Vector2(0, -14), COL_WILD_LIGHT if empowered else COL_WILD_CYAN, radius, 26 if empowered else 18, true, 0.42)


static func spawn_spell_fx(parent: Node, spell_id: String, origin: Vector2, facing: float, target_pos: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dest: Vector2 = target_pos if target_pos != Vector2.ZERO else origin + Vector2.from_angle(facing) * 180.0
	match spell_id:
		"flame_dart":
			spawn_cast_flash(parent, origin, COL_FIRE, 0.65)
			BladeTrailFX.spawn_lance(parent, origin, facing, 145.0, 12.0, COL_FIRE, "fire", 0.16, is_crit)
			BurstFX.spawn(parent, dest, COL_FIRE, 46.0, 10, false, 0.28, "hit-spark")
		"arcane_missile":
			spawn_cast_flash(parent, origin, COL_WILD_VIOLET, 0.7)
			PixelFX.spawn(parent, "arcane-missile-bolt", origin, {
				"rotation": facing,
				"scale": Vector2(0.85, 0.85),
				"modulate": Color(1.3, 1.2, 1.4, 1.0),
				"speed_scale": 1.4,
				"z_index": 7,
			})
		"chromatic_orb":
			spawn_cast_flash(parent, origin, COL_WILD_LIGHT, 0.8)
			PixelFX.spawn(parent, "chromatic-orb", dest, {
				"scale": Vector2(1.2, 1.2),
				"loop": false,
				"speed_scale": 1.6,
				"z_index": 7,
			})
			BurstFX.spawn(parent, dest, COL_WILD_LIGHT, 78.0, 16, true, 0.34, "plasma-explosion")
		"glacial_ray":
			spawn_cast_flash(parent, origin, COL_WILD_CYAN, 0.72)
			PixelFX.spawn(parent, "glacial-spike-ray", origin, {
				"rotation": facing,
				"scale": Vector2(0.9, 0.9),
				"speed_scale": 1.65,
				"z_index": 6,
			})
			BladeTrailFX.spawn_lance(parent, origin, facing, 220.0, 20.0, COL_WILD_CYAN, "ice", 0.24, is_crit)
		"ember_cone":
			spawn_cast_flash(parent, origin, COL_FIRE, 0.78)
			BladeTrailFX.spawn(parent, origin, facing, deg_to_rad(88.0), 18.0, 140.0, COL_FIRE, "fire", 1.0, 0.24, is_crit, 0.9)
			BurstFX.spawn(parent, origin + Vector2.from_angle(facing) * 76.0, COL_FIRE, 84.0, 16, true, 0.32, "fire-ring")
		"arcane_bonfire":
			spawn_cast_flash(parent, origin, COL_FIRE, 0.75)
			PixelFX.spawn(parent, "arcane-bonfire", dest, {
				"scale": Vector2(1.15, 1.15),
				"loop": true,
				"z_index": 5,
			})
			PixelFX.spawn(parent, "wild-arcane-circle", dest, {
				"scale": Vector2(0.75, 0.56),
				"loop": false,
				"speed_scale": 1.5,
				"z_index": 4,
			})
		"galvanic_touch":
			spawn_cast_flash(parent, origin, COL_WILD_VIOLET, 0.8)
			LightningFX.spawn(parent, origin, dest, COL_WILD_CYAN)
			PixelFX.spawn(parent, "galvanic-chain", origin, {
				"rotation": facing,
				"scale": Vector2(0.8, 0.8),
				"speed_scale": 1.5,
				"z_index": 7,
			})
		"chill_touch":
			spawn_cast_flash(parent, origin, COL_CHILL, 0.7)
			PixelFX.spawn(parent, "chill-touch-impact", dest, {
				"scale": Vector2(0.85, 0.85),
				"speed_scale": 1.35,
				"z_index": 7,
			})
			BurstFX.spawn(parent, dest, COL_CHILL, 52.0, 12, true, 0.32)
		_:
			spawn_cast_flash(parent, origin, COL_WILD_VIOLET, 0.7)


static func spawn_wild_surge(parent: Node, outcome_id: String, pos: Vector2, facing: float = 0.0, opts: Dictionary = {}) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	match outcome_id:
		"meteor_swarm":
			var target: Vector2 = opts.get("target_pos", pos + Vector2.from_angle(facing) * 180.0)
			PixelFX.spawn(parent, "meteor-blast", target, {
				"scale": Vector2(1.05, 1.05),
				"speed_scale": 1.25,
				"z_index": 7,
			})
			BurstFX.spawn(parent, target, COL_FIRE, 110.0, 22, true, 0.45, "fire-ring")
		"prismatic_spray":
			PixelFX.spawn(parent, "wild-arcane-circle", pos, {
				"scale": Vector2(1.1, 0.82),
				"loop": false,
				"speed_scale": 1.4,
				"z_index": 4,
			})
			for i in range(7):
				var ang: float = facing + (float(i) - 3.0) * 0.22
				var col: Color = PRISMATIC_COLORS[i]
				BladeTrailFX.spawn_lance(parent, pos + Vector2(0, -22), ang, 310.0, 22.0, col, "plasma", 0.30, true)
				if i % 2 == 0:
					PixelFX.spawn(parent, "prismatic-spray-beam", pos + Vector2(0, -22), {
						"rotation": ang,
						"scale": Vector2(1.0, 0.9),
						"modulate": Color(col.r * 1.2, col.g * 1.2, col.b * 1.2, 0.92),
						"speed_scale": 1.5,
						"z_index": 7,
					})
		"spontaneous_ignition":
			PixelFX.spawn(parent, "wild-ignition", pos + Vector2(0, -18), {
				"scale": Vector2(1.65, 1.65),
				"speed_scale": 1.25,
				"z_index": 7,
			})
			BurstFX.spawn(parent, pos, COL_FIRE, 145.0, 28, true, 0.46, "fire-ring")
		"grease_and_missiles":
			var slick: Node2D = spawn_grease_puddle(parent, pos, float(opts.get("radius", 120.0)), float(opts.get("duration", 8.0)))
			if slick != null and opts.has("on_ignited"):
				slick.set_meta("on_ignited", opts["on_ignited"])
		"polymorph_dwarf":
			PixelFX.spawn(parent, "polymorph-poof", pos + Vector2(0, -26), {
				"scale": Vector2(1.75, 1.75),
				"speed_scale": 1.15,
				"z_index": 8,
			})
			PixelFX.spawn(parent, "wild-arcane-circle", pos, {
				"scale": Vector2(1.05, 0.78),
				"loop": false,
				"speed_scale": 1.4,
				"z_index": 5,
			})
			BurstFX.spawn(parent, pos + Vector2(0, -24), COL_WILD_LIGHT, 92.0, 20, true, 0.42)


static func spawn_grease_puddle(parent: Node, pos: Vector2, radius: float = 120.0, duration: float = 8.0) -> Node2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := Node2D.new()
	root.position = pos
	root.z_index = 1

	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var segs: int = 24
	for i in range(segs):
		var a: float = float(i) * TAU / float(segs)
		pts.append(Vector2(cos(a) * radius, sin(a) * radius * 0.72))
		uvs.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
	poly.polygon = pts
	poly.uv = uvs
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_GREASE
	poly.material = mat
	root.add_child(poly)

	var pfx: AnimatedSprite2D = PixelFX.spawn(root, "arcane-grease", Vector2.ZERO, {
		"scale": Vector2(radius / 54.0, radius / 54.0),
		"loop": true,
		"additive": false,
		"modulate": Color(1.0, 1.0, 1.0, 0.85),
		"z_index": 2,
	})
	parent.add_child(root)

	var tw: Tween = root.create_tween()
	tw.tween_interval(maxf(0.2, duration - 0.6))
	tw.tween_method(func(v: float):
		if is_instance_valid(mat):
			mat.set_shader_parameter("fade_alpha", v)
		if is_instance_valid(pfx):
			pfx.modulate.a = v * 0.85
	, 1.0, 0.0, 0.6)
	tw.tween_callback(root.queue_free)
	return root


static func make_mirror_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_MIRROR
	return mat

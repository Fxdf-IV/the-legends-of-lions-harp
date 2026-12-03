# scripts/vfx/slash_fx.gd
# Rastro do golpe: 100% PixelFX calibrado por movimento, direção 2.5D e cor de Infusão.
class_name SlashFX
extends RefCounted


static func spawn(parent: Node, pos: Vector2, p_shape: String, p_facing: float, p_arc: float, p_radius: float, p_color: Color, p_style: String = "", p_combo_index: int = 0) -> AnimatedSprite2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var dir: Vector2 = Vector2.from_angle(p_facing)
	var aim_left: bool = cos(p_facing) < -0.15
	var hdr_tint := Color(0.85 + p_color.r * 0.7, 0.85 + p_color.g * 0.7, 0.85 + p_color.b * 0.7, 1.0)

	match p_shape:
		"rapid_thrust":
			var sc: float = clampf(p_radius / 128.0, 1.0, 1.65)
			var fans: Array[float] = [-0.10, 0.10, 0.0]
			var ang_off: float = fans[p_combo_index % fans.size()]
			var flip_y: bool = (p_combo_index % 2 == 1) != aim_left
			return PixelFX.spawn(parent, "dagger-flurry", pos + dir * 24.0, {
				"rotation": p_facing + ang_off,
				"flip_v": flip_y,
				"offset_add": Vector2(4, -28 if flip_y else 28),
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.7,
				"z_index": 6,
			})
		"thrust", "thrust_long", "active_thrust":
			var is_heavy_thrust: bool = p_shape != "thrust"
			var sc: float = clampf(p_radius / 132.0, 0.95, 2.05) * (1.12 if is_heavy_thrust else 1.0)
			return PixelFX.spawn(parent, "thrust", pos + dir * 18.0, {
				"rotation": p_facing,
				"flip_v": aim_left,
				"offset_add": Vector2(0, -22 if aim_left else 22),
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint * (Color(1.2, 1.1, 1.0) if is_heavy_thrust else Color.WHITE),
				"speed_scale": 1.35 if p_shape == "thrust" else 1.22,
				"z_index": 6,
			})
		"spin", "spin_360":
			var sc: float = clampf(p_radius / 84.0, 1.15, 1.85)
			var spin_id: String = "spin-slash-axe" if p_style == "axe" else "spin-slash"
			return PixelFX.spawn(parent, spin_id, pos + Vector2(0, 18), {
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.25,
				"z_index": 6,
			})
		"claw_left", "claw_right":
			var sc: float = clampf(p_radius / 82.0, 1.15, 1.75)
			var flip_x: bool = aim_left if p_shape == "claw_left" else not aim_left
			var ground_pos := pos + Vector2(dir.x * (p_radius * 0.42), dir.y * (p_radius * 0.30) + 20.0)
			return PixelFX.spawn(parent, "claw-swipe", ground_pos, {
				"rotation": 0.0,
				"flip_h": flip_x,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.45, 1.15, 1.05, 1.0),
				"speed_scale": 1.55,
				"z_index": 6,
			})
		"claw_cross":
			var sc: float = clampf(p_radius / 95.0, 1.15, 1.75)
			var ground_pos := pos + Vector2(dir.x * (p_radius * 0.42), dir.y * (p_radius * 0.30) + 20.0)
			return PixelFX.spawn(parent, "double-slash", ground_pos, {
				"rotation": 0.0,
				"flip_h": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.5, 1.15, 1.05, 1.0),
				"speed_scale": 1.45,
				"z_index": 6,
			})
		"claw_pounce":
			var sc: float = clampf(p_radius / 108.0, 1.1, 1.65)
			var slam_pos := pos + Vector2(dir.x * 26.0, dir.y * 16.0 + 26.0)
			PixelFX.spawn(parent, "spin-slash", pos + Vector2(0, 18), {
				"scale": Vector2(sc * 1.15, sc * 1.15),
				"modulate": Color(1.65, 0.38, 0.18, 0.95),
				"speed_scale": 1.45,
				"z_index": 5,
			})
			return PixelFX.spawn(parent, "hammer-smash", slam_pos, {
				"rotation": 0.0,
				"flip_h": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.4, 1.1, 1.0, 1.0),
				"speed_scale": 1.35,
				"z_index": 6,
			})
		"swing_vertical":
			if p_style == "axe":
				var sc: float = clampf(p_radius / 115.0, 0.9, 1.45) * 1.1
				var ground_pos := pos + Vector2(dir.x * (p_radius * 0.38), dir.y * (p_radius * 0.26) + 24.0)
				return PixelFX.spawn(parent, "heavy-cleave", ground_pos, {
					"rotation": 0.0,
					"flip_h": not aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint * Color(1.1, 1.05, 0.95),
					"speed_scale": 1.4,
					"z_index": 6,
				})
			else:
				var sc: float = clampf(p_radius / 90.0, 1.05, 1.55)
				var ground_pos := pos + Vector2(dir.x * (p_radius * 0.36), dir.y * (p_radius * 0.24) + 12.0)
				return PixelFX.spawn(parent, "uppercut", ground_pos, {
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint,
					"speed_scale": 1.45,
					"z_index": 6,
				})
		_:
			if p_style == "axe" or p_arc > 2.45:
				var sc: float = clampf(p_radius / 115.0, 0.88, 1.4)
				var ground_pos := pos + Vector2(dir.x * (p_radius * 0.34), dir.y * (p_radius * 0.24) + 22.0)
				return PixelFX.spawn(parent, "heavy-cleave", ground_pos, {
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint,
					"speed_scale": 1.65,
					"z_index": 6,
				})
			var sc: float = clampf(p_radius / 86.0, 1.0, 1.65)
			return PixelFX.spawn(parent, "sword-slash", pos + dir * 10.0, {
				"rotation": p_facing,
				"flip_v": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.45,
				"z_index": 6,
			})

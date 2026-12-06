# scripts/vfx/slash_fx.gd
# Rastro do golpe: 100% PixelFX calibrado pelo sweet spot entre lâmina e hitbox real.
class_name SlashFX
extends RefCounted


static func spawn(parent: Node, fx_pos: Vector2, p_shape: String, p_facing: float, p_arc: float, p_radius: float, p_color: Color, p_style: String = "", p_combo_index: int = 0, p_element: String = "", p_crit: bool = false) -> AnimatedSprite2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var aim_left: bool = cos(p_facing) < -0.15
	var hdr_tint := Color(0.85 + p_color.r * 0.7, 0.85 + p_color.g * 0.7, 0.85 + p_color.b * 0.7, 1.0)
	var elem_id: String = p_element if p_element != "" else _infer_element_from_color(p_color)

	match p_shape:
		"rapid_thrust":
			var sc: float = clampf(maxf(p_radius - 28.0, 68.0) / 64.0, 1.15, 1.85)
			var fans: Array[float] = [-0.09, 0.09, 0.0]
			var ang_off: float = fans[p_combo_index % fans.size()]
			var flip_y: bool = (p_combo_index % 2 == 1) != aim_left
			BladeTrailFX.spawn_lance(parent, fx_pos, p_facing + ang_off, p_radius * 1.05, 14.0, p_color, elem_id, 0.14, p_crit)
			return PixelFX.spawn(parent, "dagger-flurry", fx_pos, {
				"pivot_override": Vector2(44, 62),
				"rotation": p_facing + ang_off,
				"flip_v": flip_y,
				"offset_add": Vector2(0, -4 if flip_y else 4),
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.7,
				"z_index": 6,
			})
		"thrust", "thrust_long", "active_thrust":
			var is_heavy_thrust: bool = p_shape != "thrust"
			var sc: float = clampf(maxf(p_radius - 14.0, 72.0) / 86.0, 1.08, 2.25)
			BladeTrailFX.spawn_lance(parent, fx_pos, p_facing, p_radius * (1.16 if is_heavy_thrust else 1.08), 24.0 if is_heavy_thrust else 17.0, p_color, elem_id, 0.25 if is_heavy_thrust else 0.19, p_crit)
			return PixelFX.spawn(parent, "thrust", fx_pos, {
				"pivot_override": Vector2(40, 40),
				"rotation": p_facing,
				"flip_v": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint * (Color(1.2, 1.1, 1.0) if is_heavy_thrust else Color.WHITE),
				"speed_scale": 1.35 if p_shape == "thrust" else 1.22,
				"z_index": 6,
			})
		"spin", "spin_360":
			var sc: float = clampf(p_radius / 68.0, 1.35, 2.15)
			BladeTrailFX.spawn(parent, fx_pos + Vector2(0, 6), p_facing, TAU * 0.94, p_radius * 0.24, p_radius * 1.18, p_color, elem_id, 1.0, 0.29, p_crit, 0.72)
			var spin_id: String = "spin-slash-axe" if p_style == "axe" else "spin-slash"
			return PixelFX.spawn(parent, spin_id, fx_pos, {
				"pivot_override": Vector2(104, 60),
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.25,
				"z_index": 6,
			})
		"claw_left", "claw_right":
			var sc: float = clampf(p_radius / 88.0, 1.05, 1.6)
			var flip_x: bool = aim_left if p_shape == "claw_left" else not aim_left
			return PixelFX.spawn(parent, "claw-swipe", fx_pos, {
				"pivot_override": Vector2(66, 62),
				"rotation": 0.0,
				"flip_h": flip_x,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.45, 1.15, 1.05, 1.0),
				"speed_scale": 1.55,
				"z_index": 6,
			})
		"claw_cross":
			var sc: float = clampf(p_radius / 98.0, 1.05, 1.6)
			return PixelFX.spawn(parent, "double-slash", fx_pos, {
				"pivot_override": Vector2(76, 68),
				"rotation": 0.0,
				"flip_h": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.5, 1.15, 1.05, 1.0),
				"speed_scale": 1.45,
				"z_index": 6,
			})
		"claw_pounce":
			var sc: float = clampf(p_radius / 108.0, 1.05, 1.55)
			PixelFX.spawn(parent, "spin-slash", fx_pos + Vector2(0, -10), {
				"pivot_override": Vector2(104, 60),
				"scale": Vector2(sc * 1.1, sc * 1.1),
				"modulate": Color(1.65, 0.38, 0.18, 0.95),
				"speed_scale": 1.45,
				"z_index": 5,
			})
			return PixelFX.spawn(parent, "hammer-smash", fx_pos, {
				"pivot_override": Vector2(106, 88),
				"rotation": 0.0,
				"flip_h": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": Color(1.4, 1.1, 1.0, 1.0),
				"speed_scale": 1.35,
				"z_index": 6,
			})
		"swing_vertical":
			if p_style == "axe":
				BladeTrailFX.spawn(parent, fx_pos, p_facing, maxf(p_arc, 2.05), p_radius * 0.24, p_radius * 1.18, p_color, elem_id, -1.0 if aim_left else 1.0, 0.25, p_crit, 0.86)
				var sc: float = clampf(p_radius / 88.0, 1.15, 1.68)
				return PixelFX.spawn(parent, "heavy-cleave", fx_pos, {
					"pivot_override": Vector2(118, 92),
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint * Color(1.1, 1.05, 0.95),
					"speed_scale": 1.4,
					"z_index": 6,
				})
			else:
				var sweep_v: float = -1.0 if aim_left else 1.0
				BladeTrailFX.spawn(parent, fx_pos, p_facing, maxf(p_arc, 1.7), p_radius * 0.28, p_radius * 1.16, p_color, elem_id, sweep_v, 0.22, p_crit, 0.80)
				var sc: float = clampf(p_radius / 76.0, 1.18, 1.62)
				return PixelFX.spawn(parent, "uppercut", fx_pos, {
					"pivot_override": Vector2(56, 62),
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": Color(hdr_tint.r, hdr_tint.g, hdr_tint.b, 0.78),
					"speed_scale": 1.55,
					"z_index": 5,
				})
		_:
			if p_style == "axe" or p_arc > 2.45:
				var sweep_a: float = -1.0 if (p_combo_index % 2 == 1) != aim_left else 1.0
				BladeTrailFX.spawn(parent, fx_pos, p_facing, maxf(p_arc, 2.55), p_radius * 0.22, p_radius * 1.22, p_color, elem_id, sweep_a, 0.26, p_crit, 0.72)
				var sc: float = clampf(p_radius / 90.0, 1.12, 1.65)
				return PixelFX.spawn(parent, "heavy-cleave", fx_pos, {
					"pivot_override": Vector2(114, 72),
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint,
					"speed_scale": 1.65,
					"z_index": 6,
				})
			var sweep_s: float = -1.0 if (p_combo_index % 2 == 1) != aim_left else 1.0
			BladeTrailFX.spawn(parent, fx_pos, p_facing, maxf(p_arc, 2.05), p_radius * 0.28, p_radius * 1.16, p_color, elem_id, sweep_s, 0.21, p_crit, 0.74)
			var sc: float = clampf(p_radius / 72.0, 1.12, 1.58)
			return PixelFX.spawn(parent, "sword-slash", fx_pos, {
				"pivot_override": Vector2(36, 54),
				"rotation": p_facing,
				"flip_v": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": Color(hdr_tint.r, hdr_tint.g, hdr_tint.b, 0.72),
				"speed_scale": 1.55,
				"z_index": 5,
			})


static func _infer_element_from_color(col: Color) -> String:
	if col.g > 0.8 and col.r < 0.7 and col.b < 0.45:
		return "poison"
	if col.r > 0.8 and col.g > 0.4 and col.b < 0.35:
		return "fire"
	if col.g > 0.85 and col.b > 0.9 and col.r < 0.55:
		return "ice"
	if col.b > 0.75 and col.r < 0.75:
		return "lightning"
	if col.r > 0.7 and col.b > 0.75 and col.g < 0.5:
		return "plasma"
	return ""

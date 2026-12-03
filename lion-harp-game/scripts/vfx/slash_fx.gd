# scripts/vfx/slash_fx.gd
# Rastro do golpe: 100% PixelFX calibrado pelo sweet spot entre lâmina e hitbox real.
class_name SlashFX
extends RefCounted


static func spawn(parent: Node, fx_pos: Vector2, p_shape: String, p_facing: float, p_arc: float, p_radius: float, p_color: Color, p_style: String = "", p_combo_index: int = 0) -> AnimatedSprite2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var aim_left: bool = cos(p_facing) < -0.15
	var hdr_tint := Color(0.85 + p_color.r * 0.7, 0.85 + p_color.g * 0.7, 0.85 + p_color.b * 0.7, 1.0)

	match p_shape:
		"rapid_thrust":
			var sc: float = clampf(maxf(p_radius - 38.0, 56.0) / 76.0, 0.95, 1.55)
			var fans: Array[float] = [-0.09, 0.09, 0.0]
			var ang_off: float = fans[p_combo_index % fans.size()]
			var flip_y: bool = (p_combo_index % 2 == 1) != aim_left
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
			var sc: float = clampf(maxf(p_radius - 22.0, 60.0) / 108.0, 0.85, 1.85)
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
			var sc: float = clampf(p_radius / 82.0, 1.15, 1.8)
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
				var sc: float = clampf(p_radius / 112.0, 0.95, 1.4)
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
				var sc: float = clampf(p_radius / 94.0, 1.0, 1.4)
				return PixelFX.spawn(parent, "uppercut", fx_pos, {
					"pivot_override": Vector2(56, 62),
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint,
					"speed_scale": 1.45,
					"z_index": 6,
				})
		_:
			if p_style == "axe" or p_arc > 2.45:
				var sc: float = clampf(p_radius / 114.0, 0.9, 1.38)
				return PixelFX.spawn(parent, "heavy-cleave", fx_pos, {
					"pivot_override": Vector2(114, 72),
					"rotation": 0.0,
					"flip_h": aim_left,
					"scale": Vector2(sc, sc),
					"modulate": hdr_tint,
					"speed_scale": 1.65,
					"z_index": 6,
				})
			var sc: float = clampf(p_radius / 84.0, 1.0, 1.45)
			return PixelFX.spawn(parent, "sword-slash", fx_pos, {
				"pivot_override": Vector2(36, 54),
				"rotation": p_facing,
				"flip_v": aim_left,
				"scale": Vector2(sc, sc),
				"modulate": hdr_tint,
				"speed_scale": 1.45,
				"z_index": 6,
			})

# scripts/heroes/azlan_anim_data.gd
# Dados puros de perfil de animação e mapeamento golpe→anim de Azlan, extraídos de
# HeroAzlan para reduzir o god-script (hero_azlan.gd delega estes métodos).
class_name AzlanAnimData
extends RefCounted

# Espelha hero_azlan.gd::IMPACT_FRAME (mantida lá também por compatibilidade).
const IMPACT_FRAME: Dictionary = {
	"sword_atk_h": 1, "sword_atk_v": 2, "sword_atk_thrust": 2,
	"axe_atk_h": 2, "axe_atk_v": 2,
	"spear_atk_thrust": 2, "spear_atk_rapid": 2, "spear_atk_lunge": 2,
	"raged_atk_claw": 2, "raged_atk_cross": 2, "raged_atk_pounce": 2,
}

const MOVE_PROFILES: Dictionary = {
	"sword_atk_h": {
		"windup_pow": 1.60, "hold_ratio": 0.36,
		"squash_windup": Vector2(1.03, 0.97), "squash_impact": Vector2(1.07, 0.94),
		"recoil_windup": -2.5, "recoil_impact": 5.5, "lean_impact": 0.08,
		"smear_px": 14.0, "smear_dur": 0.085, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.022, "cam_kick": 2.4, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"sword_atk_v": {
		"windup_pow": 1.70, "hold_ratio": 0.38,
		"squash_windup": Vector2(0.96, 1.04), "squash_impact": Vector2(1.08, 0.93),
		"recoil_windup": -3.0, "recoil_impact": 6.5, "lean_impact": 0.10,
		"smear_px": 16.0, "smear_dur": 0.09, "shudder": 1.4, "ghosts": 0,
		"hitstop": 0.024, "cam_kick": 2.8, "zoom_punch": 0.0, "impact_dust": 4,
	},
	"sword_atk_thrust": {
		"windup_pow": 1.75, "hold_ratio": 0.42,
		"squash_windup": Vector2(1.05, 0.96), "squash_impact": Vector2(1.10, 0.92),
		"recoil_windup": -4.0, "recoil_impact": 9.0, "lean_impact": 0.12,
		"smear_px": 20.0, "smear_dur": 0.095, "shudder": 2.0, "ghosts": 1,
		"hitstop": 0.038, "cam_kick": 3.4, "zoom_punch": 0.015, "impact_dust": 6,
	},
	"spear_atk_thrust": {
		"windup_pow": 1.65, "hold_ratio": 0.38,
		"squash_windup": Vector2(1.04, 0.96), "squash_impact": Vector2(1.08, 0.93),
		"recoil_windup": -3.5, "recoil_impact": 7.0, "lean_impact": 0.09,
		"smear_px": 16.0, "smear_dur": 0.085, "shudder": 1.2, "ghosts": 0,
		"hitstop": 0.024, "cam_kick": 2.6, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"spear_atk_rapid": {
		"windup_pow": 1.40, "hold_ratio": 0.30,
		"squash_windup": Vector2(1.03, 0.97), "squash_impact": Vector2(1.06, 0.95),
		"recoil_windup": -2.0, "recoil_impact": 5.5, "lean_impact": 0.07,
		"smear_px": 15.0, "smear_dur": 0.065, "shudder": 1.0, "ghosts": 0,
		"hitstop": 0.018, "cam_kick": 2.0, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"spear_atk_lunge": {
		"windup_pow": 1.85, "hold_ratio": 0.44,
		"squash_windup": Vector2(1.06, 0.95), "squash_impact": Vector2(1.10, 0.92),
		"recoil_windup": -5.0, "recoil_impact": 10.0, "lean_impact": 0.14,
		"smear_px": 24.0, "smear_dur": 0.11, "shudder": 2.4, "ghosts": 2,
		"hitstop": 0.046, "cam_kick": 4.2, "zoom_punch": 0.022, "impact_dust": 8,
	},
	"axe_atk_h": {
		"windup_pow": 2.35, "hold_ratio": 0.48,
		"squash_windup": Vector2(1.06, 0.95), "squash_impact": Vector2(1.10, 0.91),
		"recoil_windup": -4.5, "recoil_impact": 8.5, "lean_impact": 0.13,
		"smear_px": 22.0, "smear_dur": 0.11, "shudder": 2.8, "ghosts": 0,
		"hitstop": 0.042, "cam_kick": 4.0, "zoom_punch": 0.016, "impact_dust": 4,
	},
	"axe_atk_v": {
		"windup_pow": 2.45, "hold_ratio": 0.52,
		"squash_windup": Vector2(0.95, 1.06), "squash_impact": Vector2(1.12, 0.90),
		"recoil_windup": -4.0, "recoil_impact": 9.5, "lean_impact": 0.14,
		"smear_px": 24.0, "smear_dur": 0.115, "shudder": 3.4, "ghosts": 0,
		"hitstop": 0.052, "cam_kick": 4.8, "zoom_punch": 0.024, "impact_dust": 10,
	},
	"axe_atk_spin": {
		"windup_pow": 2.15, "hold_ratio": 0.44,
		"squash_windup": Vector2(1.06, 0.95), "squash_impact": Vector2(1.11, 0.91),
		"recoil_windup": -3.5, "recoil_impact": 9.5, "lean_impact": 0.14,
		"smear_px": 26.0, "smear_dur": 0.125, "shudder": 3.4, "ghosts": 2,
		"hitstop": 0.058, "cam_kick": 5.0, "zoom_punch": 0.026, "impact_dust": 10,
	},
	"raged_atk_claw": {
		"windup_pow": 1.55, "hold_ratio": 0.36,
		"squash_windup": Vector2(1.04, 0.96), "squash_impact": Vector2(1.09, 0.92),
		"recoil_windup": -3.0, "recoil_impact": 6.5, "lean_impact": 0.11,
		"smear_px": 18.0, "smear_dur": 0.085, "shudder": 1.8, "ghosts": 0,
		"hitstop": 0.022, "cam_kick": 3.2, "zoom_punch": 0.012, "impact_dust": 0,
	},
	"raged_atk_cross": {
		"windup_pow": 1.65, "hold_ratio": 0.38,
		"squash_windup": Vector2(1.05, 0.95), "squash_impact": Vector2(1.10, 0.91),
		"recoil_windup": -4.0, "recoil_impact": 8.0, "lean_impact": 0.13,
		"smear_px": 22.0, "smear_dur": 0.095, "shudder": 2.4, "ghosts": 1,
		"hitstop": 0.036, "cam_kick": 3.8, "zoom_punch": 0.018, "impact_dust": 6,
	},
	"raged_atk_pounce": {
		"windup_pow": 1.90, "hold_ratio": 0.46,
		"squash_windup": Vector2(1.08, 0.93), "squash_impact": Vector2(1.12, 0.90),
		"recoil_windup": -5.0, "recoil_impact": 10.0, "lean_impact": 0.14,
		"smear_px": 24.0, "smear_dur": 0.11, "shudder": 3.4, "ghosts": 2,
		"hitstop": 0.055, "cam_kick": 5.0, "zoom_punch": 0.028, "impact_dust": 12,
		"jump_arc": 14.0,
	},
}


static func build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = HeroAzlan.SPRITE_SCALE
	p.shadow_radius = 24.0
	p.shadow_alpha = 0.52
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.anchors_path = HeroAzlan.AZLAN_SHEET_DIR + "anim_anchors.json"
	p.walk_bob_amp = 3.0
	p.walk_lean_amp = 0.09
	p.backpedal_bob_amp = 2.5
	p.backpedal_lean_amp = -0.045
	p.idle_breath_amp = 0.016
	p.idle_breath_speed = 2.6
	p.idle_sway_px = 0.9
	p.walk_sway_px = 1.25
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 260.0
	p.spring_damping = 21.0
	p.step_dust_color = Color(0.75, 0.72, 0.68, 0.42)
	p.ghost_color = Color(1.0, 0.7, 0.38, 0.42)
	p.impact_frames = IMPACT_FRAME.duplicate()
	p.move_profiles = MOVE_PROFILES.duplicate(true)
	return p


static func attack_anim_for_move(prefix: String, move: ComboMove, dir: String) -> String:
	var body: String = move.body_animation if move != null else ""
	match prefix:
		"sword_":
			match body:
				"swing_vertical":
					return "sword_atk_v_" + dir
				"thrust", "thrust_long":
					return "sword_atk_thrust_" + dir
				_:
					return "sword_atk_h_" + dir
		"axe_":
			match body:
				"spin_360":
					return "axe_atk_spin"
				"swing_vertical":
					return "axe_atk_v_" + dir
				_:
					return "axe_atk_h_" + dir
		"spear_":
			match body:
				"rapid_thrust":
					return "spear_atk_rapid_" + dir
				"thrust_long":
					return "spear_atk_lunge_" + dir
				_:
					return "spear_atk_thrust_" + dir
		"raged_":
			match body:
				"claw_cross":
					return "raged_atk_cross_" + dir
				"claw_pounce":
					return "raged_atk_pounce_" + dir
				_:
					return "raged_atk_claw_" + dir
	return prefix + "attack_" + dir


static func skill_anim_for_active(prefix: String, dir: String) -> String:
	match prefix:
		"raged_":
			return "raged_atk_cross_" + dir
		"spear_":
			return "spear_atk_lunge_" + dir
		"sword_":
			return "sword_atk_thrust_" + dir
		"axe_":
			return "axe_atk_h_" + dir
	return prefix + "attack_" + dir


static func move_profile_for_anim(anim_name: String) -> Dictionary:
	for key in MOVE_PROFILES:
		if anim_name.begins_with(String(key)):
			return MOVE_PROFILES[key]
	return {}

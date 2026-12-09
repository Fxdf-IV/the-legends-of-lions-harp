# scripts/heroes/edwin_anim_data.gd
# Perfil de animação e perfis de movimento/conjuração de Edwin (Humano & Forma Anão),
# calibrados para CharacterRig2D conforme docs/GUIA_ANIMACAO_2D.md e heroi_02_edwin.md.
class_name EdwinAnimData
extends RefCounted

const EDWIN_SHEET_DIR: String = "res://assets/sprites/game2d/edwin/"
const DWARF_SHEET_DIR: String = "res://assets/sprites/game2d/edwin/dwarf/"
const SPRITE_SCALE: float = 0.5

const IMPACT_FRAME: Dictionary = {
	"attack": 2,
	"dwarf_attack": 2,
}

# `windup_pow` baixo faz a conjuração SAIR DEPRESSA do quadro parado (F0) e chegar ao
# quadro de carga (F1); `hold_ratio` alto SEGURA o quadro bom — a passada aberta com a
# capa voando (F2) — em vez de passar voando por ele. Com 4 quadros desenhados, onde o
# tempo é gasto importa mais do que quantos são.
const MOVE_PROFILES: Dictionary = {
	"cast_quick": {
		"windup_pow": 1.05, "hold_ratio": 0.56,
		"squash_windup": Vector2(0.95, 1.06), "squash_impact": Vector2(1.10, 0.91),
		"recoil_windup": -3.0, "recoil_impact": -5.5, "lean_impact": -0.07,
		"smear_px": 14.0, "smear_dur": 0.08, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 1.8, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"cast_heavy": {
		"windup_pow": 1.15, "hold_ratio": 0.62,
		"squash_windup": Vector2(0.93, 1.08), "squash_impact": Vector2(1.13, 0.89),
		"recoil_windup": -4.0, "recoil_impact": -8.0, "lean_impact": -0.10,
		"smear_px": 18.0, "smear_dur": 0.095, "shudder": 1.6, "ghosts": 0,
		"hitstop": 0.022, "cam_kick": 3.0, "zoom_punch": 0.012, "impact_dust": 4,
	},
	"cast_aoe": {
		"windup_pow": 1.20, "hold_ratio": 0.60,
		"squash_windup": Vector2(0.94, 1.07), "squash_impact": Vector2(1.14, 0.88),
		"recoil_windup": -3.5, "recoil_impact": -9.0, "lean_impact": -0.11,
		"smear_px": 20.0, "smear_dur": 0.10, "shudder": 2.2, "ghosts": 1,
		"hitstop": 0.030, "cam_kick": 3.8, "zoom_punch": 0.016, "impact_dust": 8,
	},
	"dwarf_cast": {
		"windup_pow": 1.00, "hold_ratio": 0.58,
		"squash_windup": Vector2(1.06, 0.94), "squash_impact": Vector2(1.14, 0.86),
		"recoil_windup": -2.5, "recoil_impact": -6.5, "lean_impact": -0.09,
		"smear_px": 12.0, "smear_dur": 0.08, "shudder": 1.4, "ghosts": 0,
		"hitstop": 0.018, "cam_kick": 2.4, "zoom_punch": 0.01, "impact_dust": 3,
	},
}


static func build_anim_profile(is_dwarf: bool = false) -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 19.0 if is_dwarf else 21.0
	p.shadow_alpha = 0.48
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.anchors_path = EDWIN_SHEET_DIR + "anim_anchors.json"
	p.walk_bob_amp = 3.2 if is_dwarf else 2.5
	p.walk_lean_amp = 0.09 if is_dwarf else 0.07
	p.backpedal_bob_amp = 2.6 if is_dwarf else 2.0
	p.backpedal_lean_amp = -0.05 if is_dwarf else -0.04
	p.idle_breath_amp = 0.020 if is_dwarf else 0.017
	p.idle_breath_speed = 3.2 if is_dwarf else 2.6
	# A capa de lã é ~12–14% da silhueta (guia §2.2): tecido pesado balança mais que
	# a média do elenco acima da cintura, e menos ainda na forma Anão (capa arrastando).
	p.idle_sway_px = 1.0 if is_dwarf else 1.15
	p.walk_sway_px = 1.55 if is_dwarf else 1.85
	p.turn_hysteresis = 0.14
	p.spring_stiffness = 285.0 if is_dwarf else 255.0
	p.spring_damping = 20.0 if is_dwarf else 21.0
	p.step_dust_color = Color(0.61, 0.43, 1.0, 0.36)
	p.ghost_color = Color(0.61, 0.43, 1.0, 0.50)
	p.impact_frames = IMPACT_FRAME.duplicate()
	p.move_profiles = MOVE_PROFILES.duplicate(true)
	return p


static func populate_rig(rig: CharacterRig2D, tex_human: Texture2D, tex_dwarf: Texture2D = null) -> void:
	if rig == null:
		return
	rig.add_sheet_set("", EDWIN_SHEET_DIR, 10.5, 11.0, tex_human, tex_human, 4)
	if tex_dwarf != null or ResourceLoader.exists(DWARF_SHEET_DIR + "walk_down.png"):
		rig.add_sheet_set("dwarf_", DWARF_SHEET_DIR, 13.0, 11.5, tex_dwarf if tex_dwarf != null else tex_human, tex_dwarf, 4)

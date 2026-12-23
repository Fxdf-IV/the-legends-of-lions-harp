# scripts/heroes/edwin_anim_data.gd
# Perfil de animação e perfis de movimento/conjuração de Edwin (Humano & Forma Anão),
# calibrados para CharacterRig2D conforme docs/GUIA_ANIMACAO_2D.md e heroi_02_edwin.md.
class_name EdwinAnimData
extends RefCounted

const EDWIN_SHEET_DIR: String = "res://assets/sprites/game2d/edwin/"
const DWARF_SHEET_DIR: String = "res://assets/sprites/game2d/edwin/dwarf/"
const SPRITE_SCALE: float = 0.5

# Ordem importa: CharacterRig2D.impact_frame_for usa o primeiro prefixo que casa.
const IMPACT_FRAME: Dictionary = {
	"dwarf_attack_up": 2,
	"dwarf_attack": 3,
	"cast_jab": 2,
	"cast_sweep": 3,
	"cast_slam": 3,
	"cast_palm": 3,
	"cast_claw": 3,
	"cast_throw": 3,
	"cast_channel": 3,
	"attack": 2,
}

# `windup_pow` próximo de 1.0 distribui todos os quadros reais de antecipação antes da
# liberação, e `hold_ratio` enxuto (0.22–0.32) permite que o follow-through flua sem
# congelar no quadro de impacto. `hitstop` e `shudder` ficam zerados no disparo em vazio
# — HeroMage só aplica impacto tátil quando há acerto confirmado em inimigo.
const NEW_CAST_FAMILIES: Array[String] = ["cast_palm", "cast_claw", "cast_throw", "cast_channel"]
const MOVE_PROFILES: Dictionary = {
	"cast_jab": {
		"windup_pow": 0.88, "hold_ratio": 0.14,
		"squash_windup": Vector2(0.96, 1.05), "squash_impact": Vector2(1.09, 0.92),
		"recoil_windup": -2.0, "recoil_impact": 3.0, "lean_impact": -0.06,
		"smear_px": 14.0, "smear_dur": 0.075, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 1.6, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"cast_sweep": {
		"windup_pow": 0.92, "hold_ratio": 0.15,
		"squash_windup": Vector2(0.94, 1.06), "squash_impact": Vector2(1.11, 0.90),
		"recoil_windup": -2.5, "recoil_impact": 3.5, "lean_impact": -0.08,
		"smear_px": 16.0, "smear_dur": 0.085, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 2.2, "zoom_punch": 0.008, "impact_dust": 2,
	},
	"cast_lunge": {
		"windup_pow": 0.94, "hold_ratio": 0.17,
		"squash_windup": Vector2(0.93, 1.07), "squash_impact": Vector2(1.12, 0.89),
		"recoil_windup": -3.0, "recoil_impact": 4.0, "lean_impact": -0.09,
		"smear_px": 18.0, "smear_dur": 0.090, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 2.8, "zoom_punch": 0.011, "impact_dust": 4,
	},
	"cast_slam": {
		"windup_pow": 0.96, "hold_ratio": 0.18,
		"squash_windup": Vector2(0.92, 1.09), "squash_impact": Vector2(1.14, 0.88),
		"recoil_windup": -3.0, "recoil_impact": 4.4, "lean_impact": -0.10,
		"smear_px": 20.0, "smear_dur": 0.095, "shudder": 0.0, "ghosts": 1,
		"hitstop": 0.0, "cam_kick": 3.4, "zoom_punch": 0.015, "impact_dust": 7,
	},
	# Corpo a corpo: a mão É a arma (passo, peso na frente, esticada segura o contato).
	"cast_palm": {
		"windup_pow": 0.9, "hold_ratio": 0.2,
		"squash_windup": Vector2(0.95, 1.05), "squash_impact": Vector2(1.10, 0.91),
		"recoil_windup": -2.5, "recoil_impact": 3.4, "lean_impact": -0.07,
		"smear_px": 16.0, "smear_dur": 0.08, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 2.4, "zoom_punch": 0.008, "impact_dust": 3,
	},
	"cast_claw": {
		"windup_pow": 0.9, "hold_ratio": 0.16,
		"squash_windup": Vector2(0.95, 1.06), "squash_impact": Vector2(1.10, 0.91),
		"recoil_windup": -2.5, "recoil_impact": 3.4, "lean_impact": -0.07,
		"smear_px": 18.0, "smear_dur": 0.085, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 2.4, "zoom_punch": 0.008, "impact_dust": 2,
	},
	# À distância: pés plantados, gesto limpo e coice curto; quem viaja é o projétil.
	"cast_throw": {
		"windup_pow": 0.92, "hold_ratio": 0.2,
		"squash_windup": Vector2(0.97, 1.04), "squash_impact": Vector2(1.05, 0.96),
		"recoil_windup": -1.5, "recoil_impact": 2.4, "lean_impact": -0.04,
		"smear_px": 10.0, "smear_dur": 0.07, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 1.6, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"cast_channel": {
		"windup_pow": 0.92, "hold_ratio": 0.3,
		"squash_windup": Vector2(0.98, 1.03), "squash_impact": Vector2(1.04, 0.97),
		"recoil_windup": -1.2, "recoil_impact": 2.0, "lean_impact": -0.03,
		"smear_px": 8.0, "smear_dur": 0.07, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 1.4, "zoom_punch": 0.0, "impact_dust": 0,
	},
	"dwarf_cast": {
		"windup_pow": 0.92, "hold_ratio": 0.16,
		"squash_windup": Vector2(1.06, 0.94), "squash_impact": Vector2(1.14, 0.86),
		"recoil_windup": -2.5, "recoil_impact": 3.8, "lean_impact": -0.09,
		"smear_px": 12.0, "smear_dur": 0.08, "shudder": 0.0, "ghosts": 0,
		"hitstop": 0.0, "cam_kick": 2.4, "zoom_punch": 0.01, "impact_dust": 3,
	},
}


static func get_impact_frame(anim_name: String) -> int:
	for key in IMPACT_FRAME:
		if anim_name.begins_with(String(key)):
			return int(IMPACT_FRAME[key])
	return 2


static func attack_anim_for_move(is_dwarf: bool, move: ComboMove, _spell_id: String, combo_index: int, dir: String) -> String:
	if is_dwarf:
		return "dwarf_attack_" + dir
	var body: String = move.body_animation if move != null else ""
	match body:
		"cast_jab", "cast_sweep", "cast_slam", "cast_palm", "cast_claw", "cast_throw", "cast_channel":
			return body + "_" + dir
		"cast_lunge":
			return "attack_" + dir
	# Fallback para armas legadas (Cajado / Tomo / Orbe): alterna os 3 gestos
	match combo_index % 3:
		0:
			return "cast_jab_" + dir
		1:
			return "cast_sweep_" + dir
		_:
			return "attack_" + dir


static func skill_anim_for_active(is_dwarf: bool, dir: String) -> String:
	return ("dwarf_attack_" if is_dwarf else "cast_slam_") + dir


static func build_anim_profile(is_dwarf: bool = false) -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 19.0 if is_dwarf else 21.0
	p.shadow_alpha = 0.48
	p.default_cols = 4
	p.direction_mode = "3dir_25d"
	p.anchors_path = EDWIN_SHEET_DIR + "anim_anchors.json"
	p.walk_bob_amp = 3.2 if is_dwarf else 0.8   # as 6 poses já trazem o sobe-e-desce desenhado
	p.walk_lean_amp = 0.09 if is_dwarf else 0.025
	p.walk_rock_amp = 0.016 if is_dwarf else 0.0
	p.backpedal_bob_amp = 2.6 if is_dwarf else 2.0
	p.backpedal_lean_amp = -0.05 if is_dwarf else -0.04
	p.idle_breath_amp = 0.020 if is_dwarf else 0.017
	p.idle_breath_speed = 3.2 if is_dwarf else 2.6
	# A capa de lã é ~12–14% da silhueta (guia §2.2): tecido pesado balança mais que
	# a média do elenco acima da cintura, e menos ainda na forma Anão (capa arrastando).
	p.idle_sway_px = 1.0 if is_dwarf else 1.15
	p.walk_sway_px = 1.55 if is_dwarf else 0.6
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
	rig.add_sheet_set("", EDWIN_SHEET_DIR, 10.5, 12.0, tex_human, tex_human, 4)
	# Caminhadas de 6 poses: mais quadros por segundo para manter o mesmo ritmo de passo.
	for w in ["walk_down", "walk_side"]:
		rig.sprite.sprite_frames.set_animation_speed(w, 15.0)
		rig.sprite.sprite_frames.set_animation_speed(w.replace("walk_", "walkback_"), 12.3)
	for dir in ["down", "up", "side"]:
		var idle_name: String = "idle_" + dir
		var idle_path: String = EDWIN_SHEET_DIR + "idle_%s.png" % dir
		if ResourceLoader.exists(idle_path):
			if rig.sprite != null and rig.sprite.sprite_frames != null and rig.sprite.sprite_frames.has_animation(idle_name):
				rig.sprite.sprite_frames.remove_animation(idle_name)
			rig.add_single_anim(idle_name, idle_path, 3.4, true, "", 4)
	for dir in ["down", "up", "side"]:
		var fb: String = "attack_" + dir
		rig.add_single_anim("cast_jab_" + dir, EDWIN_SHEET_DIR + "cast_jab_%s.png" % dir, 14.0, false, fb, 6)
		rig.add_single_anim("cast_sweep_" + dir, EDWIN_SHEET_DIR + "cast_sweep_%s.png" % dir, 13.0, false, fb, 6)
		rig.add_single_anim("cast_slam_" + dir, EDWIN_SHEET_DIR + "cast_slam_%s.png" % dir, 12.0, false, fb, 6)
		for fam in NEW_CAST_FAMILIES:
			rig.add_single_anim(fam + "_" + dir, EDWIN_SHEET_DIR + "%s_%s.png" % [fam, dir], 14.0, false, fb, 6)
	if tex_dwarf != null or ResourceLoader.exists(DWARF_SHEET_DIR + "walk_down.png"):
		rig.add_sheet_set("dwarf_", DWARF_SHEET_DIR, 13.0, 11.5, tex_dwarf if tex_dwarf != null else tex_human, tex_dwarf, 4)

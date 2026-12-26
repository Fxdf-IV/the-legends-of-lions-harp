# scripts/heroes/konan_anim_data.gd
# Folhas, quadros de impacto e perfis de golpe da Konan (#03, heroi_03_konan.md),
# calibrados para CharacterRig2D conforme docs/GUIA_ANIMACAO_2D.md.
class_name KonanAnimData
extends RefCounted

const SHEET_DIR: String = "res://assets/sprites/game2d/konan/"
const SPRITE_SCALE: float = 0.5
const COLS: int = 6
const DIRS: Array[String] = ["down", "up", "side"]

# Locomoção: um conjunto por arma na mão + o agachado da furtividade.
const LOCO_FPS: Dictionary = {
	"idle": 5.0, "walk": 11.5, "run": 14.5,
	"dagger_idle": 5.0, "dagger_walk": 11.5, "dagger_run": 14.5,
	"xbow_idle": 5.0, "xbow_walk": 11.0, "xbow_run": 14.0,
	"stealth_idle": 4.4, "stealth_walk": 11.0,
}
const ACTIONS: Array[String] = [
	"dash", "smoke", "throw", "fan", "slash_a", "slash_b", "stab",
	"backstab", "xstrike", "xstrike_end", "shoot",
]

const IMPACT_FRAME: Dictionary = {
	"shoot": 2, "dash": 2, "xstrike_end": 3, "xstrike": 3,
	"slash_a": 3, "slash_b": 3, "stab": 3, "backstab": 3,
	"throw": 3, "fan": 3, "smoke": 3,
}

const MOVE_PROFILES: Dictionary = {
	# Lâmina leve: preparação curta, o quadro de contato segura o suficiente para ler o corte.
	"slash_a": {
		"windup_pow": 0.90, "hold_ratio": 0.20,
		"squash_windup": Vector2(0.95, 1.05), "squash_impact": Vector2(1.09, 0.92),
		"recoil_windup": -2.0, "recoil_impact": 3.4, "lean_impact": 0.06,
		"smear_px": 16.0, "smear_dur": 0.075, "hitstop": 0.030, "cam_kick": 1.8,
	},
	"slash_b": {
		"windup_pow": 0.90, "hold_ratio": 0.20,
		"squash_windup": Vector2(1.04, 0.95), "squash_impact": Vector2(0.94, 1.08),
		"recoil_windup": -1.6, "recoil_impact": 3.0, "lean_impact": 0.05,
		"smear_px": 16.0, "smear_dur": 0.075, "hitstop": 0.030, "cam_kick": 1.8,
	},
	"stab": {
		"windup_pow": 0.94, "hold_ratio": 0.26,
		"squash_windup": Vector2(0.93, 1.06), "squash_impact": Vector2(1.13, 0.90),
		"recoil_windup": -3.0, "recoil_impact": 5.0, "lean_impact": 0.08,
		"smear_px": 20.0, "smear_dur": 0.085, "hitstop": 0.040, "cam_kick": 2.6,
	},
	"backstab": {
		"windup_pow": 0.96, "hold_ratio": 0.28,
		"squash_windup": Vector2(0.92, 1.09), "squash_impact": Vector2(1.13, 0.88),
		"recoil_windup": -2.5, "recoil_impact": 5.0, "lean_impact": 0.09,
		"smear_px": 22.0, "smear_dur": 0.095, "hitstop": 0.060, "cam_kick": 3.6,
	},
	# À distância: quem viaja é o projétil; o corpo só devolve o coice.
	"throw": {
		"windup_pow": 0.92, "hold_ratio": 0.20,
		"squash_windup": Vector2(0.97, 1.04), "squash_impact": Vector2(1.06, 0.95),
		"recoil_windup": -1.5, "recoil_impact": 2.4, "lean_impact": 0.04,
		"smear_px": 11.0, "smear_dur": 0.07, "hitstop": 0.0, "cam_kick": 1.3,
	},
	"fan": {
		"windup_pow": 0.94, "hold_ratio": 0.24,
		"squash_windup": Vector2(0.94, 1.06), "squash_impact": Vector2(1.10, 0.92),
		"recoil_windup": -2.4, "recoil_impact": 3.4, "lean_impact": 0.06,
		"smear_px": 16.0, "smear_dur": 0.08, "hitstop": 0.0, "cam_kick": 2.0,
	},
	"shoot": {
		"windup_pow": 1.0, "hold_ratio": 0.12,
		"squash_windup": Vector2(0.98, 1.02), "squash_impact": Vector2(0.94, 1.05),
		"recoil_windup": 0.0, "recoil_impact": -5.0, "lean_impact": -0.05,
		"smear_px": 6.0, "smear_dur": 0.06, "hitstop": 0.0, "cam_kick": -2.4,
	},
	"smoke": {"windup_pow": 0.95, "hold_ratio": 0.16},
	"xstrike": {"windup_pow": 0.90, "hold_ratio": 0.26},
	"xstrike_end": {"windup_pow": 1.0, "hold_ratio": 0.25},
	"dash": {"windup_pow": 0.60, "hold_ratio": 0.45},
}


static func loco_prefix(weapon: WeaponData, stealthed: bool, sprinting: bool) -> String:
	if stealthed and not sprinting:
		return "stealth_"
	if weapon != null:
		match weapon.weapon_type:
			WeaponData.WeaponType.DAGGER:
				return "dagger_"
			WeaponData.WeaponType.CROSSBOW:
				return "xbow_"
	return ""  # facas de arremesso saem da bandoleira: mãos livres


# Golpe → folha. Cada passo do combo tem folha própria; `ambush` troca o corte pela execução.
static func attack_anim(move: ComboMove, weapon: WeaponData, ambush: bool) -> String:
	if ambush and weapon != null and weapon.weapon_type == WeaponData.WeaponType.DAGGER:
		return "backstab"
	var body: String = move.body_animation if move != null else ""
	if ACTIONS.has(body):
		return body
	if weapon != null and weapon.weapon_type == WeaponData.WeaponType.CROSSBOW:
		return "shoot"
	return "slash_a"


static func build_anim_profile() -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = SPRITE_SCALE
	p.shadow_radius = 19.0
	p.shadow_alpha = 0.48
	p.default_cols = COLS
	p.direction_mode = "3dir_25d"
	p.anchors_path = SHEET_DIR + "anim_anchors.json"
	# As 6 poses já trazem o sobe-e-desce e o atraso da capa desenhados
	p.walk_bob_amp = 0.7
	p.walk_lean_amp = 0.02
	p.walk_rock_amp = 0.0
	p.backpedal_bob_amp = 1.2
	p.backpedal_lean_amp = -0.03
	p.idle_breath_amp = 0.008
	p.idle_breath_speed = 2.6
	p.idle_sway_px = 0.6
	p.walk_sway_px = 0.6
	p.turn_hysteresis = 0.12
	p.spring_stiffness = 290.0
	p.spring_damping = 22.0
	p.step_dust_color = Color(0.42, 0.45, 0.52, 0.32)
	p.ghost_color = Color(0.24, 0.27, 0.34, 0.55)
	p.impact_frames = IMPACT_FRAME.duplicate()
	p.move_profiles = MOVE_PROFILES.duplicate(true)
	return p


static func populate_rig(rig: CharacterRig2D) -> void:
	if rig == null or rig.sprite == null:
		return
	var sf: SpriteFrames = rig.sprite.sprite_frames
	for dir in DIRS:
		for fam in LOCO_FPS:
			var anim: String = "%s_%s" % [fam, dir]
			rig.add_single_anim(anim, SHEET_DIR + anim + ".png", float(LOCO_FPS[fam]), true, "idle_" + dir, COLS)
			if String(fam).ends_with("walk"):
				var back: String = anim.replace("walk_", "walkback_")
				sf.add_animation(back)
				sf.set_animation_speed(back, float(LOCO_FPS[fam]) * 0.84)
				sf.set_animation_loop(back, true)
				rig._copy_anim_frames(back, anim, true)
		for act in ACTIONS:
			var a_name: String = "%s_%s" % [act, dir]
			rig.add_single_anim(a_name, SHEET_DIR + a_name + ".png", 14.0, false, "idle_" + dir, COLS)

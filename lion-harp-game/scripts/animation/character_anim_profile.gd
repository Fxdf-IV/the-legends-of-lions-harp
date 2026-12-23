# scripts/animation/character_anim_profile.gd
# Perfil configurável de animação 2D/2.5D compartilhado por heróis jogáveis, inimigos e chefes.
# Define escala, sombra, curvas de locomoção, histerese de direção, molas e parâmetros de golpe.
class_name CharacterAnimProfile
extends Resource

@export var sprite_scale: float = 0.5
@export var shadow_radius: float = 24.0
@export var shadow_alpha: float = 0.5
@export var default_cols: int = 4
# "3dir_25d" (down/up/side com espelhamento) ou "1dir_flip" (sprite único espelhado)
@export var direction_mode: String = "3dir_25d"
@export var anchors_path: String = ""

@export_group("Locomoção & Idle")
@export var walk_bob_amp: float = 3.0
@export var walk_lean_amp: float = 0.09
@export var walk_rock_amp: float = 0.016  # balanço lateral por passo
@export var backpedal_bob_amp: float = 2.4
@export var backpedal_lean_amp: float = -0.045
@export var idle_breath_amp: float = 0.016
@export var idle_breath_speed: float = 2.6
@export var idle_sway_px: float = 0.85
@export var walk_sway_px: float = 1.15
@export var turn_hysteresis: float = 0.14

@export_group("Dinâmica de Mola & Feedback")
@export var spring_stiffness: float = 240.0
@export var spring_damping: float = 22.0
@export var step_dust_color: Color = Color(0.75, 0.72, 0.68, 0.42)
@export var ghost_color: Color = Color(1.0, 0.7, 0.38, 0.42)

@export_group("Combate (Data-Driven)")
# Prefixo da animação -> índice do quadro de contato (0..cols-1)
@export var impact_frames: Dictionary = {}
# Prefixo ou chave de golpe -> tuning de game feel:
#   windup_pow, hold_ratio, squash_windup, squash_impact, recoil_windup,
#   recoil_impact, lean_impact, smear_px, smear_dur, shudder, ghosts,
#   hitstop, cam_kick, zoom_punch, impact_dust
@export var move_profiles: Dictionary = {}

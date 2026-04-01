# resources/weapons/combo_move.gd
# Representa um único movimento dentro do combo de uma arma.
# Cada arma tem um Array[ComboMove] que define sua sequência de ataques.
class_name ComboMove
extends Resource

# Nome da animação no BodyAnimPlayer (ex: "swing_horizontal")
@export var body_animation: String = ""

# Nome da animação no WeaponAnimPlayer (ex: "sword/attack_1")
@export var weapon_animation: String = ""

# Duração total do movimento em segundos
@export var duration: float = 0.4

# Frame exato em que o dano é aplicado (a 60fps: frame 8 = 0.133s)
@export var damage_frame: int = 8

# Impulso de movimento aplicado ao herói durante este ataque (ex: thrust = Vector2(60,0))
@export var movement_impulse: Vector2 = Vector2.ZERO

# Frame a partir do qual o jogador pode cancelar o ataque para o próximo do combo
@export var can_cancel_after_frame: int = 12

# Multiplicador de dano relativo ao base_damage da arma (1.0 = dano base)
@export var damage_multiplier: float = 1.0

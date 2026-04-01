# resources/weapons/weapon_data.gd
# Define os dados estáticos de uma arma: tipo, dano, atributos e sequência de ataques.
# Instâncias (.tres) ficam em resources/weapons/
class_name WeaponData
extends Resource

enum WeaponType {
	SWORD,
	AXE,
	SPEAR,
	BOW,
	CROSSBOW,
	DAGGER,
	MACE,
	HAMMER
}

# Nome de exibição da arma (ex: "Espada Longa")
@export var weapon_name: String = ""

# Tipo da arma — controla animações e mecânicas específicas futuras
@export var weapon_type: WeaponType = WeaponType.SWORD

# Sprite da arma renderizado no weapon_anchor do herói
@export var sprite: Texture2D

# Offset do sprite em relação ao ponto de apoio da mão do herói
@export var hand_offset: Vector2 = Vector2.ZERO

# Lista de hero_type aceitos (ex: ["azlan"]). Vazio = sem restrição
@export var proficiency_required: Array[String] = []

# Sequência de ataques do combo (ComboMove[])
@export var combo_moves: Array[ComboMove] = []

# Dano base antes de escalonamento por atributos
@export var base_damage: float = 10.0

# Atributo primário que escala o dano (1.5x por ponto)
@export var primary_attr: String = "FOR"

# Atributo secundário que escala o dano (0.5x por ponto)
@export var secondary_attr: String = "DEX"

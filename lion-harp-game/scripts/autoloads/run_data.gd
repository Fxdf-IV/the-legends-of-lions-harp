# scripts/autoloads/run_data.gd
# Dados da run atual: atributos, armas, infusões, nível, XP.
# Resetado inteiramente ao iniciar uma nova run.
extends Node

# ─── Constantes ──────────────────────────────────────────────────────────────
const MAX_ATTRIBUTE: int = 20
const MAX_WEAPON_SLOTS: int = 3

# ─── Atributos ────────────────────────────────────────────────────────────────
# FOR, DEX, CON = físicos | INT, WIS, CHA = arcanos
var attributes: Dictionary = {
	"FOR": 0, "DEX": 0, "CON": 0,
	"INT": 0, "WIS": 0, "CHA": 0
}

# ─── Arsenal ─────────────────────────────────────────────────────────────────
var weapon_slots: Array = [null, null, null]  # Array[WeaponData] — tipado quando WeaponData existir
var active_slot: int = 0

# ─── Progressão ───────────────────────────────────────────────────────────────
var current_level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 100

# ─── Flags de ataque (Maestria de Troca) ─────────────────────────────────────
var _next_attack_flags: Dictionary = {}

# ─── Godot ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	pass

# ─── Atributos ────────────────────────────────────────────────────────────────
func add_attribute(attr: String, amount: int) -> void:
	if not attributes.has(attr):
		push_error("RunData: atributo desconhecido '%s'" % attr)
		return
	attributes[attr] = min(attributes[attr] + amount, MAX_ATTRIBUTE)
	EventBus.emit_signal("attribute_changed", attr, attributes[attr])

func get_attribute(attr: String) -> int:
	return attributes.get(attr, 0)

# ─── Arsenal ─────────────────────────────────────────────────────────────────
func switch_weapon(slot: int) -> void:
	if slot == active_slot or slot < 0 or slot >= MAX_WEAPON_SLOTS:
		return
	var previous_slot: int = active_slot
	active_slot = slot
	EventBus.emit_signal("weapon_switched", previous_slot, active_slot)

func get_equipped_weapon_count() -> int:
	var count: int = 0
	for w in weapon_slots:
		if w != null:
			count += 1
	return count

# ─── Flags de próximo ataque ─────────────────────────────────────────────────
func set_next_attack_flag(flag: String, value) -> void:
	_next_attack_flags[flag] = value

func consume_next_attack_flag(flag: String):
	if _next_attack_flags.has(flag):
		var val = _next_attack_flags[flag]
		_next_attack_flags.erase(flag)
		return val
	return null

# ─── Reset ───────────────────────────────────────────────────────────────────
func reset() -> void:
	attributes = {"FOR": 0, "DEX": 0, "CON": 0, "INT": 0, "WIS": 0, "CHA": 0}
	weapon_slots = [null, null, null]
	active_slot = 0
	current_level = 1
	current_xp = 0
	xp_to_next_level = 100
	_next_attack_flags = {}

# scripts/autoloads/run_data.gd
# Dados da run atual: atributos, armas, infusões, nível, XP.
# Resetado inteiramente ao iniciar uma nova run.
extends Node

# ─── Constantes ──────────────────────────────────────────────────────────────
const MAX_ATTRIBUTE: int = 20
const MAX_WEAPON_SLOTS: int = 8  # 8 slots para teste completo do arsenal

# ─── Herói ───────────────────────────────────────────────────────────────────
# Identifica o tipo de herói ativo — usado por can_equip_weapon() para checar proficiência
var hero_type: String = "azlan"

# Se true, o herói pode equipar qualquer arma independente de proficiência (item especial futuro)
var can_ignore_proficiency: bool = false

# ─── Atributos ────────────────────────────────────────────────────────────────
# FOR, DEX, CON = físicos | INT, WIS, CHA = arcanos
var attributes: Dictionary = {
	"FOR": 0, "DEX": 0, "CON": 0,
	"INT": 0, "WIS": 0, "CHA": 0
}

# ─── Arsenal ─────────────────────────────────────────────────────────────────
var weapon_slots: Array = [null, null, null, null, null, null, null, null]  # 8 slots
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

func equip_weapon(weapon: WeaponData, slot: int) -> bool:
	# Equipa uma arma no slot indicado (0–2). Retorna false se proficiência insuficiente.
	if slot < 0 or slot >= MAX_WEAPON_SLOTS:
		push_error("RunData.equip_weapon: slot inválido %d" % slot)
		return false
	if not can_equip_weapon(weapon):
		return false
	weapon_slots[slot] = weapon
	EventBus.emit_signal("weapon_equipped", slot, weapon)
	print("[RunData] Equipado '%s' no slot %d" % [weapon.weapon_name, slot])
	return true

func can_equip_weapon(weapon: WeaponData) -> bool:
	# Verifica proficiência: se can_ignore_proficiency=true ou lista vazia, sempre permite
	if can_ignore_proficiency:
		return true
	if weapon.proficiency_required.is_empty():
		return true
	return hero_type in weapon.proficiency_required

func get_active_weapon() -> WeaponData:
	# Retorna a arma do slot ativo, ou null se vazio
	return weapon_slots[active_slot] as WeaponData

func get_equipped_weapon_count() -> int:
	var count: int = 0
	for w in weapon_slots:
		if w != null:
			count += 1
	return count

# ─── Flags de próximo ataque ─────────────────────────────────────────────────
# Nova API: set_attack_flag / consume_attack_flag (nomes do GDD)
func set_attack_flag(flag: String, value) -> void:
	_next_attack_flags[flag] = value

func consume_attack_flag(flag: String, default_value = null):
	if _next_attack_flags.has(flag):
		var val = _next_attack_flags[flag]
		_next_attack_flags.erase(flag)
		return val
	return default_value

# API legada preservada como alias (hero_azlan.gd ainda a usa)
func set_next_attack_flag(flag: String, value) -> void:
	set_attack_flag(flag, value)

func consume_next_attack_flag(flag: String):
	return consume_attack_flag(flag, null)

# ─── Reset ───────────────────────────────────────────────────────────────────
func reset() -> void:
	attributes = {"FOR": 0, "DEX": 0, "CON": 0, "INT": 0, "WIS": 0, "CHA": 0}
	weapon_slots = [null, null, null, null, null, null, null, null]
	active_slot = 0
	current_level = 1
	current_xp = 0
	xp_to_next_level = 100
	_next_attack_flags = {}
	can_ignore_proficiency = false

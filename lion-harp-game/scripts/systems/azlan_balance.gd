# scripts/systems/azlan_balance.gd
# Autoload de balanceamento editável em JSON (res://data/azlan_balance.json) com recarga e aplicação ao vivo.
extends Node

const PROJECT_JSON_PATH: String = "res://data/azlan_balance.json"
const USER_JSON_PATH: String = "user://azlan_balance.json"

var _data: Dictionary = {}
var _loaded: bool = false


func _ready() -> void:
	reload()


func default_data() -> Dictionary:
	return {
		"movement": {
			"move_speed": 172.0,
			"backpedal_mult": 0.65,
			"accel_rate": 18.0,
			"decel_rate": 16.0,
			"ult_move_mult": 1.22,
			"attack_move_mult": 0.36,
			"attack_backpedal_mult": 0.30,
		},
		"dash": {
			"speed": 640.0,
			"duration": 0.19,
			"cooldown": 1.05,
		},
		"progression": {
			"dex_move_per_pt": 0.022,
			"dex_atk_speed_per_pt": 0.032,
			"dex_dash_cd_per_pt": 0.020,
		},
		"combat": {
			"attack_speed_scale": 1.0,
			"combo_impulse_scale": 4.2,
			"hitstop_scale": 1.0,
			"input_buffer_sec": 0.14,
			"camera_smoothing": 6.2,
		},
		"weapons": {
			"sword": {
				"base_damage": 13.0, "reach": 112.0, "knockback": 155.0,
				"moves": [
					{"duration": 0.46, "damage_frame": 10, "cancel_frame": 19, "impulse": 10.0, "damage_mult": 1.0, "hitstop": 0.022},
					{"duration": 0.46, "damage_frame": 10, "cancel_frame": 19, "impulse": 14.0, "damage_mult": 1.08, "hitstop": 0.024},
					{"duration": 0.58, "damage_frame": 12, "cancel_frame": 26, "impulse": 48.0, "damage_mult": 1.42, "hitstop": 0.038},
				],
			},
			"axe": {
				"base_damage": 21.0, "reach": 120.0, "knockback": 280.0,
				"moves": [
					{"duration": 0.68, "damage_frame": 16, "cancel_frame": 32, "impulse": 8.0, "damage_mult": 1.0, "hitstop": 0.042},
					{"duration": 0.72, "damage_frame": 18, "cancel_frame": 34, "impulse": 12.0, "damage_mult": 1.15, "hitstop": 0.052},
					{"duration": 0.92, "damage_frame": 20, "cancel_frame": 44, "impulse": 18.0, "damage_mult": 1.90, "hitstop": 0.058},
				],
			},
			"spear": {
				"base_damage": 11.5, "reach": 162.0, "knockback": 125.0,
				"moves": [
					{"duration": 0.56, "damage_frame": 12, "cancel_frame": 22, "impulse": 16.0, "damage_mult": 1.0, "hitstop": 0.024},
					{"duration": 0.30, "damage_frame": 6, "cancel_frame": 12, "impulse": 9.0, "damage_mult": 0.72, "hitstop": 0.018},
					{"duration": 0.30, "damage_frame": 6, "cancel_frame": 12, "impulse": 9.0, "damage_mult": 0.72, "hitstop": 0.018},
					{"duration": 0.30, "damage_frame": 6, "cancel_frame": 12, "impulse": 12.0, "damage_mult": 0.75, "hitstop": 0.020},
					{"duration": 0.74, "damage_frame": 15, "cancel_frame": 32, "impulse": 64.0, "damage_mult": 1.60, "hitstop": 0.046},
				],
			},
			"claws": {
				"base_damage": 17.0, "reach": 120.0, "knockback": 190.0,
				"moves": [
					{"duration": 0.30, "damage_frame": 7, "cancel_frame": 13, "impulse": 22.0, "damage_mult": 1.0, "hitstop": 0.022},
					{"duration": 0.30, "damage_frame": 7, "cancel_frame": 13, "impulse": 24.0, "damage_mult": 1.08, "hitstop": 0.022},
					{"duration": 0.38, "damage_frame": 9, "cancel_frame": 17, "impulse": 44.0, "damage_mult": 1.48, "hitstop": 0.036},
					{"duration": 0.52, "damage_frame": 12, "cancel_frame": 24, "impulse": 88.0, "damage_mult": 2.05, "hitstop": 0.055},
				],
			},
		},
	}


func get_data() -> Dictionary:
	if not _loaded:
		reload()
	return _data


func reload() -> Dictionary:
	var merged: Dictionary = default_data()
	var parsed: Variant = _read_json(USER_JSON_PATH)
	if parsed == null:
		parsed = _read_json(PROJECT_JSON_PATH)
	if typeof(parsed) == TYPE_DICTIONARY:
		_merge_into(merged, parsed as Dictionary)
	_data = merged
	_loaded = true
	return _data


func save() -> bool:
	var json_str: String = JSON.stringify(get_data(), "\t") + "\n"
	var ok_proj: bool = _write_text(PROJECT_JSON_PATH, json_str)
	if ok_proj:
		if FileAccess.file_exists(USER_JSON_PATH):
			_write_text(USER_JSON_PATH, json_str)
		return true
	return _write_text(USER_JSON_PATH, json_str)


func reset_defaults() -> Dictionary:
	_data = default_data()
	_loaded = true
	return _data


func get_f(section: String, key: String, fallback: float = 0.0) -> float:
	var d: Dictionary = get_data()
	var sec_v: Variant = d.get(section, null)
	if typeof(sec_v) == TYPE_DICTIONARY:
		var sec: Dictionary = sec_v
		if sec.has(key):
			return float(sec[key])
	return fallback


func set_f(section: String, key: String, val: float) -> void:
	var d: Dictionary = get_data()
	if not d.has(section) or typeof(d[section]) != TYPE_DICTIONARY:
		d[section] = {}
	(d[section] as Dictionary)[key] = val


func weapon_key_for(weapon: WeaponData) -> String:
	if weapon == null:
		return ""
	if weapon.proficiency_id == "claws":
		return "claws"
	match int(weapon.weapon_type):
		WeaponData.WeaponType.SWORD:
			return "sword"
		WeaponData.WeaponType.AXE:
			return "axe"
		WeaponData.WeaponType.SPEAR:
			if weapon.proficiency_id == "polearms":
				return "spear"
	return ""


func apply_to_weapon(weapon: WeaponData, weapon_key: String = "") -> void:
	if weapon == null:
		return
	var wkey: String = weapon_key if weapon_key != "" else weapon_key_for(weapon)
	if wkey == "":
		return
	var weapons_v: Variant = get_data().get("weapons", {})
	if typeof(weapons_v) != TYPE_DICTIONARY:
		return
	var wcfg_v: Variant = (weapons_v as Dictionary).get(wkey, null)
	if typeof(wcfg_v) != TYPE_DICTIONARY:
		return
	var wcfg: Dictionary = wcfg_v
	if wcfg.has("base_damage"):
		weapon.base_damage = maxf(1.0, float(wcfg["base_damage"]))
	if wcfg.has("reach"):
		weapon.reach = maxf(24.0, float(wcfg["reach"]))
	if wcfg.has("knockback"):
		weapon.knockback = maxf(0.0, float(wcfg["knockback"]))
	var moves_cfg: Variant = wcfg.get("moves", [])
	if typeof(moves_cfg) == TYPE_ARRAY:
		var arr: Array = moves_cfg
		for i in range(mini(arr.size(), weapon.combo_moves.size())):
			var mc: Variant = arr[i]
			var mv: ComboMove = weapon.combo_moves[i]
			if typeof(mc) != TYPE_DICTIONARY or mv == null:
				continue
			var mdict: Dictionary = mc
			if mdict.has("duration"):
				mv.duration = maxf(0.08, float(mdict["duration"]))
			if mdict.has("damage_frame"):
				mv.damage_frame = maxi(1, int(mdict["damage_frame"]))
			if mdict.has("cancel_frame"):
				mv.can_cancel_after_frame = maxi(1, int(mdict["cancel_frame"]))
			if mdict.has("impulse"):
				mv.movement_impulse.x = float(mdict["impulse"])
			if mdict.has("damage_mult"):
				mv.damage_multiplier = maxf(0.1, float(mdict["damage_mult"]))


func get_move_hitstop(weapon_key: String, move_index: int, fallback: float = 0.0) -> float:
	var weapons_v: Variant = get_data().get("weapons", {})
	if typeof(weapons_v) != TYPE_DICTIONARY:
		return fallback
	var wcfg_v: Variant = (weapons_v as Dictionary).get(weapon_key, null)
	if typeof(wcfg_v) != TYPE_DICTIONARY:
		return fallback
	var moves_v: Variant = (wcfg_v as Dictionary).get("moves", [])
	if typeof(moves_v) == TYPE_ARRAY and move_index >= 0 and move_index < (moves_v as Array).size():
		var mc: Variant = (moves_v as Array)[move_index]
		if typeof(mc) == TYPE_DICTIONARY and (mc as Dictionary).has("hitstop"):
			return maxf(0.0, float((mc as Dictionary)["hitstop"])) * get_f("combat", "hitstop_scale", 1.0)
	return fallback


func apply_live_to_tree(tree: SceneTree) -> void:
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		if w != null:
			apply_to_weapon(w)
	if tree == null:
		return
	var hero_node: Node = tree.get_first_node_in_group("hero")
	if hero_node != null and is_instance_valid(hero_node):
		if "move_speed" in hero_node:
			hero_node.set("move_speed", get_f("movement", "move_speed", 172.0))
		var cam_v: Variant = hero_node.get("_camera")
		if cam_v is Camera2D:
			(cam_v as Camera2D).position_smoothing_speed = get_f("combat", "camera_smoothing", 6.2)
		var claws_v: Variant = hero_node.get("_beast_claws")
		if claws_v is WeaponData:
			apply_to_weapon(claws_v as WeaponData, "claws")


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt: String = f.get_as_text()
	f.close()
	return JSON.parse_string(txt)


func _write_text(path: String, txt: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(txt)
	f.close()
	return true


func _merge_into(dst: Dictionary, src: Dictionary) -> void:
	for k in src.keys():
		if dst.has(k) and typeof(dst[k]) == TYPE_DICTIONARY and typeof(src[k]) == TYPE_DICTIONARY:
			_merge_into(dst[k] as Dictionary, src[k] as Dictionary)
		else:
			dst[k] = src[k]

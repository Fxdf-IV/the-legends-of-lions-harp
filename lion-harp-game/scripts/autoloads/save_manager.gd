# scripts/autoloads/save_manager.gd
# Progresso persistente entre runs (taverna, recursos, configurações).
# Gravação segura: escreve em arquivo temporário, guarda backup e só então troca.
extends Node

# Pasta do save; testes automáticos trocam para user://qa/ para não tocar no progresso real
var save_dir: String = "user://"
const SAVE_FILE: String = "lions_harp_save.json"
const TMP_FILE: String = "lions_harp_save.tmp"
const BAK_FILE: String = "lions_harp_save.bak"
const SAVE_VERSION: int = 2

# Custos das melhorias da taverna (índice = nível que será comprado - 1)
const FORGE_COSTS: Array = [
	{"scrap": 15, "gold": 20},
	{"scrap": 30, "gold": 45},
	{"scrap": 50, "gold": 80},
]
const ALTAR_COSTS: Array = [
	{"xp": 40},
	{"xp": 90},
	{"xp": 160},
]
const MAX_UPGRADE_LEVEL: int = 3

var data: Dictionary = {}


func _ready() -> void:
	data = _default_data()
	if "--qa-save" in OS.get_cmdline_user_args():
		use_qa_dir()
	load_game()


func use_qa_dir() -> void:
	save_dir = "user://qa/"
	DirAccess.make_dir_recursive_absolute(save_dir)


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": 0,
		"scrap": 0,
		"xp": 0,
		"forge_level": 0,
		"altar_level": 0,
		"runs": 0,
		"wins": 0,
		"best_time": 0.0,
		"settings": {
			"music": 0.7,
			"sfx": 0.8,
			"fullscreen": false,
			"screen_shake": true,
			"flashes": true,
			"shake_intensity": 1.0,
			"auto_pause_unfocus": true,
			"keybindings": {},
		},
	}


# ─── Leitura / escrita ───────────────────────────────────────────────────────
func load_game() -> void:
	var loaded: Variant = _read_json(save_dir + SAVE_FILE)
	if loaded == null:
		loaded = _read_json(save_dir + BAK_FILE)
		if loaded != null:
			push_warning("[SaveManager] Save principal inválido; backup restaurado.")
	if loaded == null:
		data = _default_data()
		return
	data = _sanitize(loaded)


func save_game() -> void:
	var text: String = JSON.stringify(data, "\t")
	var f: FileAccess = FileAccess.open(save_dir + TMP_FILE, FileAccess.WRITE)
	if f == null:
		push_error("[SaveManager] Não foi possível gravar o save (%s)." % FileAccess.get_open_error())
		return
	f.store_string(text)
	f.close()
	var dir: DirAccess = DirAccess.open(save_dir)
	if dir == null:
		return
	if dir.file_exists(SAVE_FILE):
		if dir.file_exists(BAK_FILE):
			dir.remove(BAK_FILE)
		dir.copy(save_dir + SAVE_FILE, save_dir + BAK_FILE)
		dir.remove(SAVE_FILE)
	var err: int = dir.rename(TMP_FILE, SAVE_FILE)
	if err != OK:
		push_error("[SaveManager] Falha ao finalizar o save: %d" % err)


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed


func _sanitize(raw_in: Dictionary) -> Dictionary:
	# Mescla com os padrões e corrige tipos/limites — save antigo ou editado não quebra o jogo
	var raw: Dictionary = _migrate(raw_in)
	var clean: Dictionary = _default_data()
	for key in ["gold", "scrap", "xp", "runs", "wins"]:
		clean[key] = maxi(0, int(raw.get(key, 0)))
	for key in ["forge_level", "altar_level"]:
		clean[key] = clampi(int(raw.get(key, 0)), 0, MAX_UPGRADE_LEVEL)
	clean["best_time"] = maxf(0.0, float(raw.get("best_time", 0.0)))
	var s: Variant = raw.get("settings", {})
	if typeof(s) == TYPE_DICTIONARY:
		clean["settings"]["music"] = clampf(float(s.get("music", 0.7)), 0.0, 1.0)
		clean["settings"]["sfx"] = clampf(float(s.get("sfx", 0.8)), 0.0, 1.0)
		clean["settings"]["fullscreen"] = bool(s.get("fullscreen", false))
		clean["settings"]["screen_shake"] = bool(s.get("screen_shake", true))
		clean["settings"]["flashes"] = bool(s.get("flashes", true))
		clean["settings"]["shake_intensity"] = clampf(float(s.get("shake_intensity", 1.0 if bool(s.get("screen_shake", true)) else 0.0)), 0.0, 1.0)
		clean["settings"]["auto_pause_unfocus"] = bool(s.get("auto_pause_unfocus", true))
		var kb: Variant = s.get("keybindings", {})
		clean["settings"]["keybindings"] = kb if typeof(kb) == TYPE_DICTIONARY else {}
	return clean


# v1 → v2: adiciona shake_intensity (derivado de screen_shake), auto_pause_unfocus e keybindings
# sem tocar em nenhum dado pré-existente (gold, scrap, upgrades, etc.).
func _migrate(raw: Dictionary) -> Dictionary:
	var version: int = int(raw.get("version", 1))
	if version >= SAVE_VERSION:
		return raw
	var migrated: Dictionary = raw.duplicate(true)
	var s: Variant = migrated.get("settings", {})
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
	if not s.has("shake_intensity"):
		s["shake_intensity"] = 1.0 if bool(s.get("screen_shake", true)) else 0.0
	if not s.has("auto_pause_unfocus"):
		s["auto_pause_unfocus"] = true
	if not s.has("keybindings"):
		s["keybindings"] = {}
	migrated["settings"] = s
	migrated["version"] = SAVE_VERSION
	return migrated


# ─── Recursos ────────────────────────────────────────────────────────────────
func get_value(key: String) -> int:
	return int(data.get(key, 0))


func get_setting(key: String) -> Variant:
	var v: Variant = data["settings"].get(key)
	if v == null and key == "flashes":
		return true
	return v


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	if key == "shake_intensity":
		data["settings"]["screen_shake"] = float(value) > 0.01
	save_game()


# ─── Keybindings ─────────────────────────────────────────────────────────────
func get_keybindings() -> Dictionary:
	return data["settings"].get("keybindings", {})


func set_keybinding(action: String, events: Array) -> void:
	data["settings"]["keybindings"][action] = events
	save_game()


func reset_keybindings() -> void:
	data["settings"]["keybindings"] = {}
	save_game()


func apply_run_result(result: Dictionary) -> void:
	# Chamado UMA vez por run pelo GameManager (ver idempotência lá)
	data["gold"] = get_value("gold") + int(result.get("gold", 0))
	data["scrap"] = get_value("scrap") + int(result.get("scrap", 0))
	data["xp"] = get_value("xp") + int(result.get("xp", 0))
	data["runs"] = get_value("runs") + 1
	if bool(result.get("victory", false)):
		data["wins"] = get_value("wins") + 1
	data["best_time"] = maxf(float(data.get("best_time", 0.0)), float(result.get("time", 0.0)))
	save_game()


# ─── Melhorias da taverna ────────────────────────────────────────────────────
func get_upgrade_cost(station: String) -> Dictionary:
	var level: int = get_value(station + "_level")
	if level >= MAX_UPGRADE_LEVEL:
		return {}
	if station == "forge":
		return FORGE_COSTS[level]
	return ALTAR_COSTS[level]


func can_afford(cost: Dictionary) -> bool:
	if cost.is_empty():
		return false
	for res in cost.keys():
		if get_value(res) < int(cost[res]):
			return false
	return true


func purchase_upgrade(station: String) -> bool:
	var cost: Dictionary = get_upgrade_cost(station)
	if not can_afford(cost):
		return false
	for res in cost.keys():
		data[res] = get_value(res) - int(cost[res])
	data[station + "_level"] = get_value(station + "_level") + 1
	save_game()
	return true


func reset_progress() -> void:
	var settings: Dictionary = data["settings"].duplicate()
	data = _default_data()
	data["settings"] = settings
	save_game()

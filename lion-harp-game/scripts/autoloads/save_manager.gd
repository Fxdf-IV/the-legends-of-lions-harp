# scripts/autoloads/save_manager.gd
# Progresso persistente entre runs (taverna, recursos, configurações).
# Gravação segura: escreve em arquivo temporário, guarda backup e só então troca.
extends Node

# Pasta do save; testes automáticos trocam para user://qa/ para não tocar no progresso real
var save_dir: String = "user://"
const SAVE_FILE: String = "lions_harp_save.json"
const TMP_FILE: String = "lions_harp_save.tmp"
const BAK_FILE: String = "lions_harp_save.bak"
const ACTIVE_SLOT_FILE: String = "active_slot.txt"
const MAX_SLOTS: int = 1
const SAVE_VERSION: int = 5
const MAX_TAVERN_LEVEL: int = 5

const TAVERN_TIERS: Dictionary = {
	1: {
		"name": "Ruína Humilde",
		"desc": "Taverna em estado precário: apenas Forja improvisada, Altar gasto, Boneco de Treino e saída.",
		"stations": ["forge", "altar", "door"],
		"patron_slots": 0,
		"cost": {},
	},
	2: {
		"name": "Pouso Reerguido",
		"desc": "Abre Cozinha do Taverneiro e Mural de Contratos; janelas reparadas e iluminação mais quente.",
		"stations": ["kitchen", "board"],
		"patron_slots": 2,
		"cost": {"gold": 45, "scrap": 25},
	},
	3: {
		"name": "Salão Vivo",
		"desc": "Restaura Crônica da Harpa e Quarto do Herói com tapete central e estantes.",
		"stations": ["chronicle", "hero_room"],
		"patron_slots": 4,
		"cost": {"gold": 90, "scrap": 45},
	},
	4: {
		"name": "Estalagem Próspera",
		"desc": "Atrai o Bardo Orfeo e o Mercado de Caravana rotativo.",
		"stations": ["caravan", "bard"],
		"patron_slots": 6,
		"cost": {"gold": 150, "scrap": 70},
	},
	5: {
		"name": "Salão de Elite",
		"desc": "Acabamento nobre da Lion's Harp e Relicário da Harpa (Glifos) restaurado.",
		"stations": ["relics"],
		"patron_slots": 9,
		"cost": {"gold": 240, "scrap": 110},
	},
}

var active_slot: int = 1

const LORE_CODEX: Array = [
	{
		"id": "harp_origin",
		"title": "A Harpa do Leão",
		"subtitle": "Relíquia da Fundação",
		"body": "Forjada em bronze e crina solar para selar a Cripta Sob a Taverna. Enquanto suas cordas vibrarem na superfície, os mortos não alcançam a superfície.",
	},
	{
		"id": "azlan_oath",
		"title": "O Juramento de Azlan",
		"subtitle": "Crônica do Guerreiro Leonino",
		"body": "Azlan recusou escudos pesados para dominar três lâminas em sequência. A troca rítmica compensa o recuo tático em -35% quando encara a horda de frente.",
	},
	{
		"id": "plasma_forge",
		"title": "Alquimia das Fusões",
		"subtitle": "Notas de Borin",
		"body": "Fogo marca, Raio detona em Plasma; Gelo paralisa no trovão; Veneno abre feridas para o incêndio ácido. Duas infusões no ápice mudam o rumo de qualquer incursão.",
	},
	{
		"id": "iron_knight",
		"title": "Cavaleiro Couraçado",
		"subtitle": "Registro da 2ª Profundeza",
		"body": "Antigo capitão da guarda real. Sua armadura segura golpes apressados até que o Ponteiro de Ferro quebre sua postura.",
	},
	{
		"id": "plague_seal",
		"title": "O Selo da Peste",
		"subtitle": "Último Andar da Demo",
		"body": "Abaixo do minuto dez, os ossuários exalam esporos que respondem apenas às chamas purificadoras ou ao avanço implacável da Forma Bestial.",
	},
	{
		"id": "tavern_keepers",
		"title": "Fogo na Lareira",
		"subtitle": "Caderno de Garrett",
		"body": "Enquanto Borin tempera o aço e o caldeirão ferve, cada incursão retorna em sucata, contratos cumpridos e novas canções para a Lion's Harp.",
	},
]

# Catálogo de contratos disponíveis no Mural da Taverna (ver update_contract_progress/claim_contract)
const CONTRACT_POOL: Array = [
	{"id": "kills_40", "title": "Limpeza da Cripta: abata 40 inimigos", "stat": "kills", "target": 40, "reward_scrap": 15, "reward_gold": 15},
	{"id": "boss_1", "title": "Caçador de Elite: derrote 1 chefe", "stat": "bosses_killed", "target": 1, "reward_scrap": 20, "reward_gold": 25},
	{"id": "active_8", "title": "Habilidade Precisa: acerte 8 inimigos com sua Habilidade Ativa", "stat": "active_skill_hits", "target": 8, "reward_scrap": 15, "reward_gold": 20},
	{"id": "fusion_1", "title": "Alquimista Bélico: desperte uma Fusão Elite na run", "stat": "fusions_count", "target": 1, "reward_scrap": 25, "reward_gold": 30},
	{"id": "no_fountain", "title": "Sangue Frio: vença ou sobreviva sem usar a Fonte", "stat": "no_fountain_win", "target": 1, "reward_scrap": 30, "reward_gold": 35},
	{"id": "fire_kills_15", "title": "Chama Purificadora: abata 15 inimigos usando arma de Fogo", "stat": "fire_kills", "target": 15, "reward_scrap": 18, "reward_gold": 22},
]

# Glifos de Relíquia (desbloqueados com Relíquias no Relicário da Harpa na Taverna)
const RELIC_GLYPHS: Dictionary = {
	"vanguard": {"title": "Glifo da Vanguarda", "desc": "+10% de dano global e inicia a run com +18 de Escudo de Absorção.", "cost": 1},
	"alchemist": {"title": "Glifo do Alquimista", "desc": "+25% de dano elemental/infusões e +1 Reroll inicial.", "cost": 1},
	"reaper": {"title": "Glifo do Ceifador", "desc": "Cada abate cura +1,5 HP e concede +1,5% de carga da Ultimate.", "cost": 1},
	"bastion": {"title": "Glifo do Bastião", "desc": "+15 de HP máximo e -12% de dano recebido.", "cost": 1},
}

# Conquistas permanentes (GDD §11 — exibidas na Crônica da Harpa, +20 Ouro ao desbloquear)
const ACHIEVEMENTS: Array = [
	{"id": "first_win", "title": "Primeira Vitória", "desc": "Purge a cripta e vença uma incursão completa."},
	{"id": "slayer_100", "title": "Ceifador de Hordas", "desc": "Abata 100 inimigos acumulados entre runs."},
	{"id": "boss_hunter_3", "title": "Matador de Titãs", "desc": "Derrote 3 chefes acumulados entre runs."},
	{"id": "fusion_master", "title": "Fusão Elite", "desc": "Desperte Plasma, Gelo-Trovão ou Veneno Ácido em combate."},
	{"id": "relic_collector", "title": "Guardião de Relíquias", "desc": "Obtenha uma Relíquia no Portal de Desafio ou Lorde da Peste."},
	{"id": "glyph_bearer", "title": "Portador de Glifo", "desc": "Desbloqueie um Glifo no Relicário da Harpa."},
	{"id": "endless_5m", "title": "Sobrevivente do Abismo", "desc": "Sobreviva por 5 minutos ou mais no Modo Infinito."},
	{"id": "five_heroes", "title": "Companhia da Harpa", "desc": "Entre na dungeon com todos os 5 heróis do elenco."},
	{"id": "streak_25", "title": "Frenesi Imparável", "desc": "Alcance uma Sequência de Abates de ×25 em combate."},
	{"id": "nightmare_win", "title": "Lenda da Harpa", "desc": "Conquiste uma vitória na dificuldade Pesadelo."},
]

# Mercado de Caravana (GDD §10): muda a cada 3 runs baseado em runs / 3
const CARAVAN_STOCK: Array = [
	{"id": "extra_reroll", "title": "Dados Dourados da Caravana", "desc": "Inicia a próxima run com +2 Rerolls extras.", "cost": 25},
	{"id": "start_crystal", "title": "Estilhaço de Retorno", "desc": "Inicia a próxima run já com Cristal de Fuga (extração disponível).", "cost": 35},
	{"id": "swift_boots", "title": "Botas de Seda Sombria", "desc": "Inicia a próxima run com +12% de velocidade de movimento.", "cost": 25},
	{"id": "start_level_2", "title": "Pergaminho do Veterano", "desc": "Concede +1 Level Up imediato logo após escolher o kit inicial.", "cost": 40},
]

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
	active_slot = 1 if MAX_SLOTS <= 1 else _read_active_slot()
	load_game()


func use_qa_dir() -> void:
	save_dir = "user://qa/"
	DirAccess.make_dir_recursive_absolute(save_dir)


func _slot_file(slot: int, suffix: String) -> String:
	var s: int = clampi(slot, 1, MAX_SLOTS)
	if s == 1:
		return "lions_harp_save." + suffix
	return "lions_harp_save_slot%d.%s" % [s, suffix]


func _read_active_slot() -> int:
	var path: String = save_dir + ACTIVE_SLOT_FILE
	if not FileAccess.file_exists(path):
		return 1
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 1
	var txt: String = f.get_as_text().strip_edges()
	f.close()
	var parsed: int = int(txt) if txt.is_valid_int() else 1
	return clampi(parsed, 1, MAX_SLOTS)


func _write_active_slot(slot: int) -> void:
	if MAX_SLOTS <= 1:
		return
	var f: FileAccess = FileAccess.open(save_dir + ACTIVE_SLOT_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(str(clampi(slot, 1, MAX_SLOTS)))
		f.close()


func select_slot(slot: int) -> void:
	active_slot = clampi(slot, 1, MAX_SLOTS)
	_write_active_slot(active_slot)
	load_game()


func get_slot_summary(slot: int) -> Dictionary:
	var s: int = clampi(slot, 1, MAX_SLOTS)
	var path: String = save_dir + _slot_file(s, "json")
	var exists: bool = FileAccess.file_exists(path) or FileAccess.file_exists(save_dir + _slot_file(s, "bak"))
	var d: Dictionary
	if s == active_slot:
		d = data
	else:
		var loaded: Variant = _read_json(path)
		if loaded == null:
			loaded = _read_json(save_dir + _slot_file(s, "bak"))
		d = _sanitize(loaded) if typeof(loaded) == TYPE_DICTIONARY else _default_data()
	return {
		"slot": s,
		"exists": exists,
		"runs": int(d.get("runs", 0)),
		"wins": int(d.get("wins", 0)),
		"gold": int(d.get("gold", 0)),
		"scrap": int(d.get("scrap", 0)),
		"forge_level": int(d.get("forge_level", 0)),
		"altar_level": int(d.get("altar_level", 0)),
		"lore_count": (d.get("lore_fragments", []) as Array).size() if typeof(d.get("lore_fragments", [])) == TYPE_ARRAY else 0,
	}


func delete_slot(slot: int) -> void:
	var s: int = clampi(slot, 1, MAX_SLOTS)
	var dir: DirAccess = DirAccess.open(save_dir)
	if dir != null:
		for suf in ["json", "bak", "tmp"]:
			var fname: String = _slot_file(s, suf)
			if dir.file_exists(fname):
				dir.remove(fname)
	if s == active_slot:
		var settings: Dictionary = data["settings"].duplicate(true)
		data = _default_data()
		data["settings"] = settings
		data["contracts"] = _initial_contracts()


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"gold": 0,
		"scrap": 0,
		"xp": 0,
		"relics": 0,
		"forge_level": 0,
		"altar_level": 0,
		"tavern_level": 1,
		"runs": 0,
		"wins": 0,
		"best_time": 0.0,
		"active_meal": "",
		"caravan_buff": "",
		"preferred_mode": "demo",
		"preferred_biome": -1,
		"difficulty": "normal",
		"selected_hero": "azlan",
		"unlocked_glyphs": [],
		"active_glyph": "",
		"achievements": [],
		"heroes_played": [],
		"best_endless_time": 0.0,
		"best_killstreak": 0,
		"total_kills": 0,
		"total_bosses": 0,
		"contracts": [],
		"run_history": [],
		"bestiary": {},
		"lore_fragments": [],
		"settings": {
			"music": 0.7,
			"sfx": 0.8,
			"fullscreen": false,
			"screen_shake": true,
			"flashes": true,
			"hd2d_dof": true,
			"camera_lookahead": true,
			"shake_intensity": 1.0,
			"auto_pause_unfocus": true,
			"high_contrast": false,
			"keybindings": {},
		},
	}


# ─── Leitura / escrita ───────────────────────────────────────────────────────
func load_game() -> void:
	var save_f: String = _slot_file(active_slot, "json")
	var bak_f: String = _slot_file(active_slot, "bak")
	var loaded: Variant = _read_json(save_dir + save_f)
	if loaded == null:
		loaded = _read_json(save_dir + bak_f)
		if loaded != null:
			push_warning("[SaveManager] Save principal inválido; backup restaurado.")
	if loaded == null:
		data = _default_data()
		data["contracts"] = _initial_contracts()
		return
	data = _sanitize(loaded)


func save_game() -> void:
	var save_f: String = _slot_file(active_slot, "json")
	var tmp_f: String = _slot_file(active_slot, "tmp")
	var bak_f: String = _slot_file(active_slot, "bak")
	var text: String = JSON.stringify(data, "\t")
	var f: FileAccess = FileAccess.open(save_dir + tmp_f, FileAccess.WRITE)
	if f == null:
		push_error("[SaveManager] Não foi possível gravar o save (%s)." % FileAccess.get_open_error())
		return
	f.store_string(text)
	f.close()
	var dir: DirAccess = DirAccess.open(save_dir)
	if dir == null:
		return
	if dir.file_exists(save_f):
		if dir.file_exists(bak_f):
			dir.remove(bak_f)
		dir.copy(save_dir + save_f, save_dir + bak_f)
		dir.remove(save_f)
	var err: int = dir.rename(tmp_f, save_f)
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
	for key in ["gold", "scrap", "xp", "relics", "runs", "wins"]:
		clean[key] = maxi(0, int(raw.get(key, 0)))
	for key in ["forge_level", "altar_level"]:
		clean[key] = clampi(int(raw.get(key, 0)), 0, MAX_UPGRADE_LEVEL)
	clean["tavern_level"] = clampi(int(raw.get("tavern_level", 1)), 1, MAX_TAVERN_LEVEL)
	clean["best_time"] = maxf(0.0, float(raw.get("best_time", 0.0)))
	var s: Variant = raw.get("settings", {})
	if typeof(s) == TYPE_DICTIONARY:
		clean["settings"]["music"] = clampf(float(s.get("music", 0.7)), 0.0, 1.0)
		clean["settings"]["sfx"] = clampf(float(s.get("sfx", 0.8)), 0.0, 1.0)
		clean["settings"]["fullscreen"] = bool(s.get("fullscreen", false))
		clean["settings"]["screen_shake"] = bool(s.get("screen_shake", true))
		clean["settings"]["flashes"] = bool(s.get("flashes", true))
		clean["settings"]["hd2d_dof"] = bool(s.get("hd2d_dof", true))
		clean["settings"]["camera_lookahead"] = bool(s.get("camera_lookahead", true))
		clean["settings"]["shake_intensity"] = clampf(float(s.get("shake_intensity", 1.0 if bool(s.get("screen_shake", true)) else 0.0)), 0.0, 1.0)
		clean["settings"]["auto_pause_unfocus"] = bool(s.get("auto_pause_unfocus", true))
		clean["settings"]["high_contrast"] = bool(s.get("high_contrast", false))
		var kb: Variant = s.get("keybindings", {})
		clean["settings"]["keybindings"] = kb if typeof(kb) == TYPE_DICTIONARY else {}

	clean["active_meal"] = String(raw.get("active_meal", ""))
	if not clean["active_meal"] in ["", "stew", "mead", "bread"]:
		clean["active_meal"] = ""
	clean["caravan_buff"] = String(raw.get("caravan_buff", ""))
	if not clean["caravan_buff"] in ["", "extra_reroll", "start_crystal", "swift_boots", "start_level_2"]:
		clean["caravan_buff"] = ""
	clean["preferred_mode"] = String(raw.get("preferred_mode", "demo"))
	if not clean["preferred_mode"] in ["demo", "short", "endless"]:
		clean["preferred_mode"] = "demo"
	clean["preferred_biome"] = clampi(int(raw.get("preferred_biome", -1)), -1, 2)
	var diff_raw: String = String(raw.get("difficulty", "normal"))
	clean["difficulty"] = diff_raw if diff_raw in ["normal", "veteran", "nightmare"] else "normal"
	clean["best_killstreak"] = maxi(0, int(raw.get("best_killstreak", 0)))
	clean["selected_hero"] = String(raw.get("selected_hero", "azlan"))
	if not clean["selected_hero"] in ["azlan", "mage", "rogue", "paladin", "cleric"]:
		clean["selected_hero"] = "azlan"
	clean["best_endless_time"] = maxf(0.0, float(raw.get("best_endless_time", 0.0)))
	clean["total_kills"] = maxi(0, int(raw.get("total_kills", 0)))
	clean["total_bosses"] = maxi(0, int(raw.get("total_bosses", 0)))
	var ach_clean: Array = []
	var ach_raw: Variant = raw.get("achievements", [])
	if typeof(ach_raw) == TYPE_ARRAY:
		for aid in ach_raw:
			var sa: String = String(aid)
			if sa != "" and not (sa in ach_clean):
				ach_clean.append(sa)
	clean["achievements"] = ach_clean
	var hp_clean: Array = []
	var hp_raw: Variant = raw.get("heroes_played", [])
	if typeof(hp_raw) == TYPE_ARRAY:
		for hid in hp_raw:
			var sh: String = String(hid)
			if sh in ["azlan", "mage", "rogue", "paladin", "cleric"] and not (sh in hp_clean):
				hp_clean.append(sh)
	clean["heroes_played"] = hp_clean
	var ug: Variant = raw.get("unlocked_glyphs", [])
	var ug_clean: Array = []
	if typeof(ug) == TYPE_ARRAY:
		for gid in ug:
			var sg: String = String(gid)
			if RELIC_GLYPHS.has(sg) and not (sg in ug_clean):
				ug_clean.append(sg)
	clean["unlocked_glyphs"] = ug_clean
	var ag: String = String(raw.get("active_glyph", ""))
	clean["active_glyph"] = ag if ag in ug_clean else ""
	clean["contracts"] = _sanitize_contracts(raw.get("contracts", []))
	var rh: Variant = raw.get("run_history", [])
	clean["run_history"] = (rh as Array).slice(0, 10) if typeof(rh) == TYPE_ARRAY else []
	var bst: Variant = raw.get("bestiary", {})
	var bst_clean: Dictionary = {}
	if typeof(bst) == TYPE_DICTIONARY:
		for k in bst.keys():
			bst_clean[String(k)] = maxi(0, int(bst[k]))
	clean["bestiary"] = bst_clean
	var lf: Variant = raw.get("lore_fragments", [])
	var lf_clean: Array = []
	if typeof(lf) == TYPE_ARRAY:
		for lid in lf:
			var s_lid: String = String(lid)
			if s_lid != "" and not (s_lid in lf_clean):
				lf_clean.append(s_lid)
	clean["lore_fragments"] = lf_clean
	return clean


func _sanitize_contracts(contracts_in: Variant) -> Array:
	var contracts: Array = []
	if typeof(contracts_in) == TYPE_ARRAY:
		for c in contracts_in:
			if typeof(c) != TYPE_DICTIONARY:
				continue
			var id: String = String(c.get("id", ""))
			var pool_def: Dictionary = _contract_def(id)
			if pool_def.is_empty():
				continue
			var target: int = int(c.get("target", pool_def["target"]))
			contracts.append({
				"id": id,
				"title": String(c.get("title", pool_def["title"])),
				"stat": String(c.get("stat", pool_def["stat"])),
				"target": target,
				"progress": clampi(int(c.get("progress", 0)), 0, target),
				"reward_scrap": int(c.get("reward_scrap", pool_def["reward_scrap"])),
				"reward_gold": int(c.get("reward_gold", pool_def["reward_gold"])),
				"claimed": bool(c.get("claimed", false)),
			})
	if contracts.is_empty():
		contracts = _initial_contracts()
	return contracts


func _contract_def(id: String) -> Dictionary:
	for c in CONTRACT_POOL:
		if String(c["id"]) == id:
			return c
	return {}


func _make_contract(def: Dictionary) -> Dictionary:
	return {
		"id": def["id"],
		"title": def["title"],
		"stat": def["stat"],
		"target": int(def["target"]),
		"progress": 0,
		"reward_scrap": int(def["reward_scrap"]),
		"reward_gold": int(def["reward_gold"]),
		"claimed": false,
	}


func _initial_contracts() -> Array:
	var picked: Array = []
	for i in range(mini(3, CONTRACT_POOL.size())):
		picked.append(_make_contract(CONTRACT_POOL[i]))
	return picked


func _pick_replacement_contract(active_ids: Array) -> Dictionary:
	for def in CONTRACT_POOL:
		if not String(def["id"]) in active_ids:
			return _make_contract(def)
	return {}


# v1/v2 → v3: adiciona shake_intensity/auto_pause_unfocus/keybindings (v2) e
# active_meal/preferred_mode/contracts (v3) sem tocar em dados pré-existentes
# (gold, scrap, xp, forge_level, altar_level, runs, wins, best_time, settings).
func _migrate(raw: Dictionary) -> Dictionary:
	var version: int = int(raw.get("version", 1))
	if version >= SAVE_VERSION:
		return raw
	var migrated: Dictionary = raw.duplicate(true)
	if version < 2:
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
	if version < 3:
		if not migrated.has("active_meal"):
			migrated["active_meal"] = ""
		if not migrated.has("preferred_mode"):
			migrated["preferred_mode"] = "demo"
		if not migrated.has("contracts"):
			migrated["contracts"] = []
	if version < 4:
		if not migrated.has("run_history"):
			migrated["run_history"] = []
		if not migrated.has("bestiary"):
			migrated["bestiary"] = {}
		if not migrated.has("lore_fragments"):
			migrated["lore_fragments"] = []
	if version < 5:
		if not migrated.has("tavern_level"):
			migrated["tavern_level"] = 1
	migrated["version"] = SAVE_VERSION
	return migrated


# ─── Recursos ────────────────────────────────────────────────────────────────
func get_value(key: String) -> int:
	return int(data.get(key, 0))


func add_relic(amount: int = 1) -> void:
	if amount <= 0:
		return
	data["relics"] = get_value("relics") + amount
	save_game()


func is_glyph_unlocked(glyph_id: String) -> bool:
	var ug: Array = data.get("unlocked_glyphs", [])
	return glyph_id in ug


func unlock_glyph(glyph_id: String) -> bool:
	if not RELIC_GLYPHS.has(glyph_id) or is_glyph_unlocked(glyph_id):
		return false
	var cost: int = int(RELIC_GLYPHS[glyph_id].get("cost", 1))
	if get_value("relics") < cost:
		return false
	data["relics"] = get_value("relics") - cost
	var ug: Array = data.get("unlocked_glyphs", [])
	ug.append(glyph_id)
	data["unlocked_glyphs"] = ug
	if String(data.get("active_glyph", "")) == "":
		data["active_glyph"] = glyph_id
	save_game()
	return true


func equip_glyph(glyph_id: String) -> bool:
	if glyph_id != "" and not is_glyph_unlocked(glyph_id):
		return false
	data["active_glyph"] = glyph_id
	save_game()
	return true


func record_hero_played(hero_id: String) -> void:
	if not hero_id in ["azlan", "mage", "rogue", "paladin", "cleric"]:
		return
	var hp_list: Array = data.get("heroes_played", [])
	if not (hero_id in hp_list):
		hp_list.append(hero_id)
		data["heroes_played"] = hp_list
		save_game()


func unlock_achievement(ach_id: String) -> bool:
	var achs: Array = data.get("achievements", [])
	if ach_id in achs:
		return false
	for entry in ACHIEVEMENTS:
		if String(entry["id"]) == ach_id:
			achs.append(ach_id)
			data["achievements"] = achs
			data["gold"] = get_value("gold") + 20
			save_game()
			return true
	return false


func evaluate_achievements(stats: Dictionary) -> Array:
	data["total_kills"] = get_value("total_kills") + maxi(0, int(stats.get("kills", 0)))
	data["total_bosses"] = get_value("total_bosses") + maxi(0, int(stats.get("bosses_killed", 0)))
	if String(stats.get("mode", "")) == "endless":
		data["best_endless_time"] = maxf(float(data.get("best_endless_time", 0.0)), float(stats.get("time", 0.0)))
	var checks: Array = [
		["first_win", bool(stats.get("victory", false))],
		["slayer_100", get_value("total_kills") >= 100],
		["boss_hunter_3", get_value("total_bosses") >= 3],
		["fusion_master", int(stats.get("fusions_count", 0)) > 0],
		["relic_collector", get_value("relics") > 0 or not (data.get("unlocked_glyphs", []) as Array).is_empty()],
		["glyph_bearer", not (data.get("unlocked_glyphs", []) as Array).is_empty()],
		["endless_5m", String(stats.get("mode", "")) == "endless" and float(stats.get("time", 0.0)) >= 300.0],
		["five_heroes", (data.get("heroes_played", []) as Array).size() >= 5],
		["streak_25", maxi(int(stats.get("best_killstreak", 0)), get_value("best_killstreak")) >= 25],
		["nightmare_win", bool(stats.get("victory", false)) and String(stats.get("difficulty", "normal")) == "nightmare"],
	]
	var unlocked_titles: Array = []
	for pair in checks:
		var aid: String = String(pair[0])
		if bool(pair[1]) and unlock_achievement(aid):
			for entry in ACHIEVEMENTS:
				if String(entry["id"]) == aid:
					unlocked_titles.append(String(entry["title"]))
	save_game()
	return unlocked_titles


func get_setting(key: String) -> Variant:
	var v: Variant = data["settings"].get(key)
	if v == null and (key == "flashes" or key == "hd2d_dof" or key == "camera_lookahead"):
		return true
	if v == null and key == "high_contrast":
		return false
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


func get_tavern_level() -> int:
	return clampi(int(data.get("tavern_level", 1)), 1, MAX_TAVERN_LEVEL)


func get_tavern_tier_def(level: int = -1) -> Dictionary:
	var lv: int = get_tavern_level() if level < 0 else clampi(level, 1, MAX_TAVERN_LEVEL)
	return TAVERN_TIERS.get(lv, TAVERN_TIERS[1])


func get_tavern_upgrade_cost() -> Dictionary:
	var lv: int = get_tavern_level()
	if lv >= MAX_TAVERN_LEVEL:
		return {}
	return (TAVERN_TIERS.get(lv + 1, {}) as Dictionary).get("cost", {})


func upgrade_tavern() -> bool:
	var lv: int = get_tavern_level()
	if lv >= MAX_TAVERN_LEVEL:
		return false
	var cost: Dictionary = get_tavern_upgrade_cost()
	if not can_afford(cost):
		return false
	for res in cost.keys():
		data[res] = get_value(res) - int(cost[res])
	data["tavern_level"] = lv + 1
	save_game()
	return true


func is_tavern_station_unlocked(station_id: String) -> bool:
	var lv: int = get_tavern_level()
	for i in range(1, lv + 1):
		var tdef: Dictionary = TAVERN_TIERS.get(i, {})
		var st: Array = tdef.get("stations", [])
		if station_id in st:
			return true
	return false


func get_tavern_patron_capacity(level: int = -1) -> int:
	return int(get_tavern_tier_def(level).get("patron_slots", 0))


# ─── Cozinha (refeições) ─────────────────────────────────────────────────────
func buy_meal(meal_id: String, gold_cost: int) -> bool:
	if not meal_id in ["stew", "mead", "bread"]:
		return false
	if get_value("gold") < gold_cost:
		return false
	data["gold"] = get_value("gold") - gold_cost
	data["active_meal"] = meal_id
	save_game()
	return true


func consume_active_meal() -> String:
	var meal: String = String(data.get("active_meal", ""))
	data["active_meal"] = ""
	save_game()
	return meal


# ─── Mercado de Caravana (rotativo a cada 3 runs) ────────────────────────────
func get_caravan_offers() -> Array:
	var rot: int = int(get_value("runs") / 3)
	var n: int = CARAVAN_STOCK.size()
	if n == 0:
		return []
	var a: Dictionary = CARAVAN_STOCK[(rot * 2) % n].duplicate()
	var b: Dictionary = CARAVAN_STOCK[(rot * 2 + 1) % n].duplicate()
	return [a, b]


func buy_caravan_item(item_id: String, gold_cost: int) -> bool:
	if not item_id in ["extra_reroll", "start_crystal", "swift_boots", "start_level_2"]:
		return false
	if get_value("gold") < gold_cost:
		return false
	data["gold"] = get_value("gold") - gold_cost
	data["caravan_buff"] = item_id
	save_game()
	return true


func consume_caravan_buff() -> String:
	var buff: String = String(data.get("caravan_buff", ""))
	data["caravan_buff"] = ""
	save_game()
	return buff


# ─── Mural de Contratos ──────────────────────────────────────────────────────
func get_contracts() -> Array:
	return data.get("contracts", [])


func update_contract_progress(stats: Dictionary) -> Array:
	var completed_titles: Array = []
	var contracts: Array = data.get("contracts", [])
	for c in contracts:
		if bool(c.get("claimed", false)):
			continue
		var target: int = int(c.get("target", 0))
		if int(c.get("progress", 0)) >= target:
			continue
		var stat: String = String(c.get("stat", ""))
		var gained: int = 0
		if stat == "no_fountain_win":
			gained = 1 if (bool(stats.get("victory", false)) and not bool(stats.get("fountain_used", false))) else 0
		else:
			gained = int(stats.get(stat, 0))
		c["progress"] = clampi(int(c.get("progress", 0)) + gained, 0, target)
		if int(c["progress"]) >= target:
			completed_titles.append(String(c.get("title", "")))
	data["contracts"] = contracts
	save_game()
	return completed_titles


func claim_contract(contract_id: String) -> bool:
	var contracts: Array = data.get("contracts", [])
	for i in range(contracts.size()):
		var c: Dictionary = contracts[i]
		if String(c.get("id", "")) != contract_id:
			continue
		if bool(c.get("claimed", false)) or int(c.get("progress", 0)) < int(c.get("target", 0)):
			return false
		data["gold"] = get_value("gold") + int(c.get("reward_gold", 0))
		data["scrap"] = get_value("scrap") + int(c.get("reward_scrap", 0))
		var active_ids: Array = []
		for cc in contracts:
			active_ids.append(String(cc.get("id", "")))
		var replacement: Dictionary = _pick_replacement_contract(active_ids)
		contracts[i] = replacement if not replacement.is_empty() else _mark_claimed(c)
		data["contracts"] = contracts
		save_game()
		return true
	return false


func _mark_claimed(c: Dictionary) -> Dictionary:
	c["claimed"] = true
	return c


# ─── Crônica da Harpa: Bestiário, Lore e Histórico de Runs ───────────────────
func record_bestiary(kills_by_type: Dictionary) -> void:
	if kills_by_type.is_empty():
		return
	var bst: Dictionary = data.get("bestiary", {})
	if typeof(bst) != TYPE_DICTIONARY:
		bst = {}
	for k in kills_by_type.keys():
		var tid: String = String(k)
		bst[tid] = int(bst.get(tid, 0)) + maxi(0, int(kills_by_type[k]))
	data["bestiary"] = bst
	save_game()


func unlock_lore(lore_id: String) -> bool:
	if lore_id == "":
		return false
	var list: Array = data.get("lore_fragments", [])
	if lore_id in list:
		return false
	list.append(lore_id)
	data["lore_fragments"] = list
	save_game()
	return true


func get_next_locked_lore() -> Dictionary:
	var unlocked: Array = data.get("lore_fragments", [])
	for entry in LORE_CODEX:
		if not (String(entry["id"]) in unlocked):
			return entry
	return LORE_CODEX[randi() % LORE_CODEX.size()]


func record_run_history(entry: Dictionary) -> void:
	var hist: Array = data.get("run_history", [])
	if typeof(hist) != TYPE_ARRAY:
		hist = []
	hist.push_front(entry)
	if hist.size() > 10:
		hist = hist.slice(0, 10)
	data["run_history"] = hist
	save_game()


func reset_progress() -> void:
	var settings: Dictionary = data["settings"].duplicate()
	data = _default_data()
	data["settings"] = settings
	data["contracts"] = _initial_contracts()
	save_game()

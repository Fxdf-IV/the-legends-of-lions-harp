# scripts/autoloads/run_data.gd
# Dados da run atual: atributos, armas, infusões, nível, XP, recursos.
# Resetado inteiramente ao iniciar uma nova run (start_new_run).
extends Node

# ─── Constantes ──────────────────────────────────────────────────────────────
const MAX_ATTRIBUTE: int = 20
const MAX_WEAPON_SLOTS: int = 3
const MAX_INFUSION_LEVEL: int = 3
const MAX_KIT_LEVEL: int = 3
const BASE_HP: int = 100

const WEAPON_SWORD: String = "res://resources/weapons/weapon_long_sword_data.tres"
const WEAPON_AXE: String = "res://resources/weapons/weapon_heavy_axe_data.tres"
const WEAPON_SPEAR: String = "res://resources/weapons/weapon_spear_data.tres"
const WEAPON_STAFF: String = "res://resources/weapons/weapon_arcane_staff_data.tres"
const WEAPON_TOME: String = "res://resources/weapons/weapon_flame_tome_data.tres"
const WEAPON_ORB: String = "res://resources/weapons/weapon_volt_orb_data.tres"
const SPELL_FLAME_DART: String = "res://resources/weapons/weapon_spell_flame_dart.tres"
const SPELL_ARCANE_MISSILE: String = "res://resources/weapons/weapon_spell_arcane_missile.tres"
const SPELL_CHROMATIC_ORB: String = "res://resources/weapons/weapon_spell_chromatic_orb.tres"
const SPELL_GLACIAL_RAY: String = "res://resources/weapons/weapon_spell_glacial_ray.tres"
const SPELL_EMBER_CONE: String = "res://resources/weapons/weapon_spell_ember_cone.tres"
const SPELL_ARCANE_BONFIRE: String = "res://resources/weapons/weapon_spell_arcane_bonfire.tres"
const SPELL_GALVANIC_TOUCH: String = "res://resources/weapons/weapon_spell_galvanic_touch.tres"
const SPELL_CHILL_TOUCH: String = "res://resources/weapons/weapon_spell_chill_touch.tres"

# 8 Magias Arcanas oficiais de Edwin (GDD §6.2 & heroi_02_edwin.md §4.1)
const EDWIN_SPELLS: Array = [
	{"id": "flame_dart", "path": SPELL_FLAME_DART, "title": "Dardo de Chamas", "desc": "Projétil ígneo com queimadura contínua (INT). Alcance longo.", "color": Color(0.96, 0.58, 0.28)},
	{"id": "arcane_missile", "path": SPELL_ARCANE_MISSILE, "title": "Míssil Arcano", "desc": "Dispara 3 mísseis teleguiados que perseguem os alvos e nunca erram.", "color": Color(0.68, 0.48, 1.0)},
	{"id": "chromatic_orb", "path": SPELL_CHROMATIC_ORB, "title": "Orbe Cromático", "desc": "Orbe instável de explosão em área; sinergia extra com qualquer Infusão.", "color": Color(0.82, 0.65, 1.0)},
	{"id": "glacial_ray", "path": SPELL_GLACIAL_RAY, "title": "Raio Glacial", "desc": "Feixe congelante perfurante que atravessa inimigos e reduz velocidade.", "color": Color(0.52, 0.88, 0.96)},
	{"id": "ember_cone", "path": SPELL_EMBER_CONE, "title": "Cone de Brasas", "desc": "Rajada curta em cone frontal que incendeia grupos próximos.", "color": Color(1.0, 0.54, 0.26)},
	{"id": "arcane_bonfire", "path": SPELL_ARCANE_BONFIRE, "title": "Fogueira Arcana", "desc": "Invoca zona de fogo persistente no solo que controla espaço e inflama graxa.", "color": Color(1.0, 0.62, 0.25)},
	{"id": "galvanic_touch", "path": SPELL_GALVANIC_TOUCH, "title": "Toque Galvânico", "desc": "Descarga elétrica de curto alcance que atordoa e empurra cercos.", "color": Color(0.55, 0.90, 1.0)},
	{"id": "chill_touch", "path": SPELL_CHILL_TOUCH, "title": "Toque Gelado", "desc": "Garra gélido-necrótica de contato que puxa alvos, aplica Lentidão e Vulnerável.", "color": Color(0.45, 0.92, 0.78)},
]
const WEAPON_DAGGER: String = "res://resources/weapons/weapon_twin_daggers_data.tres"
const WEAPON_KNIVES: String = "res://resources/weapons/weapon_throwing_knives_data.tres"
const WEAPON_CROSSBOW: String = "res://resources/weapons/weapon_light_crossbow_data.tres"
const WEAPON_MACE: String = "res://resources/weapons/weapon_holy_mace_data.tres"
const WEAPON_HAMMER: String = "res://resources/weapons/weapon_dawn_hammer_data.tres"
const WEAPON_BASTION_SPEAR: String = "res://resources/weapons/weapon_bastion_spear_data.tres"
const WEAPON_SACRED_FLAME: String = "res://resources/weapons/weapon_sacred_flame_data.tres"
const WEAPON_GUIDING_BOLT: String = "res://resources/weapons/weapon_guiding_bolt_data.tres"
const WEAPON_RADIANT_MACE: String = "res://resources/weapons/weapon_radiant_mace_data.tres"

# Proficiências do protótipo: id -> dados (benefício por nível)
const PROFICIENCIES: Dictionary = {
	"blades": {"name": "Maestria das Lâminas", "desc": "+15% de dano com a Espada Longa por nível.", "max": 3, "weapon": 0},
	"axes": {"name": "Fúria do Lenhador", "desc": "+15% de dano com o Machado Pesado por nível.", "max": 3, "weapon": 1},
	"polearms": {"name": "Disciplina da Haste", "desc": "+15% de dano com a Lança por nível.", "max": 3, "weapon": 2, "hero": "azlan"},
	"staves": {"name": "Canalização Ígnea & Glacial", "desc": "+15% de dano com Dardo de Chamas, Raio Glacial e Toque Galvânico por nível.", "max": 3, "weapon": 8, "hero": "mage"},
	"tomes": {"name": "Grimório Proibido", "desc": "+15% de dano com Cone de Brasas, Fogueira Arcana e Toque Gelado por nível.", "max": 3, "weapon": 9, "hero": "mage"},
	"orbs": {"name": "Ressonância Selvagem", "desc": "+15% de dano com Míssil Arcano e Orbe Cromático por nível.", "max": 3, "weapon": 10, "hero": "mage"},
	"daggers": {"name": "Sombra Ligeira", "desc": "+15% de dano com Adagas Duplas por nível.", "max": 3, "weapon": 5},
	"knives": {"name": "Mão Certeira", "desc": "+15% de dano com as Facas de Arremesso por nível.", "max": 3, "weapon": 11},
	"crossbows": {"name": "Virote Perfurante", "desc": "+15% de dano com a Besta Leve por nível.", "max": 3, "weapon": 4},
	"maces": {"name": "Devoto da Luz", "desc": "+15% de dano com a Maça Sagrada por nível.", "max": 3, "weapon": 6, "hero": "paladin"},
	"hammers": {"name": "Impacto da Aurora", "desc": "+15% de dano com o Martelo da Aurora por nível.", "max": 3, "weapon": 7},
	"bastion_spears": {"name": "Falange Sagrada", "desc": "+15% de dano com a Lança do Bastião por nível.", "max": 3, "weapon": 2, "hero": "paladin"},
	"divine_flames": {"name": "Fogo Celestial", "desc": "+15% de dano com a Chama Sagrada por nível.", "max": 3, "weapon": 8, "hero": "cleric"},
	"guiding_bolts": {"name": "Luz Guiada", "desc": "+15% de dano com o Raio Guiado por nível.", "max": 3, "weapon": 10, "hero": "cleric"},
	"oracle_maces": {"name": "Cetro do Oráculo", "desc": "+15% de dano com a Maça do Oráculo por nível.", "max": 3, "weapon": 6, "hero": "cleric"},
	"swift": {"name": "Passos Ligeiros", "desc": "+8% de velocidade de movimento por nível.", "max": 3, "weapon": -1},
	"magnet": {"name": "Instinto de Caçador", "desc": "+40% de raio de coleta de XP por nível.", "max": 3, "weapon": -1, "exclude_heroes": ["mage"]},
	"regen": {"name": "Sangue Leonino", "desc": "+0,6 HP regenerado por segundo por nível.", "max": 3, "weapon": -1, "exclude_heroes": ["mage"]},
	"arcane_ward": {"name": "Égide Arcana", "desc": "+0,6 HP/s restaurado por condensação de mana por nível.", "max": 3, "weapon": -1, "hero": "mage"},
	"astral_pull": {"name": "Sintonia Astral", "desc": "+35% de alcance de coleta e +10% de carga do Surto Selvagem por nível.", "max": 2, "weapon": -1, "hero": "mage"},
	"wild_focus": {"name": "Pulso Selvagem", "desc": "+8% de dano elemental/arcano e +4% de chance crítica por nível.", "max": 3, "weapon": -1, "hero": "mage"},
}

const ELEMENT_NAMES: Dictionary = {
	"fire": "Fogo",
	"lightning": "Raio",
	"ice": "Gelo",
	"poison": "Veneno",
	"plasma": "Plasma",
	"frost_thunder": "Gelo-Trovão",
	"acid_venom": "Veneno Ácido",
}
const ELEMENT_COLORS: Dictionary = {
	"fire": Color(1.0, 0.55, 0.15),
	"lightning": Color(0.55, 0.8, 1.0),
	"ice": Color(0.45, 0.92, 1.0),
	"poison": Color(0.45, 0.95, 0.32),
	"plasma": Color(0.85, 0.35, 1.0),
	"frost_thunder": Color(0.42, 0.95, 1.0),
	"acid_venom": Color(0.68, 0.95, 0.22),
}

# Infusões de Atributo (GDD §2.3): desbloqueadas ao atingir atributo 20 e suas combinações
const ATTR_INFUSIONS: Dictionary = {
	"apex_for": {"name": "Força Suprema", "desc": "FOR 20: +15% dano físico e empurrão."},
	"apex_dex": {"name": "Reflexo Absoluto", "desc": "DEX 20: +10% crítico e -15% recarga do Dash."},
	"apex_con": {"name": "Corpo Inabalável", "desc": "CON 20: +30 HP máximo e +1,5 HP/s."},
	"blade_storm": {"name": "Fúria da Lâmina", "desc": "FOR 20 + DEX 20: críticos causam +20% dano e reduzem recargas em 0,5 s."},
	"juggernaut": {"name": "Colosso Leonino", "desc": "FOR 20 + CON 20: +20% dano com HP ≥ 60% e -15% dano sofrido."},
	"phantom_guard": {"name": "Guarda Fantasma", "desc": "DEX 20 + CON 20: esquivar cura 8 HP e garante crítico no próximo ataque."},
	"apex_int": {"name": "Mente Arcana", "desc": "INT 20: +20% dano elemental/arcano."},
	"apex_wis": {"name": "Terceiro Olho", "desc": "WIS 20: +25% XP ganho e +25% raio de coleta."},
	"apex_cha": {"name": "Favor da Fortuna", "desc": "CHA 20: +30% Ouro obtido e +1 Reroll imediato."},
	"astral_archmage": {"name": "Arquimago Astral", "reqs": {"INT": 20, "WIS": 20}, "desc": "+25% de dano arcano/elemental e +18% de carga da Ultimate."},
	"chaos_sovereign": {"name": "Soberano do Caos", "reqs": {"INT": 20, "CHA": 20}, "desc": "+15% de chance crítica e +15% de velocidade de conjuração."},
	"arcane_vessel": {"name": "Vaso Imortal", "reqs": {"WIS": 20, "CON": 20}, "desc": "+30 HP máximo e +1,4 HP/s de regeneração arcana."},
}

# Marcos explícitos de progressão de nível (GDD)
const LEVEL_MILESTONES: Dictionary = {
	3: {"level": 3, "title": "Arsenal & Grimório", "desc": "Expansão de Magia/Arma (2º slot) ou Infusão Elemental.", "focus": "arsenal", "major": false},
	5: {"level": 5, "title": "Evolução de Kit", "desc": "Marco Maior: evolução de Habilidade do Kit (Nv II/III) ou Maestria Rara!", "focus": "kit", "major": true},
	8: {"level": 8, "title": "Convergência Elemental", "desc": "Catalisa Infusões II/III rumo às Fusões Elite (Plasma, Gelo-Trovão, Veneno Ácido).", "focus": "infusion", "major": false},
	10: {"level": 10, "title": "Despertar de Ápice", "desc": "Marco Maior: impulso +2/+3 de Atributo rumo ao Ápice (20 pts) ou Kit Nv III!", "focus": "apex", "major": true},
	12: {"level": 12, "title": "Mestre da Harpa", "desc": "Prioriza Fusão Elite, 3º Slot/Reforja ou Evolução final do Kit.", "focus": "mastery", "major": false},
	15: {"level": 15, "title": "Ápice Lendário", "desc": "Sinergias máximas de Atributo 20+20 e Maestrias Épicas.", "focus": "apex", "major": true},
}

const HERO_META: Dictionary = {
	"azlan": {"name": "Azlan", "title": "Leonino Fighter", "dash": "Passo do Predador", "passive": "Maestria de Troca", "active": "Ponteiro de Ferro", "ult": "Desafiando a Morte", "portrait": "azlan.png"},
	"mage": {"name": "Edwin", "title": "Mago de Magia Selvagem", "dash": "Blink Arcano", "passive": "Fluxo Arcano", "active": "Onda de Choque", "ult": "Surto de Magia Selvagem", "portrait": "edwin_portrait.png"},
	"rogue": {"name": "Konan", "title": "Elfa Assassina de Sombras", "dash": "Passo de Sombra", "passive": "Oportunista", "active": "Bomba de Fumaça", "ult": "X-Strike", "portrait": "konan_portrait.png"},
	"paladin": {"name": "Aldric", "title": "Bastião Sagrado", "dash": "Investida de Escudo", "passive": "Aura Retributiva", "active": "Julgamento", "ult": "Santuário Inviolável", "portrait": "paladin.png"},
	"cleric": {"name": "Elara", "title": "Oráculo de Luz", "dash": "Passo Etéreo", "passive": "Conduíte Divino", "active": "Chama Guia", "ult": "Intervenção Divina", "portrait": "cleric.png"},
}

const DIFFICULTY_DEFS: Dictionary = {
	"normal": {"name": "Padrão", "hp_mult": 1.0, "dmg_mult": 1.0, "reward_mult": 1.0, "elite_mult": 1.0, "bonus_relic": 0},
	"veteran": {"name": "Veterano", "hp_mult": 1.30, "dmg_mult": 1.20, "reward_mult": 1.25, "elite_mult": 0.80, "bonus_relic": 0},
	"nightmare": {"name": "Pesadelo", "hp_mult": 1.65, "dmg_mult": 1.45, "reward_mult": 1.50, "elite_mult": 0.65, "bonus_relic": 1},
}


# Heróis liberados na build jogável: Azlan, Edwin (#02) e Konan (#03). Aldric e Elara ficam em espera.
const PLAYABLE_HEROES: Array = ["azlan", "mage", "rogue"]
# Ligado só pela suíte de QA, para continuar cobrindo o código dos heróis em espera.
var dev_all_heroes: bool = false


func is_hero_playable(id: String) -> bool:
	if id in PLAYABLE_HEROES:
		return true
	return dev_all_heroes and HERO_META.has(id)


func resolve_selected_hero() -> String:
	var h: String = String(SaveManager.data.get("selected_hero", "azlan"))
	return h if is_hero_playable(h) else "azlan"


static func get_hero_meta(id: String = "") -> Dictionary:
	var h: String = id if id != "" else RunData.hero_type
	return HERO_META.get(h, HERO_META["azlan"])

# ─── Herói ───────────────────────────────────────────────────────────────────
var hero_type: String = "azlan"
var can_ignore_proficiency: bool = false

var attributes: Dictionary = {"FOR": 0, "DEX": 0, "CON": 0, "INT": 0, "WIS": 0, "CHA": 0}

var max_hp: int = BASE_HP
var hp: float = BASE_HP

# Níveis do kit (1 = base; o upgrade inicial leva uma habilidade ao nível 2)
var kit_levels: Dictionary = {"dash": 1, "passive": 1, "active": 1}

# ─── Arsenal ─────────────────────────────────────────────────────────────────
var weapon_slots: Array = [null, null, null]
var active_slot: int = 0
var slot_reforge_levels: Array = [0, 0, 0]
# Uma infusão por arma: {"element": "fire"/"lightning"/"ice"/"poison", "level": 1..3}
var infusions: Array = [{}, {}, {}]
var plasma_active: bool = false
var active_fusions: Array[String] = []
var active_attr_infusions: Array[String] = []
var proficiencies: Dictionary = {}

# ─── Modo, Refeição & Contratos ──────────────────────────────────────────────
var run_mode: String = "short"   # "short" (5:30 · 1 chefe) | "demo" (15:00 · 3 chefes)
var difficulty: String = "normal"  # "normal" | "veteran" | "nightmare"
var biome_name: String = "Cripta Sombria"
var active_glyph: String = ""
var killstreak: int = 0
var best_killstreak: int = 0
var killstreak_time: float = 0.0
var shrine_buff_id: String = ""
var shrine_buff_time: float = 0.0
var active_meal: String = ""
var meal_damage_mult: float = 1.0
var meal_move_mult: float = 1.0
var meal_hp_bonus: int = 0
var merchant_damage_bonus: float = 0.0
var curse_time_left: float = 0.0
var has_escape_crystal: bool = false
var extracted: bool = false
var lore_found_in_run: String = ""
var enemy_kills_by_type: Dictionary = {}
var damage_by_source: Dictionary = {}
var caravan_start_lv2: bool = false

# ─── Progressão ──────────────────────────────────────────────────────────────
var current_level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 7
var total_xp_earned: int = 0
var rerolls_left: int = 1

# ─── Recursos e estatísticas da run ─────────────────────────────────────────
var gold: int = 0
var kills: int = 0
var run_time: float = 0.0
var boss_defeated: bool = false
var bosses_killed: int = 0
var fountain_used: bool = false
var active_skill_hits: int = 0
var fire_kills: int = 0
var ultimate_charge: float = 0.0

# ─── Flags de ataque (Maestria de Troca) ─────────────────────────────────────
var _next_attack_flags: Dictionary = {}


# ─── Ciclo da run ────────────────────────────────────────────────────────────
func start_new_run(override_mode: String = "") -> void:
	reset()
	hero_type = resolve_selected_hero()
	if SaveManager.has_method("record_hero_played"):
		SaveManager.record_hero_played(hero_type)
	if override_mode != "":
		run_mode = override_mode
	elif SaveManager.data.has("preferred_mode"):
		run_mode = String(SaveManager.data.get("preferred_mode", "short"))
	difficulty = String(SaveManager.data.get("difficulty", "normal"))
	if not DIFFICULTY_DEFS.has(difficulty):
		difficulty = "normal"
	if SaveManager.has_method("consume_active_meal"):
		active_meal = String(SaveManager.consume_active_meal())
		_apply_meal_buffs(active_meal)
	if SaveManager.has_method("consume_caravan_buff"):
		_apply_caravan_buff(String(SaveManager.consume_caravan_buff()))
	active_glyph = String(SaveManager.data.get("active_glyph", ""))
	if active_glyph == "alchemist":
		rerolls_left += 1
	recalc_max_hp()
	hp = max_hp
	if hero_type == "mage":
		equip_weapon(load(SPELL_FLAME_DART), 0)
	elif hero_type == "rogue":
		equip_weapon(load(WEAPON_DAGGER), 0)
	elif hero_type == "paladin":
		equip_weapon(load(WEAPON_MACE), 0)
	elif hero_type == "cleric":
		equip_weapon(load(WEAPON_SACRED_FLAME), 0)
	else:
		equip_weapon(load(WEAPON_SWORD), 0)
	active_slot = 0


func _apply_caravan_buff(buff_id: String) -> void:
	match buff_id:
		"extra_reroll":
			rerolls_left += 2
		"start_crystal":
			has_escape_crystal = true
		"swift_boots":
			meal_move_mult *= 1.12
		"start_level_2":
			caravan_start_lv2 = true


func _apply_meal_buffs(meal_id: String) -> void:
	match meal_id:
		"stew":
			meal_hp_bonus = 25
		"mead":
			meal_damage_mult = 1.12
		"bread":
			meal_move_mult = 1.10
			rerolls_left += 1


func reset() -> void:
	attributes = {"FOR": 0, "DEX": 0, "CON": 0, "INT": 0, "WIS": 0, "CHA": 0}
	weapon_slots = [null, null, null]
	slot_reforge_levels = [0, 0, 0]
	infusions = [{}, {}, {}]
	proficiencies = {}
	kit_levels = {"dash": 1, "passive": 1, "active": 1}
	plasma_active = false
	active_fusions = []
	active_attr_infusions = []
	active_meal = ""
	active_glyph = ""
	biome_name = "Cripta Sombria"
	difficulty = "normal"
	killstreak = 0
	best_killstreak = 0
	killstreak_time = 0.0
	shrine_buff_id = ""
	shrine_buff_time = 0.0
	meal_damage_mult = 1.0
	meal_move_mult = 1.0
	meal_hp_bonus = 0
	merchant_damage_bonus = 0.0
	curse_time_left = 0.0
	has_escape_crystal = false
	extracted = false
	lore_found_in_run = ""
	enemy_kills_by_type = {}
	damage_by_source = {}
	caravan_start_lv2 = false
	hero_type = "azlan"
	active_slot = 0
	current_level = 1
	current_xp = 0
	xp_to_next_level = xp_needed(1)
	total_xp_earned = 0
	rerolls_left = 1
	gold = 0
	kills = 0
	run_time = 0.0
	boss_defeated = false
	bosses_killed = 0
	fountain_used = false
	active_skill_hits = 0
	fire_kills = 0
	ultimate_charge = 0.0
	_next_attack_flags = {}
	can_ignore_proficiency = false
	max_hp = BASE_HP
	hp = BASE_HP


func record_enemy_kill(type_id: String) -> void:
	if type_id == "":
		return
	enemy_kills_by_type[type_id] = int(enemy_kills_by_type.get(type_id, 0)) + 1


func record_damage(source_name: String, amount: float) -> void:
	if source_name == "" or amount <= 0.0:
		return
	damage_by_source[source_name] = float(damage_by_source.get(source_name, 0.0)) + amount


func get_difficulty_def() -> Dictionary:
	return DIFFICULTY_DEFS.get(difficulty, DIFFICULTY_DEFS["normal"])


func get_enemy_hp_mult() -> float:
	return float(get_difficulty_def().get("hp_mult", 1.0))


func get_enemy_damage_mult() -> float:
	return float(get_difficulty_def().get("dmg_mult", 1.0))


func get_reward_mult() -> float:
	return float(get_difficulty_def().get("reward_mult", 1.0))


func build_result(victory: bool, is_extraction: bool = false) -> Dictionary:
	# Regras do protótipo: vitória/extração entrega 100%; derrota preserva 40% da sucata e 50% do XP, sem ouro
	var rmult: float = get_reward_mult()
	var gold_total: int = int(round(float(gold) * rmult))
	var scrap_total: int = int(round(float(int(kills / 4.0) + (25 if boss_defeated else 0)) * rmult))
	var xp_total: int = int(round(float(int(total_xp_earned / 2.0) + (60 if boss_defeated else 0)) * rmult))
	var result: Dictionary = {
		"victory": victory,
		"extracted": is_extraction,
		"mode": run_mode,
		"difficulty": difficulty,
		"bosses_killed": bosses_killed,
		"time": run_time,
		"kills": kills,
		"level": current_level,
		"plasma": plasma_active,
		"gold_found": gold_total,
		"scrap_found": scrap_total,
		"xp_found": xp_total,
	}
	if victory or is_extraction:
		result["gold"] = gold_total
		result["scrap"] = scrap_total
		result["xp"] = xp_total
	else:
		result["gold"] = 0
		result["scrap"] = int(round(scrap_total * 0.4))
		result["xp"] = int(round(xp_total * 0.5))
	return result


# ─── Atributos e derivados ───────────────────────────────────────────────────
func add_attribute(attr: String, amount: int) -> void:
	if not attributes.has(attr):
		push_error("RunData: atributo desconhecido '%s'" % attr)
		return
	attributes[attr] = mini(int(attributes[attr]) + amount, MAX_ATTRIBUTE)
	if attr == "CON":
		var old_max: int = max_hp
		recalc_max_hp()
		hp = minf(hp + (max_hp - old_max), max_hp)
	_check_attribute_infusions()
	EventBus.emit_signal("attribute_changed", attr, attributes[attr])
	EventBus.emit_signal("hero_hp_changed", int(ceil(hp)), max_hp)


func has_attr_infusion(id: String) -> bool:
	return id in active_attr_infusions


func _check_attribute_infusions() -> void:
	var f20: bool = get_attribute("FOR") >= MAX_ATTRIBUTE
	var d20: bool = get_attribute("DEX") >= MAX_ATTRIBUTE
	var c20: bool = get_attribute("CON") >= MAX_ATTRIBUTE
	var i20: bool = get_attribute("INT") >= MAX_ATTRIBUTE
	var w20: bool = get_attribute("WIS") >= MAX_ATTRIBUTE
	var ch20: bool = get_attribute("CHA") >= MAX_ATTRIBUTE
	var checks: Array = [
		["apex_for", f20],
		["apex_dex", d20],
		["apex_con", c20],
		["blade_storm", f20 and d20],
		["juggernaut", f20 and c20],
		["phantom_guard", d20 and c20],
		["apex_int", i20],
		["apex_wis", w20],
		["apex_cha", ch20],
		["astral_archmage", i20 and w20],
		["chaos_sovereign", i20 and ch20],
		["arcane_vessel", w20 and c20],
	]
	for item in checks:
		var id: String = String(item[0])
		if bool(item[1]) and not (id in active_attr_infusions):
			active_attr_infusions.append(id)
			if id == "apex_con" or id == "arcane_vessel":
				recalc_max_hp()
				hp = minf(hp + 30.0, float(max_hp))
			elif id == "apex_cha":
				rerolls_left += 1
			AudioManager.play("level_up", 0.75, 0.0)
			var info: Dictionary = ATTR_INFUSIONS.get(id, {})
			EventBus.emit_signal("hint_requested", "INFUSÃO DE ATRIBUTO: %s — %s" % [String(info.get("name", id)), String(info.get("desc", ""))], 5.5)


func get_attribute(attr: String) -> int:
	return int(attributes.get(attr, 0))


func recalc_max_hp() -> void:
	var hero_base: int = BASE_HP - 15 if hero_type == "mage" else (BASE_HP - 10 if hero_type == "rogue" else (BASE_HP + 30 if hero_type == "paladin" else (BASE_HP - 5 if hero_type == "cleric" else BASE_HP)))
	var apex_bonus: int = (30 if has_attr_infusion("apex_con") else 0) + (30 if has_attr_infusion("arcane_vessel") else 0)
	var glyph_hp: int = 15 if active_glyph == "bastion" else 0
	max_hp = hero_base + get_attribute("CON") * 5 + SaveManager.get_value("altar_level") * 15 + meal_hp_bonus + apex_bonus + glyph_hp


func get_move_speed_mult() -> float:
	var ks: float = 1.18 if killstreak >= 50 else (1.12 if killstreak >= 25 else (1.06 if killstreak >= 10 else 1.0))
	var per_dex: float = AzlanBalance.get_f("progression", "dex_move_per_pt", 0.022) if hero_type == "azlan" else 0.01
	return (1.0 + get_attribute("DEX") * per_dex) * (1.0 + get_proficiency("swift") * 0.08) * meal_move_mult * ks


func get_attack_speed_mult() -> float:
	var ks: float = 1.18 if killstreak >= 50 else (1.12 if killstreak >= 25 else (1.06 if killstreak >= 10 else 1.0))
	var fs: float = 1.25 if (shrine_buff_id == "frost" and shrine_buff_time > 0.0) else 1.0
	var per_dex: float = AzlanBalance.get_f("progression", "dex_atk_speed_per_pt", 0.032) if hero_type == "azlan" else 0.02
	var base_scale: float = AzlanBalance.get_f("combat", "attack_speed_scale", 1.0) if hero_type == "azlan" else 1.0
	var chaos_spd: float = 1.15 if has_attr_infusion("chaos_sovereign") else 1.0
	return (1.0 + get_attribute("DEX") * per_dex) * ks * fs * base_scale * chaos_spd


func get_crit_chance() -> float:
	return (
		get_attribute("DEX") * 0.015
		+ (0.10 if has_attr_infusion("apex_dex") else 0.0)
		+ get_proficiency("wild_focus") * 0.04
		+ (0.15 if has_attr_infusion("chaos_sovereign") else 0.0)
	)


func get_evasion_chance() -> float:
	# GDD §2.1: DEX concede Esquiva (1,5% por ponto, teto de 35%)
	return clampf(float(get_attribute("DEX")) * 0.015, 0.0, 0.35)


func get_tenacity_mult() -> float:
	# Redução de duração de debuffs/slows/stuns via CON (até 40%)
	return 1.0 - clampf(float(get_attribute("CON")) * 0.02, 0.0, 0.40)


func get_regen_per_second() -> float:
	return (
		get_attribute("CON") * 0.08
		+ get_proficiency("regen") * 0.6
		+ get_proficiency("arcane_ward") * 0.6
		+ (1.5 if has_attr_infusion("apex_con") else 0.0)
		+ (1.4 if has_attr_infusion("arcane_vessel") else 0.0)
	)


func get_damage_reduction_mult() -> float:
	var m: float = 0.85 if has_attr_infusion("juggernaut") else 1.0
	if active_glyph == "bastion":
		m *= 0.88
	if is_cursed():
		m *= 1.35
	return m


func get_attr_damage_mult() -> float:
	var m: float = 1.15 if has_attr_infusion("apex_for") else 1.0
	if has_attr_infusion("juggernaut") and hp >= float(max_hp) * 0.6:
		m *= 1.20
	var rlv: int = int(slot_reforge_levels[active_slot]) if active_slot >= 0 and active_slot < slot_reforge_levels.size() else 0
	if rlv > 0:
		m *= 1.0 + float(rlv) * 0.12
	return m


func get_elemental_damage_mult() -> float:
	var g_elem: float = 1.25 if active_glyph == "alchemist" else 1.0
	var wild_bonus: float = 1.0 + get_proficiency("wild_focus") * 0.08
	var arch_bonus: float = 1.25 if has_attr_infusion("astral_archmage") else 1.0
	return (1.0 + float(get_attribute("INT")) * 0.04) * (1.20 if has_attr_infusion("apex_int") else 1.0) * g_elem * wild_bonus * arch_bonus


func reforge_weapon_slot(slot: int) -> void:
	if slot < 0 or slot >= MAX_WEAPON_SLOTS:
		return
	slot_reforge_levels[slot] = mini(int(slot_reforge_levels[slot]) + 1, 5)


func transfer_infusion(from_slot: int, to_slot: int) -> bool:
	if from_slot == to_slot or from_slot < 0 or to_slot < 0 or from_slot >= MAX_WEAPON_SLOTS or to_slot >= MAX_WEAPON_SLOTS:
		return false
	if weapon_slots[from_slot] == null or weapon_slots[to_slot] == null:
		return false
	var tmp: Dictionary = infusions[from_slot]
	infusions[from_slot] = infusions[to_slot]
	infusions[to_slot] = tmp
	EventBus.emit_signal("infusion_changed", from_slot)
	EventBus.emit_signal("infusion_changed", to_slot)
	_check_fusions()
	return true


func get_ult_charge_mult() -> float:
	var astral_ult: float = 1.0 + get_proficiency("astral_pull") * 0.10
	var arch_ult: float = 1.18 if has_attr_infusion("astral_archmage") else 1.0
	return (1.0 + float(get_attribute("WIS")) * 0.03) * astral_ult * arch_ult


func get_gold_mult() -> float:
	var pl: float = 1.30 if (shrine_buff_id == "plague" and shrine_buff_time > 0.0) else 1.0
	return (1.0 + float(get_attribute("CHA")) * 0.03) * (1.30 if has_attr_infusion("apex_cha") else 1.0) * (2.0 if is_cursed() else 1.0) * pl


func get_xp_mult() -> float:
	var pl: float = 1.30 if (shrine_buff_id == "plague" and shrine_buff_time > 0.0) else 1.0
	return (2.0 if is_cursed() else 1.0) * (1.25 if has_attr_infusion("apex_wis") else 1.0) * pl


func register_killstreak_kill() -> int:
	killstreak += 1
	killstreak_time = 4.2
	best_killstreak = maxi(best_killstreak, killstreak)
	if killstreak == 10 or killstreak == 25 or killstreak == 50:
		return killstreak
	return 0


func tick_temp_buffs(delta: float) -> void:
	if killstreak_time > 0.0:
		killstreak_time -= delta
		if killstreak_time <= 0.0:
			killstreak = 0
	if shrine_buff_time > 0.0:
		shrine_buff_time -= delta
		if shrine_buff_time <= 0.0:
			shrine_buff_id = ""


func activate_shrine_buff(buff_id: String, duration: float = 30.0) -> void:
	shrine_buff_id = buff_id
	shrine_buff_time = maxf(shrine_buff_time, duration)


func get_shrine_damage_mult() -> float:
	return 1.20 if (shrine_buff_id == "flame" and shrine_buff_time > 0.0) else 1.0


func is_cursed() -> bool:
	return curse_time_left > 0.0


func activate_curse(duration: float = 45.0) -> void:
	curse_time_left = maxf(curse_time_left, duration)


func get_pickup_radius_mult() -> float:
	return (
		1.0
		+ get_proficiency("magnet") * 0.4
		+ get_proficiency("astral_pull") * 0.35
		+ float(get_attribute("WIS")) * 0.02
	) * (1.25 if has_attr_infusion("apex_wis") else 1.0)


func get_pickup_radius() -> float:
	return 95.0 * get_pickup_radius_mult()


func get_forge_damage_mult() -> float:
	var gv: float = 1.10 if active_glyph == "vanguard" else 1.0
	return (1.0 + SaveManager.get_value("forge_level") * 0.1) * (meal_damage_mult + merchant_damage_bonus) * gv


func setup_tavern_practice() -> void:
	# Inicializa arsenal completo apenas para prática livre na Taverna (resetado em start_new_run)
	reset()
	hero_type = resolve_selected_hero()
	if SaveManager.has_method("record_hero_played"):
		SaveManager.record_hero_played(hero_type)
	recalc_max_hp()
	hp = max_hp
	if hero_type == "mage":
		equip_weapon(load(SPELL_FLAME_DART), 0)
		equip_weapon(load(SPELL_ARCANE_MISSILE), 1)
		equip_weapon(load(SPELL_CHROMATIC_ORB), 2)
	elif hero_type == "rogue":
		equip_weapon(load(WEAPON_DAGGER), 0)
		equip_weapon(load(WEAPON_KNIVES), 1)
		equip_weapon(load(WEAPON_CROSSBOW), 2)
	elif hero_type == "paladin":
		equip_weapon(load(WEAPON_MACE), 0)
		equip_weapon(load(WEAPON_HAMMER), 1)
		equip_weapon(load(WEAPON_BASTION_SPEAR), 2)
	elif hero_type == "cleric":
		equip_weapon(load(WEAPON_SACRED_FLAME), 0)
		equip_weapon(load(WEAPON_GUIDING_BOLT), 1)
		equip_weapon(load(WEAPON_RADIANT_MACE), 2)
	else:
		equip_weapon(load(WEAPON_SWORD), 0)
		equip_weapon(load(WEAPON_AXE), 1)
		equip_weapon(load(WEAPON_SPEAR), 2)
	active_slot = 0


func get_build_summary() -> Dictionary:
	var slots_info: Array = []
	for i in range(MAX_WEAPON_SLOTS):
		var w: WeaponData = get_weapon(i)
		var inf: Dictionary = get_infusion(i)
		slots_info.append({
			"slot": i,
			"name": w.weapon_name if w != null else "Vazio",
			"element": String(inf.get("element", "")),
			"infusion_level": int(inf.get("level", 0)),
			"active": i == active_slot,
		})
	return {
		"attributes": attributes.duplicate(),
		"slots": slots_info,
		"plasma": plasma_active,
		"active_fusions": active_fusions.duplicate(),
		"attr_infusions": active_attr_infusions.duplicate(),
		"has_escape_crystal": has_escape_crystal,
		"active_meal": active_meal,
		"kit_levels": kit_levels.duplicate(),
		"proficiencies": proficiencies.duplicate(),
		"evasion": get_evasion_chance(),
		"tenacity_reduction": 1.0 - get_tenacity_mult(),
		"crit": get_crit_chance(),
		"attack_speed": get_attack_speed_mult(),
		"move_speed": get_move_speed_mult(),
		"forge_mult": get_forge_damage_mult(),
		"rerolls_left": rerolls_left,
	}


# ─── Proficiências ───────────────────────────────────────────────────────────
func get_proficiency(id: String) -> int:
	return int(proficiencies.get(id, 0))


func add_proficiency(id: String) -> void:
	if not PROFICIENCIES.has(id):
		return
	proficiencies[id] = mini(get_proficiency(id) + 1, int(PROFICIENCIES[id]["max"]))


func is_proficiency_eligible(id: String) -> bool:
	var def: Dictionary = PROFICIENCIES[id]
	if get_proficiency(id) >= int(def["max"]):
		return false
	var excl: Array = def.get("exclude_heroes", [])
	if hero_type in excl:
		return false
	var req_h: String = String(def.get("hero", ""))
	if req_h != "" and hero_type != req_h:
		return false
	var wtype: int = int(def["weapon"])
	if wtype >= 0 and not has_weapon_type(wtype):
		return false
	return true


# ─── Arsenal ─────────────────────────────────────────────────────────────────
func switch_weapon(slot: int) -> bool:
	if slot == active_slot or slot < 0 or slot >= MAX_WEAPON_SLOTS:
		return false
	if weapon_slots[slot] == null:
		return false
	var previous_slot: int = active_slot
	active_slot = slot
	EventBus.emit_signal("weapon_switched", previous_slot, active_slot)
	return true


func cycle_weapon(direction: int) -> bool:
	for i in range(1, MAX_WEAPON_SLOTS):
		var slot: int = posmod(active_slot + direction * i, MAX_WEAPON_SLOTS)
		if weapon_slots[slot] != null:
			return switch_weapon(slot)
	return false


func equip_weapon(weapon: WeaponData, slot: int) -> bool:
	if weapon == null or slot < 0 or slot >= MAX_WEAPON_SLOTS:
		push_error("RunData.equip_weapon: arma ou slot inválido %d" % slot)
		return false
	if not can_equip_weapon(weapon):
		return false
	AzlanBalance.apply_to_weapon(weapon)
	weapon_slots[slot] = weapon
	infusions[slot] = {}
	EventBus.emit_signal("weapon_equipped", slot, weapon)
	EventBus.emit_signal("weapon_slot_changed", slot, weapon)
	return true


func can_equip_weapon(weapon: WeaponData) -> bool:
	if can_ignore_proficiency or weapon.proficiency_required.is_empty():
		return true
	return hero_type in weapon.proficiency_required


func get_active_weapon() -> WeaponData:
	return weapon_slots[active_slot] as WeaponData


func get_weapon(slot: int) -> WeaponData:
	if slot < 0 or slot >= MAX_WEAPON_SLOTS:
		return null
	return weapon_slots[slot] as WeaponData


func has_weapon_type(wtype: int) -> bool:
	for w in weapon_slots:
		if w != null and int(w.weapon_type) == wtype:
			return true
	return false


func has_weapon_path(res_path: String) -> bool:
	for w in weapon_slots:
		if w != null and String(w.resource_path) == res_path:
			return true
	return false


func first_empty_slot() -> int:
	for i in range(MAX_WEAPON_SLOTS):
		if weapon_slots[i] == null:
			return i
	return -1


func get_equipped_weapon_count() -> int:
	var count: int = 0
	for w in weapon_slots:
		if w != null:
			count += 1
	return count


# ─── Infusões ────────────────────────────────────────────────────────────────
func get_infusion(slot: int) -> Dictionary:
	if slot < 0 or slot >= MAX_WEAPON_SLOTS:
		return {}
	return infusions[slot]


func element_slot(element: String) -> int:
	for i in range(MAX_WEAPON_SLOTS):
		if infusions[i].get("element", "") == element:
			return i
	return -1


func apply_infusion(slot: int, element: String) -> void:
	var inf: Dictionary = infusions[slot]
	if inf.is_empty():
		infusions[slot] = {"element": element, "level": 1}
	elif inf["element"] == element:
		inf["level"] = mini(int(inf["level"]) + 1, MAX_INFUSION_LEVEL)
	else:
		push_error("RunData.apply_infusion: arma já possui outra infusão")
		return
	EventBus.emit_signal("infusion_changed", slot)
	_check_plasma()


func _check_plasma() -> void:
	_check_fusions()


func _check_fusions() -> void:
	var f: int = element_slot("fire")
	var l: int = element_slot("lightning")
	var ic: int = element_slot("ice")
	var po: int = element_slot("poison")

	if not ("plasma" in active_fusions) and f >= 0 and l >= 0 and f != l:
		if int(infusions[f]["level"]) >= MAX_INFUSION_LEVEL and int(infusions[l]["level"]) >= MAX_INFUSION_LEVEL:
			active_fusions.append("plasma")
			plasma_active = true
			EventBus.emit_signal("plasma_activated")

	if not ("frost_thunder" in active_fusions) and ic >= 0 and l >= 0 and ic != l:
		if int(infusions[ic]["level"]) >= MAX_INFUSION_LEVEL and int(infusions[l]["level"]) >= MAX_INFUSION_LEVEL:
			active_fusions.append("frost_thunder")
			AudioManager.play("explosion", 0.7, 0.0)
			EventBus.emit_signal("hint_requested", "FUSÃO ELITE: GELO-TROVÃO! Gelo marca, Raio congela e garante críticos!", 6.0)

	if not ("acid_venom" in active_fusions) and po >= 0 and f >= 0 and po != f:
		if int(infusions[po]["level"]) >= MAX_INFUSION_LEVEL and int(infusions[f]["level"]) >= MAX_INFUSION_LEVEL:
			active_fusions.append("acid_venom")
			AudioManager.play("explosion", 0.7, 0.0)
			EventBus.emit_signal("hint_requested", "FUSÃO ELITE: VENENO ÁCIDO! Veneno corrói, Fogo detona explosão ácida!", 6.0)


func has_fusion(fusion_id: String) -> bool:
	return fusion_id in active_fusions


func get_level_milestone_info(lv: int = -1) -> Dictionary:
	var target_lv: int = current_level if lv < 0 else lv
	if LEVEL_MILESTONES.has(target_lv):
		return (LEVEL_MILESTONES[target_lv] as Dictionary).duplicate()
	return {}


func get_next_level_milestone(after_lv: int = -1) -> Dictionary:
	var base_lv: int = current_level if after_lv < 0 else after_lv
	var keys: Array = LEVEL_MILESTONES.keys()
	keys.sort()
	for k in keys:
		if int(k) > base_lv:
			return (LEVEL_MILESTONES[k] as Dictionary).duplicate()
	return {}


# ─── XP e nível ──────────────────────────────────────────────────────────────
func xp_needed(level: int) -> int:
	return 4 + level * 3


func add_xp(amount: int) -> int:
	# Retorna quantos níveis foram ganhos (XP excedente pode gerar vários)
	current_xp += amount
	total_xp_earned += amount
	var levels: int = 0
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		current_level += 1
		xp_to_next_level = xp_needed(current_level)
		levels += 1
	EventBus.emit_signal("xp_gained", amount)
	if levels > 0:
		EventBus.emit_signal("level_changed", current_level)
	return levels


func add_gold(amount: int) -> void:
	gold += amount
	EventBus.emit_signal("gold_changed", gold)


# ─── Flags de próximo ataque ─────────────────────────────────────────────────
func set_attack_flag(flag: String, value) -> void:
	_next_attack_flags[flag] = value


func consume_attack_flag(flag: String, default_value = null):
	if _next_attack_flags.has(flag):
		var val = _next_attack_flags[flag]
		_next_attack_flags.erase(flag)
		return val
	return default_value


func peek_attack_flag(flag: String, default_value = null):
	return _next_attack_flags.get(flag, default_value)


# API legada preservada como alias
func set_next_attack_flag(flag: String, value) -> void:
	set_attack_flag(flag, value)


func consume_next_attack_flag(flag: String):
	return consume_attack_flag(flag, null)

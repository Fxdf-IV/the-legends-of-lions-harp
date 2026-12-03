# scripts/ui/result_screen.gd
# Resultado da run: causa, estatísticas, ganhos e perdas (regras de derrota do GDD v3.0, 13.0).
class_name ResultScreen
extends CanvasLayer

signal tavern_requested()
signal retry_requested()

var _vb: VBoxContainer
var _root: Control


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIKit.dim_rect(0.75))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := UIKit.panel()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	_vb = VBoxContainer.new()
	_vb.add_theme_constant_override("separation", 10)
	panel.add_child(_vb)
	visible = false


func show_result(r: Dictionary, cause: String) -> void:
	for c in _vb.get_children():
		c.queue_free()
	var victory: bool = bool(r.get("victory", false))
	var extracted: bool = bool(r.get("extracted", false))
	var title_text: String = "EXTRAÇÃO SEGURA" if extracted else ("VITÓRIA" if victory else "DERROTA")
	var title_col: Color = Color(0.45, 0.95, 1.0) if extracted else (UIKit.C_GOLD if victory else UIKit.C_RED)
	_vb.add_child(UIKit.label(title_text, 44, title_col, HORIZONTAL_ALIGNMENT_CENTER, 8))
	_vb.add_child(UIKit.label(cause, 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_vb.add_child(HSeparator.new())
	var mode_s: String = String(r.get("mode", ""))
	var mode_label: String = "Modo Infinito" if mode_s == "endless" else ("Demo 15m" if mode_s == "demo" else "Curta 5:30")
	var diff_s: String = String(r.get("difficulty", "normal"))
	var diff_tag: String = " · Veterano" if diff_s == "veteran" else (" · Pesadelo" if diff_s == "nightmare" else "")
	var stats: String = "Tempo: %s    Nível: %d    Abates: %d    %s%s" % [UIKit.format_time(float(r.get("time", 0.0))), int(r.get("level", 1)), int(r.get("kills", 0)), mode_label, diff_tag]
	_vb.add_child(UIKit.label(stats, 18, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var fusions: Array = r.get("fusions", [])
	if fusions.is_empty() and bool(r.get("plasma", false)):
		fusions = ["plasma"]
	if not fusions.is_empty():
		var fnames: Array = []
		for fid in fusions:
			fnames.append(String(RunData.ELEMENT_NAMES.get(String(fid), String(fid))).to_upper())
		_vb.add_child(UIKit.label("◆ Fusões Elite: %s" % " · ".join(fnames), 17, RunData.ELEMENT_COLORS.get(String(fusions[0]), RunData.ELEMENT_COLORS["plasma"]), HORIZONTAL_ALIGNMENT_CENTER))
	var completed_c: Array = r.get("completed_contracts", [])
	if not completed_c.is_empty():
		_vb.add_child(UIKit.label("★ Contratos concluídos: " + " · ".join(completed_c), 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
	_vb.add_child(HSeparator.new())
	_vb.add_child(UIKit.label("Build da Run", 18, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	_vb.add_child(UIKit.label(_build_summary_text(r), 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var dmg_text: String = _build_damage_text()
	if dmg_text != "":
		_vb.add_child(UIKit.label(dmg_text, 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	_vb.add_child(HSeparator.new())
	if int(r.get("difficulty_relic", 0)) > 0:
		_vb.add_child(UIKit.label("✦ +%d Relíquia (Vitória Pesadelo)" % int(r.get("difficulty_relic", 0)), 16, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_vb.add_child(UIKit.label("Levado para a taverna", 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_vb.add_child(_reward_row("Ouro", int(r.get("gold_found", 0)), int(r.get("gold", 0))))
	_vb.add_child(_reward_row("Sucata", int(r.get("scrap_found", 0)), int(r.get("scrap", 0))))
	_vb.add_child(_reward_row("XP da taverna", int(r.get("xp_found", 0)), int(r.get("xp", 0))))
	if not victory:
		_vb.add_child(UIKit.label("Derrota: ouro da run perdido · 40% da sucata · 50% do XP", 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_vb.add_child(HSeparator.new())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	_vb.add_child(hb)
	var b_tavern := UIKit.button("Voltar à Taverna", 20, 230)
	b_tavern.pressed.connect(func(): tavern_requested.emit())
	hb.add_child(b_tavern)
	var b_retry := UIKit.button("Nova run", 20, 180)
	b_retry.pressed.connect(func(): retry_requested.emit())
	hb.add_child(b_retry)
	visible = true
	UIKit.pop_in(_root, 0.94)
	UIKit.stagger_in(_vb, 0.07, 0.18)
	b_tavern.grab_focus()
	AudioManager.play("victory" if victory else "defeat", 0.9, 0.0)


func _build_summary_text(r: Dictionary) -> String:
	var is_mage: bool = RunData.hero_type == "mage"
	var is_rogue: bool = RunData.hero_type == "rogue"
	var is_paladin: bool = RunData.hero_type == "paladin"
	var is_cleric: bool = RunData.hero_type == "cleric"
	var weapons: Array = []
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		if w == null:
			continue
		var inf: Dictionary = RunData.get_infusion(i)
		var inf_text: String = ""
		if not inf.is_empty():
			var lv: int = int(inf["level"])
			inf_text = " (%s %s)" % [RunData.ELEMENT_NAMES.get(inf["element"], inf["element"]), ["", "I", "II", "III"][lv]]
		weapons.append("%s%s" % [w.weapon_name, inf_text])
	var weapons_text: String = " · ".join(weapons) if not weapons.is_empty() else "—"
	var hero_meta: Dictionary = RunData.get_hero_meta()
	var hero_line: String = "Herói: %s (%s)\n" % [String(hero_meta.get("name", "Azlan")), String(hero_meta.get("title", "Leonino Fighter"))]
	var stats_line: String
	if is_mage:
		stats_line = "INT %d · WIS %d · CHA %d · CON %d  ·  Blink Nv %d · Fluxo Nv %d · Onda Nv %d" % [
			RunData.get_attribute("INT"), RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON"),
			int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1)),
		]
	elif is_rogue:
		stats_line = "DEX %d · FOR %d · WIS %d · CON %d  ·  Sombra Nv %d · Oportunista Nv %d · Fumaça Nv %d" % [
			RunData.get_attribute("DEX"), RunData.get_attribute("FOR"), RunData.get_attribute("WIS"), RunData.get_attribute("CON"),
			int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1)),
		]
	elif is_paladin:
		stats_line = "FOR %d · CON %d · WIS %d · DEX %d  ·  Investida de Escudo Nv %d · Aura Retributiva Nv %d · Julgamento Nv %d" % [
			RunData.get_attribute("FOR"), RunData.get_attribute("CON"), RunData.get_attribute("WIS"), RunData.get_attribute("DEX"),
			int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1)),
		]
	elif is_cleric:
		stats_line = "WIS %d · CHA %d · CON %d · FOR %d  ·  Passo Etéreo Nv %d · Conduíte Divino Nv %d · Chama Guia Nv %d" % [
			RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON"), RunData.get_attribute("FOR"),
			int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1)),
		]
	else:
		stats_line = "FOR %d · DEX %d · CON %d  ·  Dash Nv %d · Passiva Nv %d · Ativa Nv %d" % [
			RunData.get_attribute("FOR"), RunData.get_attribute("DEX"), RunData.get_attribute("CON"),
			int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1)),
		]
	var base_line: String = "%s%s\n%s" % [hero_line, weapons_text, stats_line]
	if not RunData.active_attr_infusions.is_empty():
		var anames: Array = []
		for aid in RunData.active_attr_infusions:
			anames.append(String(RunData.ATTR_INFUSIONS.get(String(aid), {}).get("name", String(aid))))
		base_line += "\nInfusões Nv 20: " + " · ".join(anames)
	var glyph_id: String = String(RunData.get("active_glyph"))
	if glyph_id != "":
		var glyph_names := {"vanguard": "Vanguarda", "alchemist": "Alquimista", "reaper": "Ceifador", "bastion": "Bastião"}
		base_line += "\nGlifo: %s" % String(glyph_names.get(glyph_id, glyph_id.capitalize()))
	var biome_name_s: String = String(RunData.get("biome_name"))
	if biome_name_s != "":
		base_line += "\nBioma: %s" % biome_name_s
	if int(RunData.get("best_killstreak")) > 0:
		base_line += "\nMelhor Sequência: ×%d" % int(RunData.get("best_killstreak"))
	var new_achievements: Variant = r.get("new_achievements", [])
	if typeof(new_achievements) == TYPE_ARRAY and not new_achievements.is_empty():
		base_line += "\nConquistas desbloqueadas: %s" % ", ".join(new_achievements)
	return base_line


func _build_damage_text() -> String:
	var dmg_v: Variant = RunData.get("damage_by_source")
	if typeof(dmg_v) != TYPE_DICTIONARY:
		return ""
	var dmg_dict: Dictionary = dmg_v
	if dmg_dict.is_empty():
		return ""
	var total: float = 0.0
	for v in dmg_dict.values():
		total += float(v)
	if total <= 0.0:
		return ""
	var entries: Array = []
	for k in dmg_dict.keys():
		entries.append([String(k), float(dmg_dict[k])])
	entries.sort_custom(func(a, b): return a[1] > b[1])
	var parts: Array = []
	for i in range(mini(4, entries.size())):
		var e_name: String = entries[i][0]
		var e_val: float = entries[i][1]
		var pct: int = int(round(e_val / total * 100.0))
		parts.append("%s %d (%d%%)" % [e_name, int(round(e_val)), pct])
	return "Dano: " + " · ".join(parts)


func _reward_row(res_name: String, found: int, kept: int) -> Label:
	var text: String = "%s: +%d" % [res_name, kept]
	if found != kept:
		text = "%s: +%d  (encontrado %d)" % [res_name, kept, found]
	return UIKit.label(text, 19, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)

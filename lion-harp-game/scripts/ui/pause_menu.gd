# scripts/ui/pause_menu.gd
# Pausa com opções (volume, tremor, tela cheia), controles atuais, ficha da build e abandono da run.
class_name PauseMenu
extends CanvasLayer

signal resumed()
signal abandon_requested()

var _root: Control
var _controls_label: Label
var _build_label: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIKit.dim_rect(0.6))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	center.add_child(hb)

	var left := UIKit.panel()
	hb.add_child(left)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	left.add_child(vb)
	vb.add_child(UIKit.label("PAUSADO", 36, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var b_resume := UIKit.button("Continuar")
	b_resume.pressed.connect(close)
	vb.add_child(b_resume)
	OptionsBuilder.add_options(vb)
	var b_abandon := UIKit.button("Abandonar run (conta como derrota)")
	b_abandon.pressed.connect(_on_abandon)
	vb.add_child(b_abandon)

	var mid := UIKit.panel()
	hb.add_child(mid)
	var vb2 := VBoxContainer.new()
	mid.add_child(vb2)
	vb2.add_child(UIKit.label("Controles", 24, UIKit.C_GOLD))
	_controls_label = UIKit.label("", 16, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	vb2.add_child(_controls_label)

	var right := UIKit.panel()
	right.custom_minimum_size = Vector2(260, 0)
	hb.add_child(right)
	var vb3 := VBoxContainer.new()
	vb3.add_theme_constant_override("separation", 4)
	right.add_child(vb3)
	vb3.add_child(UIKit.label("Ficha da Build", 24, UIKit.C_GOLD))
	_build_label = UIKit.label("", 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	vb3.add_child(_build_label)
	visible = false


func open() -> void:
	_controls_label.text = OptionsBuilder.controls_text()
	_build_label.text = _build_sheet_text()
	visible = true
	UIKit.pop_in(_root)


func _build_sheet_text() -> String:
	var lines: Array = []
	var is_mage: bool = RunData.hero_type == "mage"
	var is_rogue: bool = RunData.hero_type == "rogue"
	var is_paladin: bool = RunData.hero_type == "paladin"
	var is_cleric: bool = RunData.hero_type == "cleric"
	if is_mage:
		lines.append("Herói: Lyra (Arcanista)")
		lines.append("INT %d · WIS %d · CHA %d · CON %d" % [RunData.get_attribute("INT"), RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON")])
	elif is_rogue:
		lines.append("Herói: Kael (Rogue)")
		lines.append("DEX %d · FOR %d · WIS %d · CON %d" % [RunData.get_attribute("DEX"), RunData.get_attribute("FOR"), RunData.get_attribute("WIS"), RunData.get_attribute("CON")])
	elif is_paladin:
		lines.append("Herói: Aldric (Paladino · Bastião Sagrado)")
		lines.append("FOR %d · CON %d · WIS %d · DEX %d" % [RunData.get_attribute("FOR"), RunData.get_attribute("CON"), RunData.get_attribute("WIS"), RunData.get_attribute("DEX")])
		lines.append("Espaço: Investida de Escudo · E: Julgamento · R: Santuário Inviolável")
	elif is_cleric:
		lines.append("Herói: Elara (Clériga · Oráculo de Luz)")
		lines.append("WIS %d · CHA %d · CON %d · FOR %d" % [RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON"), RunData.get_attribute("FOR")])
		lines.append("Espaço: Passo Etéreo · Q/RMB: Chama Guia · R: Intervenção Divina")
	else:
		var dex: int = RunData.get_attribute("DEX")
		var con: int = RunData.get_attribute("CON")
		lines.append("FOR %d · DEX %d · CON %d" % [RunData.get_attribute("FOR"), dex, con])
		var extra_attrs: Array = []
		for ak in ["INT", "WIS", "CHA"]:
			var av: int = RunData.get_attribute(ak)
			if av > 0:
				extra_attrs.append("%s %d" % [ak, av])
		if not extra_attrs.is_empty():
			lines.append(" · ".join(extra_attrs))
	var diff_id: String = String(RunData.get("difficulty")) if RunData.get("difficulty") != null else "normal"
	var diff_labels: Dictionary = {"veteran": "Veterano (+25% espólio)", "nightmare": "Pesadelo (+50% + ✦1)"}
	lines.append("Dificuldade: %s" % String(diff_labels.get(diff_id, "Padrão")))
	lines.append("Dano Total: +%d%%" % int(round((RunData.get_forge_damage_mult() - 1.0) * 100.0)))
	lines.append("Vel. Ataque: +%d%%" % int(round((RunData.get_attack_speed_mult() - 1.0) * 100.0)))
	lines.append("Crítico: %d%%" % int(round(RunData.get_crit_chance() * 100.0)))
	var evasion: float = RunData.get_evasion_chance() if RunData.has_method("get_evasion_chance") else 0.0
	lines.append("Esquiva: %d%%" % int(round(evasion * 100.0)))
	if RunData.has_method("get_tenacity_mult"):
		lines.append("Tenacidade: %d%%" % int(round((1.0 - RunData.get_tenacity_mult()) * 100.0)))
	var meal_id: String = String(RunData.get("active_meal"))
	if meal_id != "":
		lines.append("Refeição: %s" % meal_id.capitalize())
	var glyph_id: String = String(RunData.get("active_glyph"))
	if glyph_id != "":
		var glyph_names := {"vanguard": "Vanguarda", "alchemist": "Alquimista", "reaper": "Ceifador", "bastion": "Bastião"}
		lines.append("Glifo: %s" % String(glyph_names.get(glyph_id, glyph_id.capitalize())))
	var biome_name_s: String = String(RunData.get("biome_name"))
	if biome_name_s != "":
		lines.append("Bioma: %s" % biome_name_s)
	if int(RunData.get("best_killstreak")) > 0:
		lines.append("Melhor Sequência: ×%d" % int(RunData.get("best_killstreak")))
	if float(RunData.get("shrine_buff_time")) > 0.0:
		lines.append("Bênção de Bioma: %ds restantes" % int(ceil(float(RunData.get("shrine_buff_time")))))
	lines.append("")
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		if w == null:
			lines.append("[%d] —" % (i + 1))
			continue
		var inf: Dictionary = RunData.get_infusion(i)
		var inf_text: String = ""
		if not inf.is_empty():
			var lv: int = int(inf["level"])
			inf_text = " (%s %s)" % [RunData.ELEMENT_NAMES.get(inf["element"], inf["element"]), ["", "I", "II", "III"][lv]]
		lines.append("[%d] %s%s" % [i + 1, w.weapon_name, inf_text])
	var fusions_v: Variant = RunData.get("active_fusions")
	if typeof(fusions_v) == TYPE_ARRAY and not (fusions_v as Array).is_empty():
		var fnames: Array = []
		for fid in fusions_v:
			fnames.append(String(RunData.ELEMENT_NAMES.get(String(fid), String(fid))).to_upper())
		lines.append("Fusões: %s" % " · ".join(fnames))
	var a_inf_v: Variant = RunData.get("active_attr_infusions")
	if typeof(a_inf_v) == TYPE_ARRAY and not (a_inf_v as Array).is_empty():
		var anames: Array = []
		for aid in a_inf_v:
			anames.append(String(RunData.ATTR_INFUSIONS.get(String(aid), {}).get("name", String(aid))))
		lines.append("Infusões Nv 20: %s" % " · ".join(anames))
	if bool(RunData.get("has_escape_crystal")):
		lines.append("◆ Cristal de Fuga pronto (Portal ao norte)")
	lines.append("")
	var kit_fmt: String = "Blink Nv %d · Fluxo Nv %d · Onda Nv %d" if is_mage else ("Sombra Nv %d · Oportunista Nv %d · Fumaça Nv %d" if is_rogue else ("Investida de Escudo Nv %d · Aura Retributiva Nv %d · Julgamento Nv %d" if is_paladin else ("Passo Etéreo Nv %d · Conduíte Divino Nv %d · Chama Guia Nv %d" if is_cleric else "Dash Nv %d · Passiva Nv %d · Ativa Nv %d")))
	lines.append(kit_fmt % [int(RunData.kit_levels.get("dash", 1)), int(RunData.kit_levels.get("passive", 1)), int(RunData.kit_levels.get("active", 1))])
	var profs: Array = []
	for id in RunData.proficiencies.keys():
		var lv: int = int(RunData.proficiencies[id])
		if lv > 0 and RunData.PROFICIENCIES.has(id):
			profs.append("%s %d" % [RunData.PROFICIENCIES[id]["name"], lv])
	lines.append("Proficiências: %s" % (", ".join(profs) if not profs.is_empty() else "—"))
	return "\n".join(lines)


func close() -> void:
	if not visible:
		return
	visible = false
	resumed.emit()


func _on_abandon() -> void:
	visible = false
	abandon_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()

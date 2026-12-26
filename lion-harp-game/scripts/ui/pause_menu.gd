# scripts/ui/pause_menu.gd
# Pausa com opções (volume, tremor, tela cheia), controles atuais, ficha da build e abandono da run.
class_name PauseMenu
extends CanvasLayer

signal resumed()
signal abandon_requested()

var _root: Control
var _controls_label: Label
var _build_label: Label
var _b_resume: Button
var _b_abandon: Button
var _confirm_abandon: bool = false
var _left_scroll: ScrollContainer
var _left_body: VBoxContainer
var _right_scroll: ScrollContainer
var _right_body: VBoxContainer
var _build_icons_box: VBoxContainer
var _attrs_box: HFlowContainer


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIKit.dim_rect(0.65))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	center.add_child(hb)

	var left := UIKit.panel()
	left.custom_minimum_size = Vector2(360, 0)
	hb.add_child(left)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	left.add_child(vb)
	vb.add_child(UIKit.label("PAUSADO", 32, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_b_resume = UIKit.primary_button("Continuar", 20, 300)
	_b_resume.pressed.connect(close)
	vb.add_child(_b_resume)
	vb.add_child(UIKit.divider())
	_left_scroll = ScrollContainer.new()
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_scroll.custom_minimum_size = Vector2(330, 340)
	vb.add_child(_left_scroll)
	_left_body = VBoxContainer.new()
	_left_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_body.add_theme_constant_override("separation", 8)
	_left_scroll.add_child(_left_body)
	OptionsBuilder.add_options(_left_body)
	vb.add_child(UIKit.divider(UIKit.C_RED, 0.35))
	_b_abandon = UIKit.danger_button("Abandonar run (derrota)", 16, 300)
	_b_abandon.pressed.connect(_on_abandon)
	vb.add_child(_b_abandon)

	var mid := UIKit.panel()
	mid.custom_minimum_size = Vector2(320, 0)
	hb.add_child(mid)
	var vb2 := VBoxContainer.new()
	vb2.add_theme_constant_override("separation", 8)
	mid.add_child(vb2)
	vb2.add_child(UIKit.label("Controles", 22, UIKit.C_GOLD))
	vb2.add_child(UIKit.divider())
	_controls_label = UIKit.label("", 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb2.add_child(_controls_label)

	var right := UIKit.panel()
	right.custom_minimum_size = Vector2(310, 0)
	hb.add_child(right)
	var vb3 := VBoxContainer.new()
	vb3.add_theme_constant_override("separation", 8)
	right.add_child(vb3)
	vb3.add_child(UIKit.label("Ficha da Build", 22, UIKit.C_GOLD))
	vb3.add_child(UIKit.divider())
	_right_scroll = ScrollContainer.new()
	_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right_scroll.custom_minimum_size = Vector2(280, 400)
	vb3.add_child(_right_scroll)
	_right_body = VBoxContainer.new()
	_right_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_body.add_theme_constant_override("separation", 6)
	_right_scroll.add_child(_right_body)
	_attrs_box = HFlowContainer.new()
	_attrs_box.add_theme_constant_override("h_separation", 5)
	_attrs_box.add_theme_constant_override("v_separation", 4)
	_right_body.add_child(_attrs_box)
	_build_icons_box = VBoxContainer.new()
	_build_icons_box.add_theme_constant_override("separation", 4)
	_right_body.add_child(_build_icons_box)
	_build_label = UIKit.label("", 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
	_build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right_body.add_child(_build_label)
	visible = false


func open() -> void:
	_confirm_abandon = false
	if _b_abandon != null:
		_b_abandon.text = "Abandonar run (derrota)"
	_controls_label.text = OptionsBuilder.controls_text()
	_rebuild_visual_build()
	_build_label.text = _build_sheet_text()
	visible = true
	UIKit.pop_in(_root)
	UIKit.fit_modal_scroll.call_deferred(_left_scroll, _left_body, 360.0)
	UIKit.fit_modal_scroll.call_deferred(_right_scroll, _right_body, 430.0)
	if _b_resume != null:
		UIKit.safe_focus(_b_resume)


func _rebuild_visual_build() -> void:
	for c in _attrs_box.get_children():
		c.queue_free()
	for c in _build_icons_box.get_children():
		c.queue_free()
	var attr_keys: Array = ["INT", "WIS", "CHA", "CON"] if RunData.hero_type == "mage" else (["DEX", "FOR", "WIS", "CON"] if RunData.hero_type == "rogue" else (["FOR", "CON", "WIS", "DEX"] if RunData.hero_type == "paladin" else (["WIS", "CHA", "CON", "FOR"] if RunData.hero_type == "cleric" else ["FOR", "DEX", "CON"])))
	for ak in attr_keys:
		var val: int = RunData.get_attribute(ak)
		var col: Color = UIKit.C_GOLD if val >= 20 else (UIKit.C_WARM if val >= 15 else UIKit.C_TEXT)
		var border: Color = UIKit.C_GOLD if val >= 20 else (UIKit.C_WARM if val >= 15 else Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.55))
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.10, 0.08, 0.068, 0.94), border, 7, 2))
		p.add_child(UIKit.label("%s %d/20%s" % [ak, val, " ★" if val >= 20 else ""], 11, col, HORIZONTAL_ALIGNMENT_CENTER, 1))
		_attrs_box.add_child(p)
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var med := UIKit.icon_medallion(UIKit.weapon_icon_tex(w) if w != null else null, 24, UIKit.C_BRASS, 3, Color(0.075, 0.06, 0.052, 0.94))
		row.add_child(med)
		var txt: String = "[%d] —" % (i + 1)
		var col_w: Color = UIKit.C_MUTED
		if w != null:
			col_w = UIKit.C_TEXT
			var inf: Dictionary = RunData.get_infusion(i)
			var inf_text: String = ""
			if not inf.is_empty():
				var lv: int = int(inf["level"])
				inf_text = " (%s %s)" % [RunData.ELEMENT_NAMES.get(inf["element"], inf["element"]), ["", "I", "II", "III"][clampi(lv, 0, 3)]]
				col_w = RunData.ELEMENT_COLORS.get(String(inf["element"]), UIKit.C_TEXT)
			txt = "[%d] %s%s" % [i + 1, w.weapon_name, inf_text]
		var wl := UIKit.label(txt, 12, col_w, HORIZONTAL_ALIGNMENT_LEFT, 1)
		wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(wl)
		_build_icons_box.add_child(row)


func _build_sheet_text() -> String:
	var lines: Array = []
	var is_mage: bool = RunData.hero_type == "mage"
	var is_rogue: bool = RunData.hero_type == "rogue"
	var is_paladin: bool = RunData.hero_type == "paladin"
	var is_cleric: bool = RunData.hero_type == "cleric"
	if is_mage:
		lines.append("Herói: Edwin (Mago de Magia Selvagem)")
		lines.append("INT %d · WIS %d · CHA %d · CON %d" % [RunData.get_attribute("INT"), RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON")])
		lines.append("Espaço: Blink Arcano · Q/RMB: Onda de Choque · R: Surto Selvagem")
	elif is_rogue:
		lines.append("Herói: Konan (Elfa Assassina de Sombras)")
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
	_confirm_abandon = false
	visible = false
	resumed.emit()


func _on_abandon() -> void:
	if not _confirm_abandon:
		_confirm_abandon = true
		if _b_abandon != null:
			_b_abandon.text = "Confirmar abandono?"
		return
	_confirm_abandon = false
	visible = false
	abandon_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()

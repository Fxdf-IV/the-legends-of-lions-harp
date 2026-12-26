# scripts/ui/choice_screen.gd
# Tela modal com até 3 cartas de escolha (level up e melhoria inicial do kit).
# Teclas 1/2/3 ou clique escolhem. Funciona com o jogo pausado.
class_name ChoiceScreen
extends CanvasLayer

signal chosen(index: int)
signal reroll_requested()

var _root: Control
var _cards_box: HBoxContainer
var _title: Label
var _subtitle: Label
var _build_strip: Label
var _strip_row: HBoxContainer
var _milestone_slot: VBoxContainer
var _reroll_button: Button
var _count: int = 0
var _open: bool = false
var _opened_at: float = 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(UIKit.dim_rect(0.72))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	center.add_child(vb)

	# Faixa visual da build: atributos por herói + miniaturas reais dos slots [1] [2] [3] + fusões
	var strip_panel := UIKit.panel(UIKit.C_PANEL)
	strip_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(strip_panel)
	_strip_row = HBoxContainer.new()
	_strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_strip_row.add_theme_constant_override("separation", 10)
	strip_panel.add_child(_strip_row)
	_build_strip = UIKit.label("", 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_build_strip.visible = false
	vb.add_child(_build_strip)

	# Slot dinâmico de Marco de Nível / Roadmap compacto
	_milestone_slot = VBoxContainer.new()
	_milestone_slot.alignment = BoxContainer.ALIGNMENT_CENTER
	_milestone_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(_milestone_slot)

	_title = UIKit.label("", 38, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 8)
	vb.add_child(_title)
	_subtitle = UIKit.label("", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(_subtitle)
	_cards_box = HBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 22)
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(_cards_box)
	_reroll_button = UIKit.button("Reroll", 15, 200)
	_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll_button.pressed.connect(_on_reroll_pressed)
	_reroll_button.visible = false
	vb.add_child(_reroll_button)
	var hint_hb := HBoxContainer.new()
	hint_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_hb.add_theme_constant_override("separation", 6)
	vb.add_child(hint_hb)
	hint_hb.add_child(UIKit.keycap("1 / 2 / 3", 11))
	hint_hb.add_child(UIKit.label("Escolher carta", 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 2))
	visible = false


func open(title: String, subtitle: String, options: Array, rerolls_left: int = 0, mode: String = "") -> void:
	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	_title.text = title
	_subtitle.text = subtitle
	_build_strip.text = _build_strip_text()
	_rebuild_visual_strip()
	_rebuild_milestone_header(title, mode)
	_count = options.size()
	var first_btn: Button = null
	for i in range(options.size()):
		var card: Control = _make_card(i, options[i])
		_cards_box.add_child(card)
		if first_btn == null and card.has_meta("choose_btn"):
			var candidate: Button = card.get_meta("choose_btn") as Button
			if candidate != null and not candidate.disabled:
				first_btn = candidate
	_reroll_button.visible = rerolls_left > 0
	_reroll_button.text = "Reroll (%d)" % rerolls_left
	visible = true
	_open = true
	_opened_at = Time.get_ticks_msec() / 1000.0
	UIKit.pop_in(_root, 0.98)
	if first_btn != null:
		UIKit.safe_focus(first_btn)
	_animate_cards_in.call_deferred()


func _animate_cards_in() -> void:
	var i: int = 0
	for card in _cards_box.get_children():
		var c: Control = card as Control
		c.modulate.a = 0.0
		c.scale = Vector2(0.88, 0.88)
		var tw: Tween = c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_ignore_time_scale(true)
		tw.tween_interval(0.05 + i * 0.07)
		tw.set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.16)
		tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


func _tween_scale(c: Control, target: float) -> void:
	if not is_instance_valid(c):
		return
	if c.has_meta("_hover_tw"):
		var old_tw: Tween = c.get_meta("_hover_tw") as Tween
		if old_tw != null and old_tw.is_running():
			old_tw.kill()
	var tw: Tween = c.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(c, "scale", Vector2.ONE * target, 0.1).set_ease(Tween.EASE_OUT)
	c.set_meta("_hover_tw", tw)


func is_open() -> bool:
	return _open


func _hero_attrs() -> Array:
	match RunData.hero_type:
		"mage":
			return ["INT", "WIS", "CHA", "CON"]
		"rogue":
			return ["DEX", "FOR", "WIS", "CON"]
		"paladin":
			return ["FOR", "CON", "WIS", "DEX"]
		"cleric":
			return ["WIS", "CHA", "CON", "FOR"]
		_:
			return ["FOR", "DEX", "CON"]


func _extract_display_level(title: String) -> int:
	if title.begins_with("Nível "):
		var tail: String = title.substr(6).strip_edges()
		var num_s: String = ""
		for i in range(tail.length()):
			var ch: String = tail.substr(i, 1)
			if ch >= "0" and ch <= "9":
				num_s += ch
			else:
				break
		if num_s != "":
			return int(num_s)
	return RunData.current_level


func _rebuild_milestone_header(title: String, mode: String) -> void:
	for c in _milestone_slot.get_children():
		c.queue_free()
	var is_level_mode: bool = (mode == "level") or (mode == "" and title.begins_with("Nível "))
	if not is_level_mode:
		_milestone_slot.visible = false
		return
	_milestone_slot.visible = true
	var lv: int = _extract_display_level(title)
	if RunData.has_method("get_level_milestone_info"):
		var ms_v: Variant = RunData.call("get_level_milestone_info", lv)
		if typeof(ms_v) == TYPE_DICTIONARY and not (ms_v as Dictionary).is_empty():
			var ms: Dictionary = ms_v
			var ms_accent: Color = UIKit.C_ARCANE if (RunData.hero_type == "mage" and not bool(ms.get("major", false))) else UIKit.C_GOLD
			var b_title: String = "★ MARCO DE NÍVEL %d — %s" % [int(ms.get("level", lv)), String(ms.get("title", "Evolução"))]
			_milestone_slot.add_child(UIKit.milestone_banner(b_title, String(ms.get("desc", "")), ms_accent))
			return
	var roadmap_text: String = "Nv %d · Próximo Marco: Nv 5 · Ápice aos 20 pts · Fusão Elite = 2× Nv III" % lv
	if RunData.has_method("get_next_level_milestone"):
		var nxt_v: Variant = RunData.call("get_next_level_milestone", lv)
		if typeof(nxt_v) == TYPE_DICTIONARY and not (nxt_v as Dictionary).is_empty():
			var nxt: Dictionary = nxt_v
			var nlv: int = int(nxt.get("level", lv))
			var ntitle: String = String(nxt.get("title", ""))
			roadmap_text = "Nv %d · Próximo Marco: Nv %d (%s) · Ápice aos 20 pts · Fusão Elite = 2× Nv III" % [lv, nlv, ntitle]
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.130, 0.086, 0.058, 0.95), Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.78), 12, 4))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(UIKit.label(roadmap_text, 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 2))
	_milestone_slot.add_child(pill)


func _build_strip_text() -> String:
	var attr_parts: Array = []
	for ak in _hero_attrs():
		var val: int = RunData.get_attribute(ak)
		attr_parts.append("%s ★20" % ak if val >= 20 else "%s %d" % [ak, val])
	var weapons: Array = []
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		if w == null:
			weapons.append("[%d] —" % (i + 1))
			continue
		var inf: Dictionary = RunData.get_infusion(i)
		var inf_text: String = ""
		if not inf.is_empty():
			var lv: int = int(inf["level"])
			inf_text = " (%s %s)" % [RunData.ELEMENT_NAMES.get(inf["element"], inf["element"]), ["", "I", "II", "III"][lv]]
		weapons.append("[%d] %s%s" % [i + 1, w.weapon_name, inf_text])
	var fusions_v: Variant = RunData.get("active_fusions")
	var fusion_tag: String = ""
	if typeof(fusions_v) == TYPE_ARRAY and not (fusions_v as Array).is_empty():
		var fn: Array = []
		for fid in fusions_v:
			fn.append(String(RunData.ELEMENT_NAMES.get(String(fid), String(fid))).to_upper())
		fusion_tag = "  |  ★ %s" % " · ".join(fn)
	return "%s  |  %s%s" % [" · ".join(attr_parts), " · ".join(weapons), fusion_tag]


func _rebuild_visual_strip() -> void:
	for c in _strip_row.get_children():
		c.queue_free()

	# Atributos do herói atual com destaque em >= 15 (quente) e >= 20 (ouro ★20)
	var attr_box := HBoxContainer.new()
	attr_box.add_theme_constant_override("separation", 6)
	attr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_row.add_child(attr_box)
	for ak in _hero_attrs():
		var val: int = RunData.get_attribute(ak)
		var col: Color = UIKit.C_GOLD if val >= 20 else (UIKit.C_WARM if val >= 15 else UIKit.C_TEXT)
		var border: Color = UIKit.C_GOLD if val >= 20 else (UIKit.C_WARM if val >= 15 else Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.55))
		var bg_c: Color = Color(0.24, 0.16, 0.04, 0.96) if val >= 20 else (Color(0.20, 0.115, 0.05, 0.94) if val >= 15 else Color(0.105, 0.072, 0.050, 0.94))
		var ap := PanelContainer.new()
		ap.add_theme_stylebox_override("panel", UIKit.pill_box(bg_c, border, 8, 3))
		ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var txt: String = "%s ★20" % ak if val >= 20 else "%s %d" % [ak, val]
		ap.add_child(UIKit.label(txt, 12, col, HORIZONTAL_ALIGNMENT_CENTER, 2))
		attr_box.add_child(ap)

	var vsep := ColorRect.new()
	vsep.custom_minimum_size = Vector2(1, 24)
	vsep.color = Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.45)
	_strip_row.add_child(vsep)

	# Slots [1] [2] [3] com miniaturas reais de arma/magia + tier da infusão
	var slots_hb := HBoxContainer.new()
	slots_hb.add_theme_constant_override("separation", 6)
	slots_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_row.add_child(slots_hb)
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var w: WeaponData = RunData.get_weapon(i)
		var slot_p := PanelContainer.new()
		var inf: Dictionary = RunData.get_infusion(i)
		var has_inf: bool = not inf.is_empty()
		var el: String = String(inf.get("element", ""))
		var el_col: Color = RunData.ELEMENT_COLORS.get(el, UIKit.C_BRASS) if has_inf else UIKit.C_BRASS
		slot_p.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.102, 0.068, 0.048, 0.95), Color(el_col.r, el_col.g, el_col.b, 0.80 if w != null else 0.38), 6, 3))
		slot_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 4)
		shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_p.add_child(shb)
		shb.add_child(UIKit.label("[%d]" % (i + 1), 11, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
		if w != null:
			var ico := TextureRect.new()
			ico.texture = UIKit.weapon_icon_tex(w)
			ico.custom_minimum_size = Vector2(24, 24)
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shb.add_child(ico)
			if has_inf:
				var lv: int = int(inf["level"])
				var rom: String = ["", "I", "II", "III"][clampi(lv, 0, 3)]
				shb.add_child(UIKit.label(rom, 11, el_col, HORIZONTAL_ALIGNMENT_LEFT, 2))
		else:
			shb.add_child(UIKit.label("—", 11, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 1))
		slots_hb.add_child(slot_p)

	var fusions_v: Variant = RunData.get("active_fusions")
	if typeof(fusions_v) == TYPE_ARRAY and not (fusions_v as Array).is_empty():
		for fid in fusions_v:
			var fs: String = String(fid)
			var fcol: Color = RunData.ELEMENT_COLORS.get(fs, UIKit.C_GOLD)
			var fp := PanelContainer.new()
			fp.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.135, 0.045, 0.96), fcol, 8, 3))
			fp.add_child(UIKit.label("★ %s" % String(RunData.ELEMENT_NAMES.get(fs, fs)).to_upper(), 11, fcol, HORIZONTAL_ALIGNMENT_CENTER, 2))
			_strip_row.add_child(fp)


func _on_reroll_pressed() -> void:
	if not _open or Time.get_ticks_msec() / 1000.0 - _opened_at < 0.25:
		return
	AudioManager.play("ui_click", 0.7, 0.0)
	reroll_requested.emit()


func _make_milestone_card_style(accent: Color, hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.195, 0.132, 0.082, 0.98) if hovered else Color(0.145, 0.098, 0.065, 0.96)
	sb.border_color = accent.lightened(0.22) if hovered else accent
	sb.set_border_width_all(3 if hovered else 2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.42 if hovered else 0.24)
	sb.shadow_size = 12 if hovered else 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 13
	sb.content_margin_bottom = 13
	return sb


func _make_card(index: int, opt: Dictionary) -> Control:
	var accent: Color = opt.get("color", UIKit.C_GOLD)
	var ms_tag: String = String(opt.get("milestone_tag", ""))
	var is_ms: bool = bool(opt.get("is_milestone_card", false)) or ms_tag != ""
	var ms_border: Color = UIKit.C_ARCANE if (RunData.hero_type == "mage" and is_ms and accent == UIKit.C_GOLD) else (accent if is_ms else UIKit.C_GOLD)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(308, 332)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal_sb: StyleBox = _make_milestone_card_style(ms_border, false) if is_ms else UIKit.tex_box("card_frame", 12, 16, 14)
	var hover_sb: StyleBox = _make_milestone_card_style(ms_border, true) if is_ms else UIKit.tex_box("card_hover", 12, 16, 14)
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.add_theme_stylebox_override("panel", normal_sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(vb)

	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(0, 4)
	stripe.color = ms_border if is_ms else accent
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stripe)

	if is_ms:
		var ms_pill := PanelContainer.new()
		ms_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(ms_border.r * 0.22, ms_border.g * 0.16, ms_border.b * 0.26, 0.96), ms_border, 9, 2))
		ms_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ms_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ms_pill.add_child(UIKit.label(ms_tag if ms_tag != "" else "★ MARCO DE NÍVEL", 11, ms_border.lightened(0.24), HORIZONTAL_ALIGNMENT_CENTER, 2))
		vb.add_child(ms_pill)

	var badge: Control = _make_icon_badge(opt, ms_border if is_ms else accent)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(badge)

	var tag_lbl := UIKit.label(String(opt.get("tag", "")), 12, accent, HORIZONTAL_ALIGNMENT_CENTER, 2)
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tag_lbl)

	var t := UIKit.label(String(opt.get("title", "")), 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 5)
	t.add_theme_font_override("font", UIKit.title_font())
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(270, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)

	vb.add_child(UIKit.divider(accent, 0.45, 1))

	var desc_s: String = String(opt.get("desc", ""))
	if "Fusão" in desc_s or "Plasma" in desc_s or "Gelo-Trovão" in desc_s or "Veneno Ácido" in desc_s:
		var syn := PanelContainer.new()
		syn.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.24, 0.155, 0.045, 0.96), UIKit.C_GOLD, 8, 2))
		syn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		syn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn.add_child(UIKit.label("★ DESPERTA FUSÃO ELITE", 11, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
		vb.add_child(syn)

	var ba_text: String = String(opt.get("before_after", ""))
	if ba_text != "":
		var ba_pill := PanelContainer.new()
		ba_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.105, 0.070, 0.046, 0.96), Color(accent.r, accent.g, accent.b, 0.72), 10, 3))
		ba_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ba_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ba_lbl := UIKit.label(ba_text, 12, UIKit.C_GOLD.lightened(0.14), HORIZONTAL_ALIGNMENT_CENTER, 2)
		ba_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ba_pill.add_child(ba_lbl)
		vb.add_child(ba_pill)

	var d := UIKit.label(desc_s, 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(270, 0)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(d)

	var b := UIKit.button("Escolher  [%d]" % (index + 1), 17, 200)
	var on_focus := func():
		card.add_theme_stylebox_override("panel", hover_sb)
		_tween_scale(card, 1.035)
	var on_blur := func():
		card.add_theme_stylebox_override("panel", normal_sb)
		_tween_scale(card, 1.0)
	card.mouse_entered.connect(on_focus)
	card.mouse_exited.connect(on_blur)
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_choose(index)
	)
	b.mouse_entered.connect(on_focus)
	b.mouse_exited.connect(on_blur)
	b.focus_entered.connect(on_focus)
	b.focus_exited.connect(on_blur)
	b.pressed.connect(_choose.bind(index))
	card.set_meta("choose_btn", b)
	vb.add_child(b)
	return card


func _resolve_weapon_tex_from_offer(opt: Dictionary) -> Texture2D:
	var path_s: String = String(opt.get("path", ""))
	if path_s != "" and ResourceLoader.exists(path_s):
		var res: Resource = load(path_s)
		if res is WeaponData:
			return UIKit.weapon_icon_tex(res as WeaponData)
	if opt.has("slot"):
		var w: WeaponData = RunData.get_weapon(int(opt.get("slot", 0)))
		if w != null:
			return UIKit.weapon_icon_tex(w)
	# Fallback seguro por substring do arquivo (inclui as 8 magias de Edwin!)
	var spell_keys: Array = [
		"spell_flame_dart", "spell_arcane_missile", "spell_chromatic_orb", "spell_glacial_ray",
		"spell_ember_cone", "spell_arcane_bonfire", "spell_galvanic_touch", "spell_chill_touch",
	]
	for sk in spell_keys:
		if sk in path_s and ResourceLoader.exists(UIKit.SPRITE_DIR + sk + ".png"):
			return load(UIKit.SPRITE_DIR + sk + ".png")
	return UIKit.weapon_icon_tex(null)


func _make_icon_badge(opt: Dictionary, accent: Color) -> Control:
	var kind: String = String(opt.get("kind", ""))
	if kind in ["weapon", "weapon_reforge"]:
		var wtex: Texture2D = null
		if kind == "weapon":
			wtex = _resolve_weapon_tex_from_offer(opt)
		else:
			var slot_w: WeaponData = RunData.get_weapon(int(opt.get("slot", 0))) if opt.has("slot") else null
			var path_s: String = String(opt.get("path", ""))
			if path_s != "" and ResourceLoader.exists(path_s):
				var res: Resource = load(path_s)
				if res is WeaponData:
					slot_w = res as WeaponData
			if slot_w != null:
				wtex = UIKit.weapon_icon_tex(slot_w)
			elif ResourceLoader.exists(UIKit.SPRITE_DIR + "weapon_hammer.png"):
				wtex = load(UIKit.SPRITE_DIR + "weapon_hammer.png")
		return UIKit.icon_medallion(wtex, 48, accent, 5)

	if kind in ["swap_infusion", "biome_shrine"] and ResourceLoader.exists(UIKit.SPRITE_DIR + "shrine_flame.png"):
		return UIKit.icon_medallion(load(UIKit.SPRITE_DIR + "shrine_flame.png"), 44, accent, 6)

	if kind.begins_with("lore") and ResourceLoader.exists(UIKit.SPRITE_DIR + "altar_lore.png"):
		return UIKit.icon_medallion(load(UIKit.SPRITE_DIR + "altar_lore.png"), 44, accent, 6)

	var icon_key: String = "star"
	var el: String = String(opt.get("element", ""))
	var prof_id: String = String(opt.get("id", opt.get("proficiency", opt.get("proficiency_id", ""))))
	var kit_key: String = String(opt.get("kit_key", opt.get("skill", opt.get("slot_key", opt.get("id", "")))))
	var title_l: String = String(opt.get("title", "")).to_lower()

	if el in ["fire", "lightning", "ice", "poison", "plasma"]:
		icon_key = el
	elif kind in ["kit", "kit_upgrade"]:
		if RunData.hero_type == "mage":
			if kit_key == "dash" or "blink" in title_l:
				icon_key = "blink"
			elif kit_key == "passive" or "fluxo" in title_l or "mana" in title_l:
				icon_key = "mana_flow"
			elif kit_key == "active" or "onda" in title_l or "choque" in title_l:
				icon_key = "shockwave"
			elif kit_key == "ult" or "surto" in title_l:
				icon_key = "wild_surge"
			else:
				icon_key = "wild_surge"
		else:
			if kit_key == "dash":
				icon_key = "dash"
			elif kit_key == "active":
				icon_key = "active"
			elif kit_key == "ult":
				icon_key = "ult"
			else:
				icon_key = "trophy"
	elif kind == "proficiency" or prof_id in ["arcane_ward", "astral_pull", "wild_focus", "tomes", "orbs", "staves", "swift", "magnet", "regen"]:
		match prof_id:
			"arcane_ward":
				icon_key = "shield"
			"astral_pull", "tomes":
				icon_key = "mana_flow"
			"wild_focus", "orbs":
				icon_key = "wild_surge"
			"staves":
				icon_key = "star"
			"swift":
				icon_key = "dash"
			"regen":
				icon_key = "shrine"
			"blades", "axes", "polearms", "daggers", "knives", "crossbows":
				icon_key = "crit"
			_:
				icon_key = "star"
	elif kind in ["attribute", "attribute_split"]:
		icon_key = "star"
	elif kind == "merchant_crystal":
		icon_key = "crystal"
	elif kind.begins_with("merchant"):
		icon_key = "gold"

	var ico_tex: Texture2D = UIKit.ui_tex("icons/icon_%s.png" % icon_key)
	if ico_tex == null:
		ico_tex = UIKit.ui_tex("icons/icon_star.png")
	return UIKit.icon_medallion(ico_tex, 40, accent, 8)


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_3:
			var idx: int = k - KEY_1
			if idx < _count:
				get_viewport().set_input_as_handled()
				_choose(idx)


func _choose(index: int) -> void:
	# Pequeno atraso evita escolher sem querer com clique/tecla que já estava pressionado
	if not _open or Time.get_ticks_msec() / 1000.0 - _opened_at < 0.25:
		return
	_open = false
	visible = false
	AudioManager.play("ui_confirm", 0.7, 0.0)
	chosen.emit(index)

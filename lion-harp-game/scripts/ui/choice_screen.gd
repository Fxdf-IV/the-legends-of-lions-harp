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
	_root.add_child(UIKit.dim_rect(0.7))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	center.add_child(vb)
	var strip_panel := UIKit.panel(Color(0.07, 0.10, 0.11, 0.90))
	strip_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(strip_panel)
	_build_strip = UIKit.label("", 14, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 2)
	strip_panel.add_child(_build_strip)
	_title = UIKit.label("", 40, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 8)
	vb.add_child(_title)
	_subtitle = UIKit.label("", 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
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


func open(title: String, subtitle: String, options: Array, rerolls_left: int = 0) -> void:
	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	_title.text = title
	_subtitle.text = subtitle
	_build_strip.text = _build_strip_text()
	_count = options.size()
	var first_btn: Button = null
	for i in range(options.size()):
		var card: Control = _make_card(i, options[i])
		_cards_box.add_child(card)
		if first_btn == null and card.has_meta("choose_btn"):
			first_btn = card.get_meta("choose_btn") as Button
	_reroll_button.visible = rerolls_left > 0
	_reroll_button.text = "Reroll (%d)" % rerolls_left
	visible = true
	_open = true
	_opened_at = Time.get_ticks_msec() / 1000.0
	UIKit.pop_in(_root, 0.98)
	if first_btn != null:
		_focus_button_safe.call_deferred(first_btn)


func _focus_button_safe(b: Button) -> void:
	if _open and is_instance_valid(b) and b.is_inside_tree():
		b.grab_focus()
	# Cartas entram uma a uma, subindo com rebote
	var i: int = 0
	for card in _cards_box.get_children():
		var c: Control = card as Control
		c.modulate.a = 0.0
		c.scale = Vector2(0.88, 0.88)
		var tw: Tween = c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_ignore_time_scale(true)
		tw.tween_interval(0.06 + i * 0.07)
		tw.set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.16)
		tw.tween_property(c, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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


func _build_strip_text() -> String:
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
	return "FOR %d · DEX %d · CON %d  |  %s%s" % [
		RunData.get_attribute("FOR"), RunData.get_attribute("DEX"), RunData.get_attribute("CON"),
		" · ".join(weapons), fusion_tag,
	]


func _on_reroll_pressed() -> void:
	if not _open or Time.get_ticks_msec() / 1000.0 - _opened_at < 0.25:
		return
	AudioManager.play("ui_click", 0.7, 0.0)
	reroll_requested.emit()


func _make_card(index: int, opt: Dictionary) -> Control:
	var accent: Color = opt.get("color", UIKit.C_GOLD)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(304, 344)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal_sb: StyleBox = UIKit.tex_box("card_frame", 12, 16, 14)
	var hover_sb: StyleBox = UIKit.tex_box("card_hover", 12, 16, 14)
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.add_theme_stylebox_override("panel", normal_sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(vb)
	var stripe := ColorRect.new()
	stripe.custom_minimum_size = Vector2(0, 4)
	stripe.color = accent
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stripe)
	var badge: Control = _make_icon_badge(opt, accent)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(badge)
	var tag_lbl := UIKit.label(String(opt.get("tag", "")), 13, accent, HORIZONTAL_ALIGNMENT_CENTER, 2)
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tag_lbl)
	var t := UIKit.label(String(opt.get("title", "")), 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 5)
	t.add_theme_font_override("font", UIKit.title_font())
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(268, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	var sep := UIKit.divider(accent, 0.45, 1)
	vb.add_child(sep)
	var desc_s: String = String(opt.get("desc", ""))
	if "Fusão" in desc_s or "Plasma" in desc_s or "Gelo-Trovão" in desc_s or "Veneno Ácido" in desc_s:
		var syn := PanelContainer.new()
		syn.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.16, 0.04, 0.92), UIKit.C_GOLD, 8, 2))
		syn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		syn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn.add_child(UIKit.label("★ DESPERTA FUSÃO ELITE", 11, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
		vb.add_child(syn)
	var d := UIKit.label(desc_s, 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(268, 0)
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


func _make_icon_badge(opt: Dictionary, accent: Color) -> Control:
	var kind: String = String(opt.get("kind", ""))
	if kind == "weapon":
		var path_s: String = String(opt.get("path", ""))
		var tex_name: String = "weapon_sword"
		if "axe" in path_s:
			tex_name = "weapon_axe"
		elif "mace" in path_s:
			tex_name = "weapon_mace"
		elif "hammer" in path_s:
			tex_name = "weapon_hammer"
		elif "spear" in path_s:
			tex_name = "weapon_spear"
		elif "staff" in path_s:
			tex_name = "weapon_staff"
		elif "tome" in path_s:
			tex_name = "weapon_tome"
		elif "orb" in path_s:
			tex_name = "weapon_orb"
		elif "crossbow" in path_s:
			tex_name = "weapon_crossbow"
		elif "bow" in path_s:
			tex_name = "weapon_bow"
		elif "dagger" in path_s:
			tex_name = "weapon_dagger"
		elif "sacred_flame" in path_s:
			tex_name = "weapon_censer"
		elif "guiding_bolt" in path_s:
			tex_name = "weapon_holy_bolt"
		elif "radiant_mace" in path_s:
			tex_name = "weapon_mace"
		var icon_path: String = HeroAzlan.SPRITE_DIR + tex_name + ".png"
		if not ResourceLoader.exists(icon_path):
			icon_path = HeroAzlan.SPRITE_DIR + "weapon_sword.png"
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.custom_minimum_size = Vector2(36, 36)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return tr
	if kind == "weapon_reforge" or kind == "swap_infusion" or kind == "biome_shrine":
		var reforge_path: String = HeroAzlan.SPRITE_DIR + ("weapon_hammer.png" if kind == "weapon_reforge" else "shrine_flame.png")
		if ResourceLoader.exists(reforge_path):
			var tr2 := TextureRect.new()
			tr2.texture = load(reforge_path)
			tr2.custom_minimum_size = Vector2(36, 36)
			tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			return tr2
	if kind.begins_with("lore") and ResourceLoader.exists(HeroAzlan.SPRITE_DIR + "altar_lore.png"):
		var tr_lore := TextureRect.new()
		tr_lore.texture = load(HeroAzlan.SPRITE_DIR + "altar_lore.png")
		tr_lore.custom_minimum_size = Vector2(36, 36)
		tr_lore.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_lore.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_lore.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return tr_lore
	var icon_key: String = "star"
	var el: String = String(opt.get("element", ""))
	if el == "fire":
		icon_key = "fire"
	elif el == "lightning":
		icon_key = "lightning"
	elif el == "ice":
		icon_key = "ice"
	elif el == "poison":
		icon_key = "poison"
	elif el == "plasma":
		icon_key = "plasma"
	elif kind in ["attribute", "attribute_split"]:
		icon_key = "star"
	elif kind == "kit_upgrade":
		icon_key = "trophy"
	elif kind == "merchant_crystal":
		icon_key = "crystal"
	elif kind.begins_with("merchant"):
		icon_key = "gold"
	var wrap := CenterContainer.new()
	wrap.custom_minimum_size = Vector2(36, 36)
	wrap.add_child(UIKit.ui_icon(icon_key, 32))
	return wrap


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

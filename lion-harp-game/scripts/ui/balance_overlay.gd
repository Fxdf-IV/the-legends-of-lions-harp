# scripts/ui/balance_overlay.gd
# Painel ao vivo [F8] de balanceamento do Azlan: ajusta AzlanBalance em tempo real
# (sem pausar o jogo) e salva/recarrega res://data/azlan_balance.json.
class_name BalanceOverlay
extends CanvasLayer

const WEAPON_TABS: Array[String] = ["sword", "axe", "spear"]
const WEAPON_TAB_LABELS: Dictionary = {"sword": "Espada", "axe": "Machado", "spear": "Lança"}
const TAB_NAMES: Array[String] = ["Movimento", "Combate", "Espada", "Machado", "Lança"]

var _panel: PanelContainer
var _tabs_box: HBoxContainer
var _content: VBoxContainer
var _status_label: Label
var _tab_buttons: Array[Button] = []
var _active_tab: int = 0


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_build_ui()
	_rebuild_tab_content()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		toggle_overlay()


func toggle_overlay() -> void:
	visible = not visible
	if visible:
		_rebuild_tab_content()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	root.offset_left = -480
	root.offset_top = 16
	root.offset_right = -16
	root.offset_bottom = 16
	add_child(root)

	_panel = UIKit.panel()
	_panel.custom_minimum_size = Vector2(460, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)

	var title_row := HBoxContainer.new()
	outer.add_child(title_row)
	title_row.add_child(UIKit.label("Balanceamento · Azlan", 20, UIKit.C_GOLD))

	outer.add_child(UIKit.label("F8 abre/fecha · JSON: data/azlan_balance.json", 13, UIKit.C_MUTED))

	_tabs_box = HBoxContainer.new()
	_tabs_box.add_theme_constant_override("separation", 4)
	outer.add_child(_tabs_box)
	for i in range(TAB_NAMES.size()):
		var tb := UIKit.button(TAB_NAMES[i], 14, 80.0)
		tb.focus_mode = Control.FOCUS_NONE
		tb.pressed.connect(_on_tab_pressed.bind(i))
		_tabs_box.add_child(tb)
		_tab_buttons.append(tb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)

	_status_label = UIKit.label("", 13, UIKit.C_LIGHTNING)
	outer.add_child(_status_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	outer.add_child(footer)

	var btn_save := UIKit.button("Salvar JSON", 14, 100.0)
	btn_save.focus_mode = Control.FOCUS_NONE
	btn_save.pressed.connect(_on_save_pressed)
	footer.add_child(btn_save)

	var btn_reload := UIKit.button("Recarregar JSON", 14, 110.0)
	btn_reload.focus_mode = Control.FOCUS_NONE
	btn_reload.pressed.connect(_on_reload_pressed)
	footer.add_child(btn_reload)

	var btn_default := UIKit.button("Padrão", 14, 80.0)
	btn_default.focus_mode = Control.FOCUS_NONE
	btn_default.pressed.connect(_on_default_pressed)
	footer.add_child(btn_default)

	var btn_close := UIKit.button("Fechar [F8]", 14, 90.0)
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.pressed.connect(func(): visible = false)
	footer.add_child(btn_close)


func _on_tab_pressed(idx: int) -> void:
	_active_tab = idx
	_rebuild_tab_content()


func _on_save_pressed() -> void:
	AzlanBalance.save()
	_status_label.text = "Salvo em data/azlan_balance.json!"


func _on_reload_pressed() -> void:
	AzlanBalance.reload()
	AzlanBalance.apply_live_to_tree(get_tree())
	_status_label.text = "Recarregado de data/azlan_balance.json."
	_rebuild_tab_content()


func _on_default_pressed() -> void:
	AzlanBalance.reset_defaults()
	AzlanBalance.apply_live_to_tree(get_tree())
	_status_label.text = "Restaurado para os valores padrão."
	_rebuild_tab_content()


func _rebuild_tab_content() -> void:
	for c in _content.get_children():
		c.queue_free()
	match _active_tab:
		0:
			_build_movement_tab()
		1:
			_build_combat_tab()
		2:
			_build_weapon_tab("sword")
		3:
			_build_weapon_tab("axe")
		4:
			_build_weapon_tab("spear")


func _add_section_label(text: String) -> void:
	_content.add_child(UIKit.label(text, 15, UIKit.C_GOLD))


func _add_slider(section: String, key: String, min_v: float, max_v: float, step: float, label_text: String, note: String = "") -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_content.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var lbl := UIKit.label(label_text, 14, UIKit.C_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl)
	var val_label := UIKit.label(_format_val(AzlanBalance.get_f(section, key, min_v), step), 14, UIKit.C_MUTED)
	head.add_child(val_label)

	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = AzlanBalance.get_f(section, key, min_v)
	slider.value_changed.connect(func(v: float):
		AzlanBalance.set_f(section, key, v)
		AzlanBalance.apply_live_to_tree(get_tree())
		val_label.text = _format_val(v, step)
	)
	row.add_child(slider)

	if note != "":
		row.add_child(UIKit.label(note, 11, UIKit.C_MUTED))


func _format_val(v: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % int(round(v))
	return "%.3f" % v


func _build_movement_tab() -> void:
	_add_section_label("Movimento")
	_add_slider("movement", "move_speed", 110.0, 260.0, 2.0, "Velocidade base")
	_add_slider("movement", "backpedal_mult", 0.40, 0.70, 0.01, "Recuo %", "padrao -35% = 0.65")
	_add_slider("dash", "speed", 420.0, 920.0, 10.0, "Vel. Dash")
	_add_slider("dash", "cooldown", 0.45, 1.80, 0.05, "Recarga Dash")
	_add_slider("progression", "dex_move_per_pt", 0.0, 0.05, 0.002, "DEX -> Vel. Movimento")


func _build_combat_tab() -> void:
	_add_section_label("Combate")
	_add_slider("combat", "attack_speed_scale", 0.50, 1.80, 0.05, "Escala Vel. Ataque")
	_add_slider("progression", "dex_atk_speed_per_pt", 0.0, 0.06, 0.002, "DEX -> Vel. Ataque")
	_add_slider("combat", "combo_impulse_scale", 1.0, 7.0, 0.2, "Impulso de Golpes")
	_add_slider("combat", "hitstop_scale", 0.0, 2.0, 0.1, "Hitstop Escala")
	_add_slider("combat", "input_buffer_sec", 0.0, 0.30, 0.02, "Input Buffer s")


func _build_weapon_tab(wkey: String) -> void:
	_add_section_label(WEAPON_TAB_LABELS.get(wkey, wkey))
	var weapons_v: Variant = AzlanBalance.get_data().get("weapons", {})
	if typeof(weapons_v) != TYPE_DICTIONARY or not (weapons_v as Dictionary).has(wkey):
		_content.add_child(UIKit.label("Sem dados para esta arma.", 13, UIKit.C_MUTED))
		return
	var wcfg: Dictionary = (weapons_v as Dictionary)[wkey]

	_add_weapon_slider(wcfg, "base_damage", 6.0, 40.0, 0.5, "Dano Base")
	_add_weapon_slider(wcfg, "reach", 70.0, 230.0, 2.0, "Alcance")
	_add_weapon_slider(wcfg, "knockback", 60.0, 380.0, 5.0, "Empurrão")

	var moves_v: Variant = wcfg.get("moves", [])
	if typeof(moves_v) != TYPE_ARRAY:
		return
	var moves: Array = moves_v
	for i in range(moves.size()):
		var mv: Variant = moves[i]
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		_content.add_child(UIKit.label("Golpe %d" % (i + 1), 13, UIKit.C_LIGHTNING))
		_add_move_slider(mv as Dictionary, "duration", 0.18, 1.20, 0.02, "Duração")
		_add_move_slider(mv as Dictionary, "impulse", 0.0, 100.0, 2.0, "Impulso")


func _add_weapon_slider(wcfg: Dictionary, key: String, min_v: float, max_v: float, step: float, label_text: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_content.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var lbl := UIKit.label(label_text, 14, UIKit.C_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl)
	var val_label := UIKit.label(_format_val(float(wcfg.get(key, min_v)), step), 14, UIKit.C_MUTED)
	head.add_child(val_label)

	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = float(wcfg.get(key, min_v))
	slider.value_changed.connect(func(v: float):
		wcfg[key] = v
		AzlanBalance.apply_live_to_tree(get_tree())
		val_label.text = _format_val(v, step)
	)
	row.add_child(slider)


func _add_move_slider(mdict: Dictionary, key: String, min_v: float, max_v: float, step: float, label_text: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_content.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var lbl := UIKit.label("  " + label_text, 13, UIKit.C_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl)
	var val_label := UIKit.label(_format_val(float(mdict.get(key, min_v)), step), 13, UIKit.C_MUTED)
	head.add_child(val_label)

	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = float(mdict.get(key, min_v))
	slider.value_changed.connect(func(v: float):
		mdict[key] = v
		AzlanBalance.apply_live_to_tree(get_tree())
		val_label.text = _format_val(v, step)
	)
	row.add_child(slider)

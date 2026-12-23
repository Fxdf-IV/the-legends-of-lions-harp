# scripts/ui/options_builder.gd
# Controles de opções compartilhados entre menu principal e pausa.
class_name OptionsBuilder
extends RefCounted

const REBIND_ACTIONS: Array = [
	["Dash / Esquiva Tática", "dash"],
	["Correr (segurar)", "sprint"],
	["Atacar", "attack"],
	["Habilidade Ativa", "active_skill"],
	["Ultimate", "ultimate"],
	["Interagir", "interact"],
	["Arma 1", "weapon_slot_1"],
	["Arma 2", "weapon_slot_2"],
	["Arma 3", "weapon_slot_3"],
	["Pausar", "pause"],
]


static func add_options(parent: Control) -> void:
	parent.add_child(_slider_row("Música", "music"))
	parent.add_child(_slider_row("Efeitos", "sfx"))
	parent.add_child(_shake_slider_row())
	var flashes := CheckBox.new()
	flashes.text = "Flashes de luz intensos"
	flashes.button_pressed = bool(SaveManager.get_setting("flashes"))
	flashes.add_theme_font_size_override("font_size", 17)
	flashes.toggled.connect(func(on: bool): SaveManager.set_setting("flashes", on))
	parent.add_child(flashes)
	var auto_pause := CheckBox.new()
	auto_pause.text = "Pausar ao perder foco"
	auto_pause.button_pressed = bool(SaveManager.get_setting("auto_pause_unfocus"))
	auto_pause.add_theme_font_size_override("font_size", 17)
	auto_pause.toggled.connect(func(on: bool): SaveManager.set_setting("auto_pause_unfocus", on))
	parent.add_child(auto_pause)
	var dof := CheckBox.new()
	dof.text = "Profundidade de campo (HD-2D)"
	dof.button_pressed = bool(SaveManager.get_setting("hd2d_dof"))
	dof.add_theme_font_size_override("font_size", 17)
	dof.toggled.connect(func(on: bool):
		SaveManager.set_setting("hd2d_dof", on)
		if parent.is_inside_tree():
			EnvUtil.refresh_hd2d_dof(parent.get_tree())
	)
	parent.add_child(dof)
	var la := CheckBox.new()
	la.text = "Câmera dinâmica (look-ahead)"
	var cam_la: Variant = SaveManager.get_setting("camera_lookahead")
	la.button_pressed = bool(cam_la) if cam_la != null else true
	la.add_theme_font_size_override("font_size", 17)
	la.toggled.connect(func(on: bool): SaveManager.set_setting("camera_lookahead", on))
	parent.add_child(la)
	var hc := CheckBox.new()
	hc.text = "Modo Alto Contraste (daltonismo)"
	hc.button_pressed = bool(SaveManager.get_setting("high_contrast"))
	hc.add_theme_font_size_override("font_size", 17)
	hc.toggled.connect(func(on: bool): SaveManager.set_setting("high_contrast", on))
	parent.add_child(hc)
	var fs := CheckBox.new()
	fs.text = "Tela cheia (F11)"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.add_theme_font_size_override("font_size", 17)
	fs.toggled.connect(func(on: bool): GameManager.set_fullscreen(on))
	parent.add_child(fs)


static func _slider_row(text: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UIKit.label(text, 17, UIKit.C_TEXT)
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(SaveManager.get_setting(key))
	s.custom_minimum_size = Vector2(170, 24)
	s.value_changed.connect(func(v: float):
		SaveManager.data["settings"][key] = v
		if key == "music":
			AudioManager.refresh_music_volume()
		else:
			AudioManager.play("ui_click", 0.8, 0.0)
	)
	s.drag_ended.connect(func(_changed: bool): SaveManager.save_game())
	row.add_child(s)
	return row


static func _shake_slider_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UIKit.label("Tremor", 17, UIKit.C_TEXT)
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.1
	s.value = float(SaveManager.get_setting("shake_intensity"))
	s.custom_minimum_size = Vector2(170, 24)
	row.add_child(s)
	var pct := UIKit.label("%d%%" % int(round(s.value * 100.0)), 15, UIKit.C_MUTED)
	pct.custom_minimum_size = Vector2(44, 0)
	row.add_child(pct)
	s.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(round(v * 100.0))
		SaveManager.data["settings"]["shake_intensity"] = v
		SaveManager.data["settings"]["screen_shake"] = v > 0.01
	)
	s.drag_ended.connect(func(_changed: bool): SaveManager.save_game())
	return row


static func controls_text() -> String:
	var lines: Array = [
		["Mover", "move_up"],
		["Atacar (segure para combo)", "attack"],
		["Dash / Esquiva Tática", "dash"],
		["Correr (segurar)", "sprint"],
		["Habilidade Ativa", "active_skill"],
		["Ultimate", "ultimate"],
		["Interagir", "interact"],
		["Arma 1 / 2 / 3", "weapon_slot_1"],
		["Próxima / anterior arma", "weapon_next"],
		["Pausar", "pause"],
	]
	var out: String = ""
	for l in lines:
		var keys: String = GameManager.describe_action(l[1])
		if l[1] == "move_up":
			keys = "WASD / setas"
		elif l[1] == "weapon_slot_1":
			keys = "1 / 2 / 3"
		elif l[1] == "weapon_next":
			keys = "Roda do mouse"
		out += "%s:  %s\n" % [l[0], keys]
	out += "\nTrocar de arma deixa o próximo golpe CRÍTICO.\nFogo III + Raio III em armas diferentes = PLASMA."
	return out


# ─── Remapeamento de teclas/mouse ────────────────────────────────────────────
class _RebindCapture extends Control:
	var on_captured: Callable = Callable()
	var on_cancel: Callable = Callable()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		grab_focus.call_deferred()

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
				if on_cancel.is_valid():
					on_cancel.call()
			else:
				if on_captured.is_valid():
					on_captured.call(event)
			queue_free()
		elif event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if on_captured.is_valid():
				on_captured.call(event)
			queue_free()


static func add_rebind_controls(parent: Control, on_changed: Callable = Callable()) -> void:
	var rows: Dictionary = {}
	var status_label: Label = UIKit.label("", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
	for entry in REBIND_ACTIONS:
		var action_name: String = entry[0]
		var action_id: String = entry[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := UIKit.label(action_name, 15, UIKit.C_TEXT)
		l.custom_minimum_size = Vector2(240, 0)
		row.add_child(l)
		var b := UIKit.button(GameManager.describe_action(action_id), 14, 150)
		row.add_child(b)
		rows[action_id] = b
		b.pressed.connect(func():
			status_label.text = "Pressione tecla/botão... [Esc cancela]"
			var capture := _RebindCapture.new()
			parent.add_child(capture)
			capture.on_captured = func(event: InputEvent):
				GameManager.rebind_action(action_id, event)
				b.text = GameManager.describe_action(action_id)
				status_label.text = ""
				if on_changed.is_valid():
					on_changed.call()
			capture.on_cancel = func():
				status_label.text = ""
		)
		parent.add_child(row)
	parent.add_child(status_label)
	var b_reset := UIKit.button("Restaurar padrões", 15, 220)
	b_reset.pressed.connect(func():
		GameManager.reset_input_bindings()
		for action_id in rows.keys():
			rows[action_id].text = GameManager.describe_action(action_id)
		if on_changed.is_valid():
			on_changed.call()
	)
	parent.add_child(b_reset)

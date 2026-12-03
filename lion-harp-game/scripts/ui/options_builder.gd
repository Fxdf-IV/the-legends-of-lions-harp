# scripts/ui/options_builder.gd
# Controles de opções compartilhados entre menu principal e pausa.
class_name OptionsBuilder
extends RefCounted


static func add_options(parent: Control) -> void:
	parent.add_child(_slider_row("Música", "music"))
	parent.add_child(_slider_row("Efeitos", "sfx"))
	var shake := CheckBox.new()
	shake.text = "Tremor de tela"
	shake.button_pressed = bool(SaveManager.get_setting("screen_shake"))
	shake.add_theme_font_size_override("font_size", 17)
	shake.toggled.connect(func(on: bool): SaveManager.set_setting("screen_shake", on))
	parent.add_child(shake)
	var flashes := CheckBox.new()
	flashes.text = "Flashes de luz intensos"
	flashes.button_pressed = bool(SaveManager.get_setting("flashes"))
	flashes.add_theme_font_size_override("font_size", 17)
	flashes.toggled.connect(func(on: bool): SaveManager.set_setting("flashes", on))
	parent.add_child(flashes)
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


static func controls_text() -> String:
	var lines: Array = [
		["Mover", "move_up"],
		["Atacar (segure para combo)", "attack"],
		["Dash — Passo do Predador", "dash"],
		["Ativa — Ponteiro de Ferro", "active_skill"],
		["Ultimate — Desafiando a Morte", "ultimate"],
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

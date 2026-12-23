# scripts/autoloads/game_manager.gd
# Estado geral do jogo, transições de cena e encerramento único da run.
extends Node

enum GameState {
	MENU,
	TAVERN,
	PLAYING,
	PAUSED,
	GAME_OVER,
	VICTORY
}

const SCENE_MENU: String = "res://scenes/main_menu.tscn"
const SCENE_TAVERN: String = "res://scenes/tavern/tavern.tscn"
const SCENE_DUNGEON: String = "res://scenes/dungeon/dungeon.tscn"

# Ações cujo bind de teclado/mouse pode ser remapeado e persistido (eventos de gamepad não entram aqui).
const REBINDABLE_ACTIONS: Array[String] = [
	"dash", "sprint", "attack", "active_skill", "ultimate", "interact",
	"weapon_slot_1", "weapon_slot_2", "weapon_slot_3", "pause",
]

var state: GameState = GameState.MENU
var last_result: Dictionary = {}
var _run_id: int = 0
var _result_applied_for_run: int = -1
var _fade_rect: ColorRect
var _transitioning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	apply_saved_keybindings()
	_apply_display_settings()
	_build_fade()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if DisplayServer.get_name() != "headless" and state == GameState.PLAYING and bool(SaveManager.get_setting("auto_pause_unfocus")):
			EventBus.emit_signal("auto_pause_requested")


# Cortina de transição entre cenas (cor de fundo do DESIGN.md); começa escura e abre na largada.
func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.035, 0.055, 0.062, 1.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(0.05)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.45)


# ─── Fluxo de cenas ──────────────────────────────────────────────────────────
func goto_menu() -> void:
	state = GameState.MENU
	_change_scene(SCENE_MENU)


func goto_tavern() -> void:
	state = GameState.TAVERN
	_change_scene(SCENE_TAVERN)


func goto_dungeon() -> void:
	_change_scene(SCENE_DUNGEON)


func _change_scene(path: String) -> void:
	if DisplayServer.get_name() == "headless" or _fade_rect == null:
		get_tree().paused = false
		get_tree().call_deferred("change_scene_to_file", path)
		return
	if _transitioning:
		return
	_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	Engine.time_scale = 1.0
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.2).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		get_tree().paused = false
		get_tree().change_scene_to_file(path)
	)
	tw.tween_interval(0.12)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.32).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_transitioning = false
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


# ─── Run ─────────────────────────────────────────────────────────────────────
func start_run() -> void:
	_run_id += 1
	last_result = {}
	RunData.start_new_run()
	state = GameState.PLAYING
	EventBus.emit_signal("run_started")


func pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	get_tree().paused = true


func resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	get_tree().paused = false


func end_run(victory: bool, is_extraction: bool = false) -> Dictionary:
	# Idempotente: chamadas repetidas na mesma run devolvem o mesmo resultado
	if _result_applied_for_run == _run_id:
		return last_result
	_result_applied_for_run = _run_id
	state = GameState.VICTORY if victory else GameState.GAME_OVER
	last_result = RunData.build_result(victory, is_extraction)
	SaveManager.apply_run_result(last_result)
	EventBus.emit_signal("run_ended", victory)
	return last_result


func is_playing() -> bool:
	return state == GameState.PLAYING


var _hitstop_active: bool = false


func hitstop(duration: float = 0.04, time_scale: float = 0.06) -> void:
	if _hitstop_active or DisplayServer.get_name() == "headless":
		return
	if get_tree().paused:
		return
	_hitstop_active = true
	Engine.time_scale = clampf(time_scale, 0.02, 1.0)
	get_tree().create_timer(duration, true, false, true).timeout.connect(func():
		Engine.time_scale = 1.0
		_hitstop_active = false
	)


# ─── Configurações ───────────────────────────────────────────────────────────
func _apply_display_settings() -> void:
	set_fullscreen(bool(SaveManager.get_setting("fullscreen")), false)


func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if persist:
		SaveManager.set_setting("fullscreen", enabled)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		set_fullscreen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)


# ─── Input Map ───────────────────────────────────────────────────────────────
# Garante as ações do protótipo mesmo que o project.godot não as tenha.
func _ensure_input_actions() -> void:
	_add_key("move_up", KEY_W); _add_key("move_up", KEY_UP)
	_add_key("move_down", KEY_S); _add_key("move_down", KEY_DOWN)
	_add_key("move_left", KEY_A); _add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D); _add_key("move_right", KEY_RIGHT)
	_add_key("dash", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("attack", KEY_Z)
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_key("active_skill", KEY_Q)
	_add_mouse("active_skill", MOUSE_BUTTON_RIGHT)
	_add_key("ultimate", KEY_R)
	_add_key("interact", KEY_E)
	_add_key("pause", KEY_ESCAPE)
	_add_key("weapon_slot_1", KEY_1)
	_add_key("weapon_slot_2", KEY_2)
	_add_key("weapon_slot_3", KEY_3)
	_add_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP)

	# ─── Gamepad ──────────────────────────────────────────────────────────
	_add_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_button("dash", JOY_BUTTON_A)
	_add_joy_button("sprint", JOY_BUTTON_LEFT_STICK)
	_add_joy_button("attack", JOY_BUTTON_X)
	_add_joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_button("active_skill", JOY_BUTTON_B)
	_add_joy_button("active_skill", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy_button("ultimate", JOY_BUTTON_Y)
	_add_joy_axis("ultimate", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy_button("weapon_next", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_button("interact", JOY_BUTTON_DPAD_UP)
	_add_joy_button("interact", JOY_BUTTON_BACK)
	_add_joy_button("pause", JOY_BUTTON_START)
	# D-pad também navega menus (ui_* já usam joy hat por padrão no Godot, isto só reforça).
	_add_joy_button("ui_up", JOY_BUTTON_DPAD_UP)
	_add_joy_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_button("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_button("ui_accept", JOY_BUTTON_A)
	_add_joy_button("ui_cancel", JOY_BUTTON_B)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.5)


func _add_key(action: String, key: Key) -> void:
	_ensure_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev.physical_keycode == key or ev.keycode == key):
			return
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)


func _add_mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and ev.button_index == button:
			return
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)


func _add_joy_button(action: String, button: JoyButton) -> void:
	_ensure_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return
	var e := InputEventJoypadButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)


func _add_joy_axis(action: String, axis: JoyAxis, axis_value: float) -> void:
	_ensure_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and signf(ev.axis_value) == signf(axis_value):
			return
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = axis_value
	InputMap.action_add_event(action, e)


func _joy_button_name(button: JoyButton) -> String:
	match button:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_BACK: return "Back"
		JOY_BUTTON_START: return "Start"
		JOY_BUTTON_DPAD_UP: return "D-pad ↑"
		JOY_BUTTON_DPAD_DOWN: return "D-pad ↓"
		JOY_BUTTON_DPAD_LEFT: return "D-pad ←"
		JOY_BUTTON_DPAD_RIGHT: return "D-pad →"
		_: return "Gamepad"


func describe_action(action: String) -> String:
	# Texto das teclas/mouse atuais de uma ação, para o HUD/controles refletirem o mapa real
	if not InputMap.has_action(action):
		return "?"
	var names := PackedStringArray()
	var has_joy: bool = false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			names.append(OS.get_keycode_string(code))
		elif ev is InputEventMouseButton:
			match ev.button_index:
				MOUSE_BUTTON_LEFT: names.append("Mouse Esq.")
				MOUSE_BUTTON_RIGHT: names.append("Mouse Dir.")
				MOUSE_BUTTON_WHEEL_UP: names.append("Roda ↑")
				MOUSE_BUTTON_WHEEL_DOWN: names.append("Roda ↓")
				_: names.append("Mouse")
		elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			has_joy = true
	if names.is_empty():
		return "🎮" if has_joy else "?"
	var text: String = " / ".join(names)
	if has_joy:
		text += "  (🎮)"
	return text


# ─── Remapeamento persistente ────────────────────────────────────────────────
func apply_saved_keybindings() -> void:
	var saved: Dictionary = SaveManager.get_keybindings()
	for action in REBINDABLE_ACTIONS:
		var events_data: Variant = saved.get(action)
		if typeof(events_data) != TYPE_ARRAY or events_data.is_empty():
			continue
		_clear_key_mouse_events(action)
		for ed in events_data:
			if typeof(ed) != TYPE_DICTIONARY:
				continue
			var ev: InputEvent = _event_from_dict(ed)
			if ev != null:
				InputMap.action_add_event(action, ev)


func _clear_key_mouse_events(action: String) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			InputMap.action_erase_event(action, ev)


func _event_from_dict(ed: Dictionary) -> InputEvent:
	var type: String = String(ed.get("type", ""))
	if type == "key":
		var e := InputEventKey.new()
		e.physical_keycode = int(ed.get("code", 0))
		return e
	elif type == "mouse":
		var e2 := InputEventMouseButton.new()
		e2.button_index = int(ed.get("code", 0))
		return e2
	return null


func rebind_action(action: String, event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	if not REBINDABLE_ACTIONS.has(action):
		return
	_clear_key_mouse_events(action)
	InputMap.action_add_event(action, event)
	var serialized: Array = []
	if event is InputEventKey:
		var key_code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		serialized.append({"type": "key", "code": int(key_code)})
	else:
		serialized.append({"type": "mouse", "code": int(event.button_index)})
	SaveManager.set_keybinding(action, serialized)


func reset_input_bindings() -> void:
	SaveManager.reset_keybindings()
	for action in REBINDABLE_ACTIONS:
		_clear_key_mouse_events(action)
	_ensure_input_actions()

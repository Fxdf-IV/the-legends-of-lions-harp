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

var state: GameState = GameState.MENU
var last_result: Dictionary = {}
var _run_id: int = 0
var _result_applied_for_run: int = -1
var _fade_rect: ColorRect
var _transitioning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	_apply_display_settings()
	_build_fade()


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


func end_run(victory: bool) -> Dictionary:
	# Idempotente: chamadas repetidas na mesma run devolvem o mesmo resultado
	if _result_applied_for_run == _run_id:
		return last_result
	_result_applied_for_run = _run_id
	state = GameState.VICTORY if victory else GameState.GAME_OVER
	last_result = RunData.build_result(victory)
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


func describe_action(action: String) -> String:
	# Texto das teclas atuais de uma ação, para o HUD/controles refletirem o mapa real
	var names := PackedStringArray()
	if not InputMap.has_action(action):
		return "?"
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
	return " / ".join(names)

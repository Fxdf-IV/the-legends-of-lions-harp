# scripts/ui/main_menu.gd
# Menu principal: jogar (taverna), opções, controles, apagar progresso e sair.
extends Control

const VERSION: String = "Protótipo 2D 0.2"

var _main_box: VBoxContainer
var _sub_panel: PanelContainer
var _sub_box: VBoxContainer
var _confirm_reset: bool = false
var _t: float = 0.0
var _azlan: TextureRect


func _ready() -> void:
	get_tree().paused = false
	GameManager.state = GameManager.GameState.MENU
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_tavern")

	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.05, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/textures/PNG/floor_wood_planks.png")
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	floor_tex.modulate = Color(0.28, 0.22, 0.2)
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_tex)

	_azlan = TextureRect.new()
	_azlan.texture = load("res://assets/sprites/game2d/azlan.png")
	_azlan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_azlan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_azlan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_azlan.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_azlan.offset_left = -470
	_azlan.offset_right = -110
	_azlan.offset_top = -280
	_azlan.offset_bottom = 300
	add_child(_azlan)

	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.offset_left = 110
	left.offset_top = -250
	left.offset_right = 110
	left.offset_bottom = -250
	left.add_theme_constant_override("separation", 14)
	add_child(left)
	left.add_child(UIKit.label("The Legends of", 30, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 6))
	left.add_child(UIKit.label("LION'S HARP", 72, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 10))
	left.add_child(UIKit.label("Roguelite de ação · taverna · 3 armas", 18, UIKit.C_TEXT))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	left.add_child(spacer)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 10)
	left.add_child(_main_box)
	var b_play := UIKit.button("Jogar", 24, 320)
	b_play.pressed.connect(func(): GameManager.goto_tavern())
	_main_box.add_child(b_play)
	var b_quick := UIKit.button("Run rápida (direto à dungeon)", 18, 320)
	b_quick.pressed.connect(func(): GameManager.goto_dungeon())
	_main_box.add_child(b_quick)
	var b_opt := UIKit.button("Opções e controles", 20, 320)
	b_opt.pressed.connect(_show_options)
	_main_box.add_child(b_opt)
	var b_quit := UIKit.button("Sair", 20, 320)
	b_quit.pressed.connect(func(): get_tree().quit())
	_main_box.add_child(b_quit)
	b_play.grab_focus.call_deferred()

	var stats := UIKit.label("Runs: %d  ·  Vitórias: %d  ·  Melhor tempo: %s" % [SaveManager.get_value("runs"), SaveManager.get_value("wins"), UIKit.format_time(float(SaveManager.data.get("best_time", 0.0)))], 15, UIKit.C_MUTED)
	left.add_child(stats)

	var ver := UIKit.label(VERSION + " · Godot 4.6", 13, UIKit.C_MUTED)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -260
	ver.offset_top = -32
	ver.offset_right = -260
	ver.offset_bottom = -32
	add_child(ver)

	# Painel de opções
	_sub_panel = UIKit.panel()
	_sub_panel.set_anchors_preset(Control.PRESET_CENTER)
	_sub_panel.offset_left = -330
	_sub_panel.offset_top = -280
	_sub_panel.offset_right = -330
	_sub_panel.offset_bottom = -280
	_sub_panel.visible = false
	add_child(_sub_panel)
	_sub_box = VBoxContainer.new()
	_sub_box.add_theme_constant_override("separation", 10)
	_sub_panel.add_child(_sub_box)


func _process(delta: float) -> void:
	_t += delta
	_azlan.position.y += sin(_t * 1.6) * 0.15


func _show_options() -> void:
	for c in _sub_box.get_children():
		c.queue_free()
	_confirm_reset = false
	_sub_box.add_child(UIKit.label("Opções", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 30)
	_sub_box.add_child(hb)
	var opts := VBoxContainer.new()
	opts.add_theme_constant_override("separation", 10)
	hb.add_child(opts)
	OptionsBuilder.add_options(opts)
	var b_reset := UIKit.button("Apagar progresso salvo", 16, 260)
	b_reset.pressed.connect(_on_reset.bind(b_reset))
	opts.add_child(b_reset)
	hb.add_child(UIKit.label(OptionsBuilder.controls_text(), 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0))
	var b_close := UIKit.button("Voltar", 18, 200)
	b_close.pressed.connect(_close_options)
	_sub_box.add_child(b_close)
	_sub_panel.visible = true
	_main_box.visible = false
	b_close.grab_focus.call_deferred()


func _on_reset(b: Button) -> void:
	if not _confirm_reset:
		_confirm_reset = true
		b.text = "Confirmar: apagar tudo?"
		return
	SaveManager.reset_progress()
	b.text = "Progresso apagado"
	b.disabled = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _sub_panel.visible:
		_close_options()


func _close_options() -> void:
	_sub_panel.visible = false
	_main_box.visible = true

# scripts/ui/main_menu.gd
# Menu principal: jogar (taverna), opções, controles, apagar progresso e sair.
extends Control

const VERSION: String = "Demo HD-2D 1.5.1"

var _main_box: VBoxContainer
var _sub_panel: PanelContainer
var _sub_box: VBoxContainer
var _confirm_reset: bool = false
var _t: float = 0.0
var _azlan: TextureRect
var _azlan_base_y: float = 0.0
var _azlan_halo: TextureRect
var _slot_buttons: Array[Button] = []
var _slot_summary_label: Label
var _stats_label: Label


func _ready() -> void:
	get_tree().paused = false
	GameManager.state = GameManager.GameState.MENU
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_tavern")
	EnvUtil.add_world_environment(self, 0.12, 0.62, 1.18)

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.04, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/textures/PNG/floor_wood_planks.png")
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	floor_tex.modulate = Color(0.24, 0.19, 0.18)
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_tex)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vshader: Shader = load("res://assets/shaders/ambient_vignette.gdshader")
	if vshader != null:
		var vmat := ShaderMaterial.new()
		vmat.shader = vshader
		vmat.set_shader_parameter("strength", 0.55)
		vmat.set_shader_parameter("tint", Color(0.02, 0.01, 0.03, 1.0))
		vig.material = vmat
	else:
		vig.color = Color(0, 0, 0, 0)
	add_child(vig)

	_azlan_halo = TextureRect.new()
	_azlan_halo.texture = LightUtil.radial_texture()
	_azlan_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_azlan_halo.modulate = Color(1.0, 0.52, 0.2, 0.45)
	_azlan_halo.material = EnvUtil.additive_material()
	_azlan_halo.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_azlan_halo.offset_left = -560
	_azlan_halo.offset_right = -20
	_azlan_halo.offset_top = -320
	_azlan_halo.offset_bottom = 320
	add_child(_azlan_halo)

	var fx_anchor := Control.new()
	fx_anchor.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	fx_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_anchor)
	var embers := EnvUtil.make_embers(Color(1.0, 0.78, 0.35, 0.85), Color(1.0, 0.32, 0.1, 0.0), 28, Vector2(260, 140), 48.0, 2.4)
	embers.position = Vector2(-300, 180)
	fx_anchor.add_child(embers)
	PixelFX.spawn(fx_anchor, "torch", Vector2(-505, 190), {"loop": true, "scale": Vector2(0.85, 0.85), "modulate": Color(1.3, 1.1, 0.9), "z_index": 1})
	PixelFX.spawn(fx_anchor, "torch", Vector2(-75, 190), {"loop": true, "scale": Vector2(0.85, 0.85), "modulate": Color(1.3, 1.1, 0.9), "z_index": 1})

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
	_azlan_base_y = _azlan.offset_top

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
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 8)
	_main_box.add_child(slot_row)
	_slot_buttons.clear()
	for si in range(1, SaveManager.MAX_SLOTS + 1):
		var sb := UIKit.button("Slot %d" % si, 15, 101)
		sb.pressed.connect(_on_select_slot.bind(si))
		slot_row.add_child(sb)
		_slot_buttons.append(sb)
	_slot_summary_label = UIKit.label("", 13, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2)
	_main_box.add_child(_slot_summary_label)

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

	_stats_label = UIKit.label("", 15, UIKit.C_MUTED)
	left.add_child(_stats_label)
	_refresh_slot_ui()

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
	# Entrada do menu: título e botões surgem em sequência, Azlan acende depois
	UIKit.stagger_in(left, 0.08, 0.15)
	_azlan.modulate.a = 0.0
	var tw: Tween = _azlan.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_azlan, "modulate:a", 1.0, 0.6)


func _process(delta: float) -> void:
	_t += delta
	var bob: float = sin(_t * 1.8) * 6.0
	_azlan.offset_top = _azlan_base_y + bob
	_azlan.offset_bottom = _azlan_base_y + 580.0 + bob
	if _azlan_halo != null:
		_azlan_halo.modulate.a = 0.38 + 0.1 * sin(_t * 2.4)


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

	var controls_box := VBoxContainer.new()
	controls_box.add_theme_constant_override("separation", 8)
	controls_box.add_child(UIKit.label("Controles", 18, UIKit.C_GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	controls_box.add_child(scroll)
	var rebind_box := VBoxContainer.new()
	rebind_box.add_theme_constant_override("separation", 6)
	scroll.add_child(rebind_box)
	OptionsBuilder.add_rebind_controls(rebind_box)
	controls_box.add_child(UIKit.label("Trocar arma (roda do mouse) · Recuo -35% · Plasma", 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0))
	hb.add_child(controls_box)
	var b_close := UIKit.button("Voltar", 18, 200)
	b_close.pressed.connect(_close_options)
	_sub_box.add_child(b_close)
	_sub_panel.visible = true
	_main_box.visible = false
	_sub_panel.pivot_offset = _sub_panel.size * 0.5
	_sub_panel.modulate.a = 0.0
	var tw: Tween = _sub_panel.create_tween()
	tw.tween_property(_sub_panel, "modulate:a", 1.0, 0.16)
	b_close.grab_focus.call_deferred()


func _on_reset(b: Button) -> void:
	if not _confirm_reset:
		_confirm_reset = true
		b.text = "Confirmar: apagar tudo?"
		return
	SaveManager.reset_progress()
	_refresh_slot_ui()
	b.text = "Progresso apagado"
	b.disabled = true


func _on_select_slot(slot: int) -> void:
	AudioManager.play("ui_click", 0.75, 0.0)
	SaveManager.select_slot(slot)
	AudioManager.refresh_music_volume()
	if GameManager.has_method("apply_saved_keybindings"):
		GameManager.apply_saved_keybindings()
	_refresh_slot_ui()


func _refresh_slot_ui() -> void:
	var active: int = SaveManager.active_slot
	for i in range(_slot_buttons.size()):
		var s_idx: int = i + 1
		var b: Button = _slot_buttons[i]
		var sum: Dictionary = SaveManager.get_slot_summary(s_idx)
		var is_act: bool = s_idx == active
		b.text = ("★ Slot %d" % s_idx) if is_act else ("Slot %d" % s_idx)
		b.disabled = is_act
		b.modulate = Color(1.15, 1.05, 0.75) if is_act else (Color(0.95, 0.95, 0.95) if bool(sum["exists"]) else Color(0.7, 0.72, 0.76))
	var cur: Dictionary = SaveManager.get_slot_summary(active)
	var h_id: String = String(SaveManager.data.get("selected_hero", "azlan"))
	var h_name: String = "Lyra" if h_id == "mage" else ("Kael" if h_id == "rogue" else ("Aldric" if h_id == "paladin" else ("Elara" if h_id == "cleric" else "Azlan")))
	var h_tex: String = "mage" if h_id == "mage" else ("rogue" if h_id == "rogue" else ("paladin" if h_id == "paladin" else ("cleric" if h_id == "cleric" else "azlan")))
	if _azlan != null:
		_azlan.texture = load("res://assets/sprites/game2d/%s.png" % h_tex)
	if _slot_summary_label != null:
		if not bool(cur["exists"]) and int(cur["runs"]) == 0:
			_slot_summary_label.text = "Slot %d · %s · Novo jogo" % [active, h_name]
		else:
			_slot_summary_label.text = "Slot %d · %s · Forja Nv %d · Altar Nv %d · %d ouro · %d lore" % [
				active, h_name, int(cur["forge_level"]), int(cur["altar_level"]), int(cur["gold"]), int(cur["lore_count"]),
			]
	if _stats_label != null:
		_stats_label.text = "Runs: %d  ·  Vitórias: %d  ·  Melhor tempo: %s" % [
			SaveManager.get_value("runs"), SaveManager.get_value("wins"), UIKit.format_time(float(SaveManager.data.get("best_time", 0.0))),
		]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _sub_panel.visible:
		_close_options()


func _close_options() -> void:
	_sub_panel.visible = false
	_main_box.visible = true

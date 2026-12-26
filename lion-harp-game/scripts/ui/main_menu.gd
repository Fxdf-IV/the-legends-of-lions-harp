# scripts/ui/main_menu.gd
# Menu principal HD-2D: diorama ancorado da cripta/taverna, cartão de progresso,
# entrada na taverna, run rápida de teste e modal centralizado de opções em abas.
extends Control

const VERSION: String = "Demo HD-2D 1.8.1"
const HERO_ORDER: Array[String] = ["azlan", "mage", "rogue", "paladin", "cleric"]
const HERO_KIT_SUMMARY: Dictionary = {
	"azlan": "FOR / DEX · Espada, Machado e Lança · Forma Bestial",
	"mage": "INT / WIS · 8 Magias Arcanas · Surto Selvagem",
	"rogue": "DEX / FOR · Adagas, Facas e Besta Leve · Passo de Sombra",
	"paladin": "FOR / CON · Maça, Martelo e Lança · Santuário",
	"cleric": "WIS / CHA · Chama Sagrada e Maça · Intervenção",
}

var _main_box: VBoxContainer
var _sub_layer: Control
var _sub_panel: PanelContainer
var _sub_box: VBoxContainer
var _confirm_reset: bool = false
var _options_tab: String = "general"
var _t: float = 0.0
var _azlan: TextureRect
var _azlan_mat: ShaderMaterial
var _azlan_halo: TextureRect
var _b_play: Button
var _b_opt: Button
var _progress_label: Label
var _stats_label: Label
var _profile_portrait: TextureRect
var _chips_row: HBoxContainer
var _hero_name_lbl: Label
var _btn_prev_hero: Button
var _btn_next_hero: Button
var _stage_hero_title: Label
var _stage_hero_kit: Label
var _stage_embers: CPUParticles2D
var _hero_tw: Tween


func _ready() -> void:
	get_tree().paused = false
	GameManager.state = GameManager.GameState.MENU
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_menu")
	EnvUtil.add_world_environment(self, 0.12, 0.62, 1.18)

	_build_backdrop()

	# Layout principal em 2 colunas dentro de MarginContainer para escalar limpo de 720p a 1080p+
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 76)
	margin.add_theme_constant_override("margin_right", 68)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 46)
	add_child(margin)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 36)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(layout)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_theme_constant_override("separation", 10)
	layout.add_child(left)

	_build_header(left)
	_build_profile_card(left)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 9)
	left.add_child(_main_box)

	_b_play = UIKit.primary_button("Entrar na Taverna", 22, 356)
	_b_play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_b_play.pressed.connect(func(): GameManager.goto_tavern())
	_main_box.add_child(_b_play)

	var b_quick := UIKit.button("Run rápida (direto à dungeon)", 17, 356)
	b_quick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b_quick.pressed.connect(func(): GameManager.goto_dungeon())
	_main_box.add_child(b_quick)

	_b_opt = UIKit.button("Opções e Controles", 18, 356)
	_b_opt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_b_opt.pressed.connect(_show_options)
	_main_box.add_child(_b_opt)

	var b_quit := UIKit.button("Sair", 18, 356)
	b_quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b_quit.pressed.connect(func(): get_tree().quit())
	_main_box.add_child(b_quit)

	_build_hero_stage(layout)
	_build_footer()
	_build_options_modal()
	_refresh_progress_ui()

	UIKit.safe_focus(_b_play)
	UIKit.stagger_in(left, 0.06, 0.10)
	_azlan.modulate.a = 0.0
	_hero_tw = _azlan.create_tween()
	_hero_tw.tween_interval(0.24)
	_hero_tw.tween_property(_azlan, "modulate:a", 1.0, 0.55)


func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.032, 0.043, 0.052)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/textures/PNG/floor_stone_pattern.png")
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	floor_tex.modulate = Color(0.18, 0.21, 0.26, 0.85)
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(floor_tex)

	var fog_layer := Ambience.add_ground_fog(self, Rect2(0, 0, 2560, 1440), Color(0.26, 0.40, 0.54), 0.14)
	fog_layer.z_index = 0
	Ambience.add_light_shaft(self, Vector2(900, -40), 780.0, 140.0, 180.0, 380.0, Color(0.95, 0.82, 0.58), 0.12, 0.4, 0)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vshader: Shader = load("res://assets/shaders/ambient_vignette.gdshader")
	if vshader != null:
		var vmat := ShaderMaterial.new()
		vmat.shader = vshader
		vmat.set_shader_parameter("strength", 0.58)
		vmat.set_shader_parameter("tint", Color(0.02, 0.015, 0.03, 1.0))
		vig.material = vmat
	else:
		vig.color = Color(0, 0, 0, 0)
	add_child(vig)


func _build_header(left: VBoxContainer) -> void:
	var eyebrow := UIKit.label("THE LEGENDS OF", 16, Color(UIKit.C_GOLD.r, UIKit.C_GOLD.g, UIKit.C_GOLD.b, 0.82), HORIZONTAL_ALIGNMENT_LEFT, 4)
	eyebrow.add_theme_font_override("font", UIKit.title_font())
	left.add_child(eyebrow)

	var title := UIKit.label("LION'S HARP", 64, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 10)
	title.add_theme_font_override("font", UIKit.title_font())
	left.add_child(title)

	var div := UIKit.divider(UIKit.C_GOLD, 0.65, 2)
	div.custom_minimum_size = Vector2(356, 4)
	div.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(div)

	var sub := UIKit.label("Entre na taverna, forje sua lâmina e sobreviva à cripta.", 16, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 3)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(460, 0)
	left.add_child(sub)


func _build_profile_card(left: VBoxContainer) -> void:
	var card := UIKit.panel(Color(0.08, 0.12, 0.13, 0.92))
	card.custom_minimum_size = Vector2(430, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(54, 54)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_frame.add_theme_stylebox_override("panel", UIKit.tex_box("panel_gold", 10, 4, 4))
	hb.add_child(p_frame)

	_profile_portrait = TextureRect.new()
	_profile_portrait.texture = UIKit.ui_tex("azlan_portrait.png")
	_profile_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_profile_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_profile_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.add_child(_profile_portrait)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	_hero_name_lbl = UIKit.label("Azlan · Guardião da Harpa", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 3)
	_hero_name_lbl.add_theme_font_override("font", UIKit.body_font(true))
	vb.add_child(_hero_name_lbl)

	_progress_label = UIKit.label("", 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2)
	vb.add_child(_progress_label)

	_chips_row = HBoxContainer.new()
	_chips_row.add_theme_constant_override("separation", 6)
	vb.add_child(_chips_row)

	_stats_label = UIKit.label("", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2)
	vb.add_child(_stats_label)


func _build_hero_stage(layout: HBoxContainer) -> void:
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(460, 500)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	layout.add_child(stage)

	# Brasão discreto atrás do herói para ancorar o tema da taverna/cripta
	var sign_path := "res://assets/sprites/game2d/harp_sign.png"
	if ResourceLoader.exists(sign_path):
		var crest := TextureRect.new()
		crest.texture = load(sign_path)
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		crest.modulate = Color(0.85, 0.80, 0.72, 0.36)
		crest.position = Vector2(182, 16)
		crest.size = Vector2(96, 96)
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(crest)

	# Halo quente das chamas atrás do herói
	_azlan_halo = TextureRect.new()
	_azlan_halo.texture = LightUtil.radial_texture()
	_azlan_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_azlan_halo.modulate = Color(1.0, 0.56, 0.22, 0.44)
	_azlan_halo.material = EnvUtil.additive_material()
	_azlan_halo.position = Vector2(20, 48)
	_azlan_halo.size = Vector2(420, 420)
	_azlan_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_azlan_halo)

	# Base de pedra e sombra de contato sob os pés do herói (sem sprite flutuando no ar)
	var dais := TextureRect.new()
	dais.texture = LightUtil.radial_texture()
	dais.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dais.modulate = Color(0.03, 0.04, 0.05, 0.85)
	dais.position = Vector2(80, 382)
	dais.size = Vector2(300, 74)
	dais.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dais)

	_stage_embers = EnvUtil.make_embers(Color(1.0, 0.78, 0.35, 0.85), Color(1.0, 0.32, 0.1, 0.0), 26, Vector2(240, 120), 46.0, 2.2)
	_stage_embers.position = Vector2(230, 370)
	stage.add_child(_stage_embers)

	# Dois braseiros reais com chamas apoiadas dentro da bacia
	var brazier_tex: Texture2D = load("res://assets/sprites/game2d/brazier.png")
	for bx in [66.0, 394.0]:
		if brazier_tex != null:
			var b_sp := TextureRect.new()
			b_sp.texture = brazier_tex
			b_sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			b_sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b_sp.position = Vector2(bx - 30.0, 344.0)
			b_sp.size = Vector2(60, 66)
			b_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(b_sp)
		PixelFX.spawn(stage, "brazier", Vector2(bx, 348.0), {"loop": true, "scale": Vector2(0.75, 0.75), "modulate": Color(1.3, 1.1, 0.9), "z_index": 1})

	_azlan = TextureRect.new()
	_azlan.texture = load("res://assets/sprites/game2d/azlan.png")
	_azlan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_azlan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_azlan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_azlan.position = Vector2(90, 92)
	_azlan.size = Vector2(280, 326)
	_azlan.pivot_offset = Vector2(140, 318)
	_azlan.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var e_shader: Shader = load("res://assets/shaders/entity_fx.gdshader")
	if e_shader != null:
		_azlan_mat = ShaderMaterial.new()
		_azlan_mat.shader = e_shader
		_azlan_mat.set_shader_parameter("outline_width", 1.1)
		_azlan_mat.set_shader_parameter("outline_color", Color(0.05, 0.04, 0.05, 0.92))
		_azlan_mat.set_shader_parameter("rim_color", Color(1.0, 0.62, 0.24, 0.42))
		_azlan_mat.set_shader_parameter("sway_amount", 0.0022)
		_azlan.material = _azlan_mat
	stage.add_child(_azlan)

	_btn_prev_hero = UIKit.button("◀", 20, 48)
	_btn_prev_hero.custom_minimum_size = Vector2(48, 48)
	_btn_prev_hero.size = Vector2(48, 48)
	_btn_prev_hero.position = Vector2(10, 214)
	_btn_prev_hero.focus_mode = Control.FOCUS_NONE
	_btn_prev_hero.tooltip_text = "Herói anterior (A / ◀)"
	_btn_prev_hero.pressed.connect(func(): cycle_hero(-1, false))
	stage.add_child(_btn_prev_hero)

	_btn_next_hero = UIKit.button("▶", 20, 48)
	_btn_next_hero.custom_minimum_size = Vector2(48, 48)
	_btn_next_hero.size = Vector2(48, 48)
	_btn_next_hero.position = Vector2(402, 214)
	_btn_next_hero.focus_mode = Control.FOCUS_NONE
	_btn_next_hero.tooltip_text = "Próximo herói (D / ▶)"
	_btn_next_hero.pressed.connect(func(): cycle_hero(1, false))
	stage.add_child(_btn_next_hero)

	var plaque := PanelContainer.new()
	plaque.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.06, 0.09, 0.10, 0.92), Color(UIKit.C_GOLD.r, UIKit.C_GOLD.g, UIKit.C_GOLD.b, 0.58), 12, 6))
	plaque.custom_minimum_size = Vector2(392, 54)
	plaque.position = Vector2(34, 436)
	plaque.size = Vector2(392, 54)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(plaque)

	var p_vb := VBoxContainer.new()
	p_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vb.add_theme_constant_override("separation", 2)
	p_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(p_vb)

	_stage_hero_title = UIKit.label("", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 3)
	_stage_hero_title.add_theme_font_override("font", UIKit.title_font())
	_stage_hero_title.custom_minimum_size = Vector2(364, 0)
	_stage_hero_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage_hero_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_vb.add_child(_stage_hero_title)

	_stage_hero_kit = UIKit.label("", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_stage_hero_kit.custom_minimum_size = Vector2(364, 0)
	_stage_hero_kit.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stage_hero_kit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_vb.add_child(_stage_hero_kit)


func _build_footer() -> void:
	var nav_hint := HBoxContainer.new()
	nav_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	nav_hint.offset_left = 24
	nav_hint.offset_top = -38
	nav_hint.offset_right = 780
	nav_hint.offset_bottom = -12
	nav_hint.add_theme_constant_override("separation", 8)
	nav_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nav_hint)
	nav_hint.add_child(UIKit.keycap("W/S · Setas", 11))
	nav_hint.add_child(UIKit.label("Navegar", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	nav_hint.add_child(UIKit.keycap("A/D · ◀/▶", 11))
	nav_hint.add_child(UIKit.label("Herói", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	nav_hint.add_child(UIKit.keycap("Enter", 11))
	nav_hint.add_child(UIKit.label("Confirmar", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	nav_hint.add_child(UIKit.keycap("F11", 11))
	nav_hint.add_child(UIKit.label("Tela cheia", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))

	var ver := UIKit.label(VERSION + " · Godot 4.6", 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 2)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_left = -360
	ver.offset_top = -34
	ver.offset_right = -24
	ver.offset_bottom = -12
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)


func _build_options_modal() -> void:
	_sub_layer = Control.new()
	_sub_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sub_layer.visible = false
	add_child(_sub_layer)
	_sub_layer.add_child(UIKit.dim_rect(0.72))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sub_layer.add_child(center)

	_sub_panel = UIKit.panel()
	_sub_panel.custom_minimum_size = Vector2(580, 0)
	center.add_child(_sub_panel)

	_sub_box = VBoxContainer.new()
	_sub_box.add_theme_constant_override("separation", 10)
	_sub_panel.add_child(_sub_box)


func _process(delta: float) -> void:
	_t += delta
	if _azlan_mat != null:
		_azlan_mat.set_shader_parameter("sway_phase", _t * 2.2)
	if _azlan != null:
		var breath: float = 1.0 + 0.012 * sin(_t * 2.2)
		_azlan.scale = Vector2(1.0 / sqrt(breath), breath)
	if _azlan_halo != null:
		_azlan_halo.modulate.a = 0.38 + 0.09 * sin(_t * 2.6)


func _show_options() -> void:
	_confirm_reset = false
	_rebuild_options()
	_sub_layer.visible = true
	_sub_panel.visible = true
	UIKit.pop_in(_sub_panel, 0.96)


func _rebuild_options() -> void:
	for c in _sub_box.get_children():
		_sub_box.remove_child(c)
		c.queue_free()

	_sub_box.add_child(UIKit.label("Opções e Controles", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	_sub_box.add_child(tabs)

	var b_gen := UIKit.button("Geral · Áudio e Vídeo", 15, 220)
	b_gen.disabled = (_options_tab == "general")
	b_gen.pressed.connect(func():
		_options_tab = "general"
		_rebuild_options()
	)
	tabs.add_child(b_gen)

	var b_ctrl := UIKit.button("Controles · Teclas", 15, 220)
	b_ctrl.disabled = (_options_tab == "controls")
	b_ctrl.pressed.connect(func():
		_options_tab = "controls"
		_rebuild_options()
	)
	tabs.add_child(b_ctrl)

	_sub_box.add_child(UIKit.divider())

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(540, 380)
	_sub_box.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)

	if _options_tab == "general":
		OptionsBuilder.add_options(body)
		body.add_child(UIKit.divider(UIKit.C_RED, 0.35))
		var reset_row := HBoxContainer.new()
		reset_row.add_theme_constant_override("separation", 10)
		var r_lbl := UIKit.label("Zona de risco: reinicia o progresso salvo.", 13, UIKit.C_MUTED)
		r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reset_row.add_child(r_lbl)
		var b_reset := UIKit.danger_button("Apagar progresso", 14, 190)
		b_reset.pressed.connect(_on_reset.bind(b_reset))
		reset_row.add_child(b_reset)
		body.add_child(reset_row)
	else:
		OptionsBuilder.add_rebind_controls(body)
		var tip := UIKit.label("Dica: Roda do mouse ou 1/2/3 trocam de arma · Trocar garante Crítico · F8 abre Balanceamento.", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(tip)

	_sub_box.add_child(UIKit.divider())

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_sub_box.add_child(footer)
	var b_close := UIKit.button("Voltar  [Esc]", 17, 220)
	b_close.pressed.connect(_close_options)
	footer.add_child(b_close)

	UIKit.fit_modal_scroll.call_deferred(scroll, body, 390.0)
	UIKit.safe_focus(b_close)


func _on_reset(b: Button) -> void:
	if not _confirm_reset:
		_confirm_reset = true
		b.text = "Confirmar: apagar tudo?"
		return
	SaveManager.reset_progress()
	_refresh_progress_ui()
	b.text = "Progresso apagado"
	b.disabled = true


func _available_heroes() -> Array[String]:
	var list: Array[String] = []
	for hid in HERO_ORDER:
		if RunData.is_hero_playable(hid):
			list.append(hid)
	if list.is_empty():
		list.append("azlan")
	return list


func select_hero(hero_id: String, animate: bool = true) -> void:
	if not RunData.is_hero_playable(hero_id):
		return
	SaveManager.data["selected_hero"] = hero_id
	SaveManager.save_game()
	_refresh_progress_ui()
	if animate and _azlan != null:
		if _hero_tw != null and _hero_tw.is_valid():
			_hero_tw.kill()
		_azlan.modulate.a = 0.35
		_hero_tw = _azlan.create_tween()
		_hero_tw.tween_property(_azlan, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func cycle_hero(step: int, play_sfx: bool = false) -> void:
	var list: Array[String] = _available_heroes()
	if list.size() <= 1:
		return
	var cur: String = RunData.resolve_selected_hero()
	var idx: int = maxi(0, list.find(cur))
	var next_idx: int = posmod(idx + step, list.size())
	if play_sfx:
		AudioManager.play("ui_click", 0.6, 0.0)
	select_hero(list[next_idx], true)


func _refresh_progress_ui() -> void:
	var cur: Dictionary = SaveManager.get_slot_summary(1)
	var h_id: String = RunData.resolve_selected_hero()
	var h_meta: Dictionary = RunData.get_hero_meta(h_id)
	var h_name: String = String(h_meta.get("name", "Azlan"))
	var h_title: String = String(h_meta.get("title", "Leonino Fighter"))
	var list: Array[String] = _available_heroes()
	var idx: int = maxi(0, list.find(h_id))
	var can_switch: bool = list.size() > 1
	if _btn_prev_hero != null:
		_btn_prev_hero.visible = can_switch
	if _btn_next_hero != null:
		_btn_next_hero.visible = can_switch
	if _azlan != null:
		var hero_sprite_name: String = "edwin" if h_id == "mage" else ("konan" if h_id == "rogue" else h_id)
		var h_tex: Texture2D = load("res://assets/sprites/game2d/%s.png" % hero_sprite_name)
		_azlan.texture = h_tex
		var target_h: float = 326.0
		if h_tex != null:
			target_h = clampf(roundf((float(h_tex.get_height()) / 198.0) * 326.0), 220.0, 336.0)
		_azlan.position = Vector2(90.0, 418.0 - target_h)
		_azlan.size = Vector2(280.0, target_h)
		_azlan.pivot_offset = Vector2(140.0, target_h - 8.0)
	var is_mage: bool = (h_id == "mage")
	if _azlan_halo != null:
		var h_rgb := Color(0.61, 0.43, 1.0) if is_mage else (Color(0.62, 0.68, 0.82) if h_id == "rogue" else Color(1.0, 0.56, 0.22))
		_azlan_halo.modulate = Color(h_rgb.r, h_rgb.g, h_rgb.b, _azlan_halo.modulate.a)
	if _azlan_mat != null:
		_azlan_mat.set_shader_parameter("rim_color", Color(0.78, 0.65, 1.0, 0.44) if is_mage else (Color(0.80, 0.84, 0.92, 0.42) if h_id == "rogue" else Color(1.0, 0.62, 0.24, 0.42)))
	if _stage_embers != null and _stage_embers.color_ramp != null:
		var ramp: Gradient = _stage_embers.color_ramp
		var c_a := Color(0.78, 0.65, 1.0, 0.85) if is_mage else (Color(0.80, 0.84, 0.90, 0.70) if h_id == "rogue" else Color(1.0, 0.78, 0.35, 0.85))
		var c_b := Color(0.43, 0.27, 0.72, 0.85) if is_mage else (Color(0.64, 0.22, 0.27, 0.80) if h_id == "rogue" else Color(1.0, 0.32, 0.10, 0.85))
		if ramp.get_point_count() >= 4:
			ramp.set_color(0, Color(c_a.r, c_a.g, c_a.b, 0.0))
			ramp.set_color(1, c_a)
			ramp.set_color(2, c_b)
			ramp.set_color(3, Color(c_b.r, c_b.g, c_b.b, 0.0))
	if _profile_portrait != null:
		var p_file: String = String(h_meta.get("portrait", ""))
		var p_tex: Texture2D = UIKit.ui_tex("azlan_portrait.png") if h_id == "azlan" else UIKit.ui_tex(p_file)
		if p_tex == null and p_file != "":
			var sp_path := "res://assets/sprites/game2d/" + p_file
			if ResourceLoader.exists(sp_path):
				p_tex = load(sp_path)
		if p_tex != null:
			_profile_portrait.texture = p_tex
	if _hero_name_lbl != null:
		_hero_name_lbl.text = "%s · %s" % [h_name, h_title]
	if _stage_hero_title != null:
		_stage_hero_title.text = ("%s · %s  (%d/%d)" % [h_name, h_title, idx + 1, list.size()]) if can_switch else ("%s · %s" % [h_name, h_title])
	if _stage_hero_kit != null:
		_stage_hero_kit.text = String(HERO_KIT_SUMMARY.get(h_id, ""))

	var has_save: bool = bool(cur["exists"]) or int(cur["runs"]) > 0
	if _progress_label != null:
		if not has_save:
			_progress_label.text = "Novo jogo — entre na Taverna para sua primeira incursão."
		else:
			_progress_label.text = "Taverna Nv %d · Forja Nv %d · Altar Nv %d · Lore %d" % [
				SaveManager.get_tavern_level(), int(cur["forge_level"]), int(cur["altar_level"]), int(cur["lore_count"]),
			]
	if _chips_row != null:
		for c in _chips_row.get_children():
			c.queue_free()
		_chips_row.add_child(UIKit.stat_chip("gold", "%d Ouro" % int(cur["gold"]), UIKit.C_GOLD, 14))
		_chips_row.add_child(UIKit.stat_chip("star", "%d Runs" % int(SaveManager.get_value("runs")), UIKit.C_TEXT, 14))
		_chips_row.add_child(UIKit.stat_chip("trophy", "%d Vitórias" % int(SaveManager.get_value("wins")), UIKit.C_TEXT, 14))
	if _stats_label != null:
		var best_t: float = float(SaveManager.data.get("best_time", 0.0))
		_stats_label.text = "Melhor sobrevivência: %s" % (UIKit.format_time(best_t) if best_t > 0.0 else "—")


func _unhandled_input(event: InputEvent) -> void:
	if _sub_layer != null and _sub_layer.visible:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close_options()
		return
	if (event.is_action_pressed("ui_left") or event.is_action_pressed("move_left")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		cycle_hero(-1, true)
	elif (event.is_action_pressed("ui_right") or event.is_action_pressed("move_right")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		cycle_hero(1, true)


func _close_options() -> void:
	if _sub_layer != null:
		_sub_layer.visible = false
	if _sub_panel != null:
		_sub_panel.visible = false
	if _b_opt != null and is_instance_valid(_b_opt):
		UIKit.safe_focus(_b_opt)
	elif _b_play != null and is_instance_valid(_b_play):
		UIKit.safe_focus(_b_play)

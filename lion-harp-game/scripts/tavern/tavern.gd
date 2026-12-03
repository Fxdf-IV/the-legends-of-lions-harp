# scripts/tavern/tavern.gd
# Taverna Lion's Harp: cômodo navegável com Forja, Altar e porta para a dungeon.
# Compras persistem (SaveManager) e mudam o ambiente: fogo da forja e brilho do altar.
extends Node2D

const ROOM: Rect2 = Rect2(0, 0, 1600, 960)
const WALL_H: float = 150.0

const STATIONS: Dictionary = {
	"forge": {
		"title": "Forja do Ferreiro",
		"desc": "Afie o arsenal de Azlan. Cada nível concede +10% de dano a todas as armas nas próximas runs.",
		"effect": "+10%% de dano (total: +%d%%)",
	},
	"altar": {
		"title": "Altar de Progressão",
		"desc": "Ofereça a experiência das batalhas. Cada nível concede +15 de HP máximo permanente.",
		"effect": "+15 HP máximo (total: +%d)",
	},
}

var world: Node2D
var hero: HeroAzlan
var _forge: Interactable
var _altar: Interactable
var _forge_light: PointLight2D
var _altar_light: PointLight2D
var _forge_fx: AnimatedSprite2D
var _forge_embers: CPUParticles2D
var _altar_embers: CPUParticles2D
var _res_label: Label
var _prog_label: Label
var _hint_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _panel_layer: CanvasLayer
var _panel_box: VBoxContainer
var _menu_layer: CanvasLayer
var _open_station: String = ""
var _flicker: float = 0.0


func _ready() -> void:
	get_tree().paused = false
	RunData.setup_tavern_practice()
	_build_room()
	_build_ui()
	_refresh_visuals()
	AudioManager.play_music("music_tavern")
	if SaveManager.get_value("runs") == 0:
		_show_hint("Bem-vindo à Lion's Harp, Azlan. Teste combos no Boneco de Treino ou use a porta ao norte.")
	else:
		_show_hint("De volta à taverna. Gaste ouro/sucata/XP, ou treine combos e trocas [1/2/3] no Boneco.")


func _build_room() -> void:
	EnvUtil.add_world_environment(self, 0.12, 0.62, 1.18)
	EnvUtil.add_atmospheric_vignette(self, 0.30, Color(0.04, 0.02, 0.01))

	var cm := CanvasModulate.new()
	cm.color = Color(0.50, 0.44, 0.40)
	add_child(cm)
	var wood: Texture2D = MapBuilder.tex("floor_wood_planks")
	MapBuilder.tiled_lit(self, wood, ROOM, Color(0.92, 0.84, 0.76), -20, 2.4)
	# Tábuas envelhecidas esparsas para quebrar a repetição do piso
	var dmg_wood: Texture2D = MapBuilder.tex("floor_wood_planks_damaged")
	for p in [Vector2(192, 320), Vector2(448, 704), Vector2(704, 256), Vector2(1024, 384), Vector2(1216, 704), Vector2(640, 832)]:
		MapBuilder.tiled_lit(self, dmg_wood, Rect2(p, Vector2(128, 64)), Color(0.84, 0.76, 0.68), -19, 2.5)

	# Parede norte com enxaimel variado e viga de rodapé
	MapBuilder.tiled_lit(self, MapBuilder.tex("wall_timber_structure"), Rect2(0, 0, ROOM.size.x, WALL_H), Color(0.95, 0.88, 0.8), -18, 2.8)
	var wall_cross: Texture2D = MapBuilder.tex("wall_timber_structure_cross")
	var wall_diag: Texture2D = MapBuilder.tex("wall_timber_structure_diagonal")
	for x in [128, 384, 640, 960, 1216, 1408]:
		var wt: Texture2D = wall_cross if (int(x / 128) % 2 == 0) else wall_diag
		MapBuilder.tiled_lit(self, wt, Rect2(x, 12, 128, WALL_H - 24), Color(0.94, 0.86, 0.78), -17, 2.8)
	MapBuilder.tiled_lit(self, MapBuilder.tex("wall_wood_trimsheet"), Rect2(48, WALL_H - 18, ROOM.size.x - 96, 18), Color(0.65, 0.52, 0.42), -16, 2.2)

	var dark := Color(0.35, 0.25, 0.2)
	var trim: Texture2D = MapBuilder.tex("floor_wood_planks_wide")
	MapBuilder.tiled_lit(self, trim, Rect2(0, 0, 48, ROOM.size.y), dark, -17, 2.2)
	MapBuilder.tiled_lit(self, trim, Rect2(ROOM.size.x - 48, 0, 48, ROOM.size.y), dark, -17, 2.2)
	MapBuilder.tiled_lit(self, trim, Rect2(0, ROOM.size.y - 48, ROOM.size.x, 48), dark, -17, 2.2)
	MapBuilder.solid_rect(self, Rect2(0, 0, ROOM.size.x, WALL_H - 20))
	MapBuilder.solid_rect(self, Rect2(0, 0, 48, ROOM.size.y))
	MapBuilder.solid_rect(self, Rect2(ROOM.size.x - 48, 0, 48, ROOM.size.y))
	MapBuilder.solid_rect(self, Rect2(0, ROOM.size.y - 48, ROOM.size.x, 48))

	# Sombra de contato da parede norte
	var north_ao := ColorRect.new()
	north_ao.position = Vector2(48, WALL_H)
	north_ao.size = Vector2(ROOM.size.x - 96, 18)
	north_ao.color = Color(0.0, 0.0, 0.0, 0.35)
	north_ao.z_index = -18
	add_child(north_ao)

	# Base de pedra da Forja (Oeste) e Dáis sagrado do Altar (Leste)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(170, 355, 340, 230), Color(0.55, 0.50, 0.46), -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_pattern"), Rect2(182, 367, 316, 206), Color(0.84, 0.78, 0.72), -18, 2.8)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(1150, 355, 300, 230), Color(0.45, 0.52, 0.62), -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_tiles_blue_large"), Rect2(1162, 367, 276, 206), Color(0.75, 0.85, 0.98), -18, 2.8)

	# Passadeira até a porta da dungeon + tapete central ornamentado
	# Tapetes tecidos em pixel art (borda dourada, losangos e franjas) no lugar de retângulos lisos
	for rug_def in [["rug_runner", Vector2(744, WALL_H), -19], ["rug_main", Vector2(548, 528), -18]]:
		var rug := Sprite2D.new()
		rug.texture = MapBuilder.sprite_tex(rug_def[0])
		rug.centered = false
		rug.position = rug_def[1]
		rug.scale = Vector2(4.0, 4.0)
		rug.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rug.modulate = Color(0.95, 0.9, 0.88)
		rug.z_index = rug_def[2]
		add_child(rug)
	var rug_shadow := ColorRect.new()
	rug_shadow.position = Vector2(552, 852)
	rug_shadow.size = Vector2(504, 6)
	rug_shadow.color = Color(0, 0, 0, 0.22)
	rug_shadow.z_index = -19
	add_child(rug_shadow)

	# Decoração da parede: brasão da harpa, janelas iluminadas e moldura da porta
	var sign_s := Sprite2D.new()
	sign_s.texture = MapBuilder.sprite_tex("harp_sign")
	sign_s.position = Vector2(610, 72)
	sign_s.z_index = -15
	add_child(sign_s)
	var door_frame := Sprite2D.new()
	door_frame.texture = MapBuilder.tex("door_wood_frame")
	door_frame.position = Vector2(800, WALL_H - 22)
	door_frame.scale = Vector2(1.16, 1.16)
	door_frame.z_index = -15
	add_child(door_frame)
	for x in [200, 1100, 1400]:
		var w := Sprite2D.new()
		w.texture = MapBuilder.tex("window_tall_rounded_lit")
		w.position = Vector2(x, 68)
		w.z_index = -15
		add_child(w)
		var wl: PointLight2D = LightUtil.make_light(Color(1.0, 0.85, 0.55), 0.78, 2.0)
		wl.position = Vector2(x, 115)
		add_child(wl)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	# Balcão da taverna ao fundo (nordeste-oeste)
	MapBuilder.wall_block(world, Rect2(88, 200, 260, 48), trim, MapBuilder.tex("wall_timber"), Color(0.72, 0.58, 0.44), Color(0.84, 0.68, 0.52), 36.0)
	var bar_light: PointLight2D = LightUtil.make_light(Color(1.0, 0.75, 0.42), 0.65, 2.1)
	bar_light.position = Vector2(218, 210)
	add_child(bar_light)

	# Porta para a dungeon (norte)
	var door: Interactable = Interactable.create(world, Vector2(800, WALL_H - 18), MapBuilder.tex("door_wood_window_lit"), "Entrar na Dungeon", 1.1)
	door.interact_radius = 110.0
	door.interacted.connect(_on_door)

	# Poeira dourada acolhedora flutuando pela taverna
	var dust := EnvUtil.make_embers(Color(1.0, 0.85, 0.52, 0.28), Color(1.0, 0.65, 0.25, 0.0), 22, Vector2(620, 320), 10.0, 4.2)
	dust.position = ROOM.get_center()
	dust.gravity = Vector2(3, -2)
	dust.z_index = 9
	add_child(dust)

	# Forja (oeste) e Altar (leste)
	_forge = Interactable.create(world, Vector2(300, 470), MapBuilder.sprite_tex("forge_0"), "Forja do Ferreiro", 1.0, 46.0)
	_forge.interact_radius = 120.0
	_forge.interacted.connect(_open_station_panel.bind("forge"))
	MapBuilder.prop(world, Vector2(420, 500), MapBuilder.sprite_tex("anvil"), 1.0, 26.0)
	_forge_light = LightUtil.make_light(Color(1.0, 0.5, 0.2), 0.45, 3.2, true)
	_forge_light.position = Vector2(0, -40)
	_forge.add_child(_forge_light)
	_forge_fx = PixelFX.spawn(_forge, "brazier", Vector2(0, -18), {"loop": true, "scale": Vector2(0.55, 0.55), "modulate": Color(1.3, 1.1, 0.9), "z_index": 2})
	_forge_embers = EnvUtil.make_embers(Color(1.0, 0.72, 0.28, 0.85), Color(1.0, 0.28, 0.08, 0.0), 14, Vector2(22, 10), 42.0, 1.4)
	_forge_embers.position = Vector2(0, -34)
	_forge.add_child(_forge_embers)

	_altar = Interactable.create(world, Vector2(1300, 470), MapBuilder.sprite_tex("altar_0"), "Altar de Progressão", 1.2, 40.0)
	_altar.interact_radius = 120.0
	_altar.interacted.connect(_open_station_panel.bind("altar"))
	_altar_light = LightUtil.make_light(Color(0.5, 0.82, 1.0), 0.35, 2.8)
	_altar_light.position = Vector2(0, -60)
	_altar.add_child(_altar_light)
	_altar_embers = EnvUtil.make_embers(Color(0.5, 0.9, 1.0, 0.85), Color(0.3, 0.5, 1.0, 0.0), 14, Vector2(24, 14), 32.0, 1.7)
	_altar_embers.position = Vector2(0, -44)
	_altar.add_child(_altar_embers)

	# Mobília
	for p in [Vector2(640, 640), Vector2(960, 700), Vector2(800, 820)]:
		MapBuilder.prop(world, p, MapBuilder.sprite_tex("table"), 1.0, 30.0)
		var tl: PointLight2D = LightUtil.make_light(Color(1.0, 0.75, 0.45), 0.52, 1.8)
		tl.position = p + Vector2(0, -50)
		add_child(tl)
	for p in [Vector2(90, 880), Vector2(140, 900), Vector2(1500, 260), Vector2(1460, 880)]:
		MapBuilder.prop(world, p, MapBuilder.sprite_tex("barrel"), 1.0, 20.0)
	for x in [420, 1180]:
		var torch: Sprite2D = MapBuilder.prop(world, Vector2(x, 126), MapBuilder.sprite_tex("torch"), 1.2)
		PixelFX.spawn(torch, "torch", Vector2(0, -34), {"loop": true, "scale": Vector2(0.5, 0.5), "modulate": Color(1.35, 1.15, 0.95), "z_index": 2})
		var te := EnvUtil.make_embers(Color(1.0, 0.75, 0.3, 0.85), Color(1.0, 0.3, 0.1, 0.0), 8, Vector2(8, 6), 32.0, 1.2)
		te.position = Vector2(0, -34)
		torch.add_child(te)
		var l: PointLight2D = LightUtil.make_light(Color(1.0, 0.65, 0.3), 1.15, 3.0)
		torch.add_child(l)

	_build_ambience()

	# Boneco de Treino (canto sudeste) com base de pedra dedicada
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(1300, 670, 160, 140), Color(0.62, 0.56, 0.48), -18, 2.4)
	var dummy := TrainingDummy.new()
	dummy.position = Vector2(1380, 740)
	world.add_child(dummy)

	hero = HeroAzlan.new()
	hero.combat_enabled = true
	hero.position = Vector2(800, 600)
	world.add_child(hero)
	hero.set_camera_limits(ROOM)
	hero.set_light_enabled(true)
	hero.snap_camera()


func _build_ambience() -> void:
	# Feixes quentes das janelas altas, névoa de fumaça leve e decalques de uso (manchas, palha)
	var wi: int = 0
	for x in [200, 1100, 1400]:
		Ambience.add_light_shaft(self, Vector2(x, 112), 400.0, 120.0 if x < 800 else -110.0, 46.0, 170.0, Color(1.0, 0.8, 0.5), 0.13, wi * 2.3)
		wi += 1
	Ambience.add_ground_fog(self, Rect2(0, WALL_H, ROOM.size.x, ROOM.size.y - WALL_H), Color(1.0, 0.82, 0.6), 0.07)
	var avoid := func(p: Vector2) -> bool:
		for c in [Vector2(300, 470), Vector2(1300, 470), Vector2(800, WALL_H)]:
			if p.distance_to(c) < 130.0:
				return true
		for t in [Vector2(640, 640), Vector2(960, 700), Vector2(800, 820)]:
			if p.distance_to(t) < 60.0:
				return true
		return Rect2(88, 180, 280, 90).has_point(p)
	Ambience.scatter_decals(self, Rect2(60, WALL_H + 30, ROOM.size.x - 120, ROOM.size.y - WALL_H - 90), {"stain": 3, "straw": 4}, {"stain": 2, "straw": 2}, 26, 77, avoid, Color(1.0, 0.95, 0.9, 0.9), -17)
	var web_mod := Color(0.95, 0.88, 0.78, 0.4)
	Ambience.add_cobweb(self, Vector2(0, WALL_H), false, false, web_mod)
	Ambience.add_cobweb(self, Vector2(ROOM.size.x, WALL_H), true, false, web_mod)


func _build_ui() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var top := UIKit.panel(Color(0.08, 0.06, 0.05, 0.85))
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var vb := VBoxContainer.new()
	top.add_child(vb)
	vb.add_child(UIKit.label("Taverna Lion's Harp", 23, UIKit.C_GOLD))
	_res_label = UIKit.label("", 17)
	vb.add_child(_res_label)
	_prog_label = UIKit.label("", 13, UIKit.C_MUTED)
	vb.add_child(_prog_label)
	var help := UIKit.label("WASD andar · [%s] interagir · [Esc] menu" % GameManager.describe_action("interact"), 15, UIKit.C_MUTED)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 18
	help.offset_top = -36
	help.offset_right = 18
	help.offset_bottom = -36
	hud.add_child(help)
	_hint_label = UIKit.label("", 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.offset_left = -450
	_hint_label.offset_right = 450
	_hint_label.offset_top = -78
	_hint_label.offset_bottom = -44
	hud.add_child(_hint_label)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UIKit.pill_box(UIKit.panel_col(0.92), UIKit.C_GOLD, 16, 6))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.offset_left = -210
	_prompt_panel.offset_right = 210
	_prompt_panel.offset_top = 68
	_prompt_panel.offset_bottom = 104
	_prompt_panel.visible = false
	hud.add_child(_prompt_panel)
	_prompt_label = UIKit.label("", 18, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_prompt_panel.add_child(_prompt_label)

	# Painel de estação (modal)
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 20
	add_child(_panel_layer)
	_panel_layer.add_child(UIKit.dim_rect(0.55))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.add_child(center)
	var panel := UIKit.panel()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 12)
	panel.add_child(_panel_box)
	_panel_layer.visible = false

	# Menu da taverna (Esc)
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 30
	add_child(_menu_layer)
	_menu_layer.add_child(UIKit.dim_rect(0.55))
	var c2 := CenterContainer.new()
	c2.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(c2)
	var mp := UIKit.panel()
	c2.add_child(mp)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 12)
	mp.add_child(mvb)
	mvb.add_child(UIKit.label("Taverna", 32, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var b_back := UIKit.button("Continuar")
	b_back.pressed.connect(_close_menu)
	mvb.add_child(b_back)
	OptionsBuilder.add_options(mvb)
	var b_menu := UIKit.button("Menu principal")
	b_menu.pressed.connect(func(): GameManager.goto_menu())
	mvb.add_child(b_menu)
	_menu_layer.visible = false


func _process(delta: float) -> void:
	_flicker += delta
	var forge_lvl: int = SaveManager.get_value("forge_level")
	_forge_light.energy = (0.3 + forge_lvl * 0.45) * (0.9 + 0.1 * sin(_flicker * 11.0))
	var altar_lvl: int = SaveManager.get_value("altar_level")
	_altar_light.energy = (0.2 + altar_lvl * 0.4) * (0.92 + 0.08 * sin(_flicker * 3.0))
	_res_label.text = "◆ Ouro %d   ·   ⚙ Sucata %d   ·   ★ XP %d" % [SaveManager.get_value("gold"), SaveManager.get_value("scrap"), SaveManager.get_value("xp")]
	if _prog_label != null:
		_prog_label.text = "Forja Nv %d (+%d%% dano)  ·  Altar Nv %d (+%d HP)" % [forge_lvl, forge_lvl * 10, altar_lvl, altar_lvl * 15]
	if hero.current_interactable != null and is_instance_valid(hero.current_interactable) and _open_station == "" and not _menu_layer.visible:
		_prompt_label.text = "[%s] %s" % [GameManager.describe_action("interact"), hero.current_interactable.get_prompt()]
		_prompt_panel.visible = true
	else:
		_prompt_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _open_station != "":
			_close_station_panel()
		elif _menu_layer.visible:
			_close_menu()
		else:
			_menu_layer.visible = true
			hero.input_locked = true


func _close_menu() -> void:
	_menu_layer.visible = false
	hero.input_locked = false


func _show_hint(text: String) -> void:
	_hint_label.text = text
	_hint_label.modulate.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_hint_label, "modulate:a", 0.0, 0.8)


func _refresh_visuals() -> void:
	var fl: int = SaveManager.get_value("forge_level")
	var al: int = SaveManager.get_value("altar_level")
	_forge.set_texture(MapBuilder.sprite_tex("forge_%d" % fl))
	_altar.set_texture(MapBuilder.sprite_tex("altar_%d" % al))
	if _forge_fx != null:
		_forge_fx.visible = fl > 0
		var sc: float = 0.42 + fl * 0.14
		_forge_fx.scale = Vector2(sc, sc)
	if _forge_embers != null:
		_forge_embers.emitting = fl > 0
	if _altar_embers != null:
		_altar_embers.emitting = al > 0


# ─── Estações ────────────────────────────────────────────────────────────────
func _open_station_panel(_hero: Node, station: String) -> void:
	_open_station = station
	hero.input_locked = true
	_rebuild_station_panel()
	_panel_layer.visible = true


func _close_station_panel() -> void:
	_open_station = ""
	_panel_layer.visible = false
	hero.input_locked = false


func _rebuild_station_panel() -> void:
	for c in _panel_box.get_children():
		c.queue_free()
	var station: String = _open_station
	var def: Dictionary = STATIONS[station]
	var level: int = SaveManager.get_value(station + "_level")
	_panel_box.add_child(UIKit.label(def["title"], 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var d := UIKit.label(def["desc"], 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(480, 0)
	_panel_box.add_child(d)
	_panel_box.add_child(UIKit.label("Nível atual: %d / %d" % [level, SaveManager.MAX_UPGRADE_LEVEL], 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var total: int = level * (10 if station == "forge" else 15)
	_panel_box.add_child(UIKit.label(String(def["effect"]) % total, 17, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var cost: Dictionary = SaveManager.get_upgrade_cost(station)
	var buy := UIKit.button("", 20, 320)
	if cost.is_empty():
		buy.text = "Nível máximo alcançado"
		buy.disabled = true
	else:
		var parts := PackedStringArray()
		var names: Dictionary = {"gold": "Ouro", "scrap": "Sucata", "xp": "XP"}
		for k in cost.keys():
			parts.append("%d %s" % [int(cost[k]), names.get(k, k)])
		buy.text = "Melhorar (%s)" % ", ".join(parts)
		buy.disabled = not SaveManager.can_afford(cost)
		if buy.disabled:
			_panel_box.add_child(UIKit.label("Recursos insuficientes — volte da dungeon com mais espólio.", 15, UIKit.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	buy.pressed.connect(_on_buy)
	_panel_box.add_child(buy)
	var close := UIKit.button("Fechar [Esc]", 18, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)
	if not buy.disabled:
		buy.grab_focus.call_deferred()


func _on_buy() -> void:
	var station: String = _open_station
	if station == "" or not SaveManager.purchase_upgrade(station):
		return
	AudioManager.play("purchase", 0.9, 0.0)
	_refresh_visuals()
	var node: Interactable = _forge if station == "forge" else _altar
	BurstFX.spawn(world, node.global_position + Vector2(0, -60), Color(1.0, 0.75, 0.3) if station == "forge" else Color(0.5, 0.85, 1.0), 110.0, 24, true, 0.7)
	_rebuild_station_panel()


func _on_door(_h: Node) -> void:
	AudioManager.play("ui_confirm", 0.8, 0.0)
	hero.input_locked = true
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(fade)
	var tw: Tween = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	tw.tween_callback(GameManager.goto_dungeon)

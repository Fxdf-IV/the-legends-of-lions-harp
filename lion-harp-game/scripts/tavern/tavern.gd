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
		"effect": "+10% de dano (total: +%d%%)",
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
var _res_label: Label
var _hint_label: Label
var _prompt_label: Label
var _panel_layer: CanvasLayer
var _panel_box: VBoxContainer
var _menu_layer: CanvasLayer
var _open_station: String = ""
var _flicker: float = 0.0


func _ready() -> void:
	get_tree().paused = false
	_build_room()
	_build_ui()
	_refresh_visuals()
	AudioManager.play_music("music_tavern")
	if SaveManager.get_value("runs") == 0:
		_show_hint("Bem-vindo à Lion's Harp, Azlan. A porta ao norte leva à dungeon.")
	else:
		_show_hint("De volta à taverna. Gaste sucata e ouro na Forja e XP no Altar.")


func _build_room() -> void:
	var cm := CanvasModulate.new()
	cm.color = Color(0.62, 0.55, 0.5)
	add_child(cm)
	var wood: Texture2D = MapBuilder.tex("floor_wood_planks")
	MapBuilder.tiled(self, wood, ROOM, Color(0.9, 0.82, 0.75), -20)
	MapBuilder.tiled(self, MapBuilder.tex("wall_timber_structure"), Rect2(0, 0, ROOM.size.x, WALL_H), Color(0.95, 0.88, 0.8), -18)
	var dark := Color(0.35, 0.25, 0.2)
	var trim: Texture2D = MapBuilder.tex("floor_wood_planks_wide")
	MapBuilder.tiled(self, trim, Rect2(0, 0, 48, ROOM.size.y), dark, -17)
	MapBuilder.tiled(self, trim, Rect2(ROOM.size.x - 48, 0, 48, ROOM.size.y), dark, -17)
	MapBuilder.tiled(self, trim, Rect2(0, ROOM.size.y - 48, ROOM.size.x, 48), dark, -17)
	MapBuilder.solid_rect(self, Rect2(0, 0, ROOM.size.x, WALL_H - 20))
	MapBuilder.solid_rect(self, Rect2(0, 0, 48, ROOM.size.y))
	MapBuilder.solid_rect(self, Rect2(ROOM.size.x - 48, 0, 48, ROOM.size.y))
	MapBuilder.solid_rect(self, Rect2(0, ROOM.size.y - 48, ROOM.size.x, 48))

	# Decoração da parede: brasão da harpa e janelas iluminadas
	var sign_s := Sprite2D.new()
	sign_s.texture = MapBuilder.sprite_tex("harp_sign")
	sign_s.position = Vector2(560, 70)
	sign_s.z_index = -15
	add_child(sign_s)
	for x in [200, 1100, 1400]:
		var w := Sprite2D.new()
		w.texture = MapBuilder.tex("window_square_divided_lit")
		w.position = Vector2(x, 66)
		w.z_index = -15
		add_child(w)
		var wl: PointLight2D = LightUtil.make_light(Color(1.0, 0.85, 0.55), 0.5, 1.6)
		wl.position = Vector2(x, 110)
		add_child(wl)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	# Porta para a dungeon (norte)
	var door: Interactable = Interactable.create(world, Vector2(800, WALL_H - 18), MapBuilder.tex("door_wood_window_lit"), "Entrar na Dungeon", 1.1)
	door.interact_radius = 110.0
	door.interacted.connect(_on_door)

	# Forja (oeste) e Altar (leste)
	_forge = Interactable.create(world, Vector2(300, 470), MapBuilder.sprite_tex("forge_0"), "Forja do Ferreiro", 1.0, 46.0)
	_forge.interact_radius = 120.0
	_forge.interacted.connect(_open_station_panel.bind("forge"))
	MapBuilder.prop(world, Vector2(420, 500), MapBuilder.sprite_tex("anvil"), 1.0, 26.0)
	_forge_light = LightUtil.make_light(Color(1.0, 0.5, 0.2), 0.3, 3.0)
	_forge_light.position = Vector2(0, -40)
	_forge.add_child(_forge_light)

	_altar = Interactable.create(world, Vector2(1300, 470), MapBuilder.sprite_tex("altar_0"), "Altar de Progressão", 1.2, 40.0)
	_altar.interact_radius = 120.0
	_altar.interacted.connect(_open_station_panel.bind("altar"))
	_altar_light = LightUtil.make_light(Color(0.5, 0.8, 1.0), 0.2, 2.6)
	_altar_light.position = Vector2(0, -60)
	_altar.add_child(_altar_light)

	# Mobília
	for p in [Vector2(640, 640), Vector2(960, 700), Vector2(800, 820)]:
		MapBuilder.prop(world, p, MapBuilder.sprite_tex("table"), 1.0, 30.0)
		var tl: PointLight2D = LightUtil.make_light(Color(1.0, 0.75, 0.45), 0.55, 1.8)
		tl.position = p + Vector2(0, -50)
		add_child(tl)
	for p in [Vector2(90, 880), Vector2(140, 900), Vector2(1500, 260), Vector2(1460, 880)]:
		MapBuilder.prop(world, p, MapBuilder.sprite_tex("barrel"), 1.0, 20.0)
	for x in [420, 1180]:
		var torch: Sprite2D = MapBuilder.prop(world, Vector2(x, 126), MapBuilder.sprite_tex("torch"), 1.2)
		var l: PointLight2D = LightUtil.make_light(Color(1.0, 0.65, 0.3), 0.9, 2.6)
		torch.add_child(l)

	hero = HeroAzlan.new()
	hero.combat_enabled = false
	hero.position = Vector2(800, 600)
	world.add_child(hero)
	hero.set_camera_limits(ROOM)
	hero.set_light_enabled(true)
	hero.snap_camera()


func _build_ui() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var top := UIKit.panel(Color(0.08, 0.06, 0.05, 0.85))
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var vb := VBoxContainer.new()
	top.add_child(vb)
	vb.add_child(UIKit.label("Taverna Lion's Harp", 24, UIKit.C_GOLD))
	_res_label = UIKit.label("", 18)
	vb.add_child(_res_label)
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
	_hint_label.offset_top = -120
	_hint_label.offset_bottom = -80
	hud.add_child(_hint_label)
	_prompt_label = UIKit.label("", 20, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.offset_left = -250
	_prompt_label.offset_right = 250
	_prompt_label.offset_top = 70
	_prompt_label.offset_bottom = 100
	hud.add_child(_prompt_label)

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
	_res_label.text = "Ouro %d   ·   Sucata %d   ·   XP %d" % [SaveManager.get_value("gold"), SaveManager.get_value("scrap"), SaveManager.get_value("xp")]
	if hero.current_interactable != null and is_instance_valid(hero.current_interactable) and _open_station == "" and not _menu_layer.visible:
		_prompt_label.text = "[%s] %s" % [GameManager.describe_action("interact"), hero.current_interactable.get_prompt()]
	else:
		_prompt_label.text = ""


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
	_forge.set_texture(MapBuilder.sprite_tex("forge_%d" % SaveManager.get_value("forge_level")))
	_altar.set_texture(MapBuilder.sprite_tex("altar_%d" % SaveManager.get_value("altar_level")))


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

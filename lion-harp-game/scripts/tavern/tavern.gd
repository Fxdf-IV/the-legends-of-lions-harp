# scripts/tavern/tavern.gd
# Taverna Lion's Harp: cômodo navegável com arquitetura em 5 níveis (GDD §10).
# Nível 1 ("Ruína Humilde") começa pobre e enxuto (Forja, Altar, Boneco, Porta, Borin e Garrett);
# níveis 2..5 restauram alas, iluminação, tapetes e abrem vagas para futuros NPCs frequentadores.
extends Node2D

const ROOM: Rect2 = Rect2(0, 0, 1728, 1024)
const WALL_H: float = 156.0

const TAVERN_SPRITE_DIR: String = "res://assets/sprites/game2d/tavern/"

# Posições reservadas para NPCs frequentadores (desbloqueadas por nível 2..5)
const PATRON_SLOTS: Array = [
	{"min_level": 2, "pos": Vector2(640, 686), "sprite": "npc_patron_0.png", "flip": false},
	{"min_level": 2, "pos": Vector2(1062, 718), "sprite": "npc_patron_1.png", "flip": true},
	{"min_level": 3, "pos": Vector2(742, 742), "sprite": "npc_patron_2.png", "flip": true},
	{"min_level": 3, "pos": Vector2(958, 668), "sprite": "npc_patron_0.png", "flip": true},
	{"min_level": 4, "pos": Vector2(560, 740), "sprite": "npc_patron_1.png", "flip": false},
	{"min_level": 4, "pos": Vector2(1140, 650), "sprite": "npc_patron_2.png", "flip": true},
	{"min_level": 5, "pos": Vector2(800, 868), "sprite": "npc_patron_0.png", "flip": false},
	{"min_level": 5, "pos": Vector2(460, 310), "sprite": "npc_patron_2.png", "flip": false},
	{"min_level": 5, "pos": Vector2(1240, 320), "sprite": "npc_patron_1.png", "flip": true},
]

const STATIONS: Dictionary = {
	"forge": {
		"title": "Forja do Ferreiro",
		"desc": "Afie o arsenal da Taverna. Cada nível concede +10% de dano a todas as armas nas próximas runs.",
		"effect": "+10%% de dano (total: +%d%%)",
	},
	"altar": {
		"title": "Altar de Progressão",
		"desc": "Ofereça a experiência das batalhas. Cada nível concede +15 de HP máximo permanente.",
		"effect": "+15 HP máximo (total: +%d)",
	},
}

const MEALS: Dictionary = {
	"stew": {"title": "Ensopado de Javali", "desc": "+25 HP máximo na próxima run.", "cost": 20},
	"mead": {"title": "Hidromel de Fogo", "desc": "+12% de dano na próxima run.", "cost": 25},
	"bread": {"title": "Pão dos Ventos", "desc": "+10% de velocidade de movimento e +1 Reroll na próxima run.", "cost": 20},
}

var world: Node2D
var hero: HeroBase
var _forge: Interactable
var _altar: Interactable
var _kitchen: Interactable
var _board: Interactable
var _chronicle: Interactable
var _hero_room: Interactable
var _caravan: Interactable
var _relic_shrine: Interactable
var _renovation: Interactable
var _borin: Interactable
var _garrett: Interactable
var _bard: Interactable
var _borin_rig: CharacterRig2D
var _garrett_rig: CharacterRig2D
var _bard_rig: CharacterRig2D
var _patron_rigs: Array = []
var _hero_badge_tex: TextureRect
var _tavern_pips_slot: HBoxContainer
var _forge_light: PointLight2D
var _altar_light: PointLight2D
var _kitchen_light: PointLight2D
var _hearth_light: PointLight2D
var _cm: CanvasModulate
var _title_label: Label
var _forge_fx: AnimatedSprite2D
var _forge_embers: CPUParticles2D
var _altar_embers: CPUParticles2D
var _res_label: Label
var _res_chips: HBoxContainer
var _last_res_key: String = ""
var _prog_label: Label
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_tw: Tween
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _badge_forge: Control
var _badge_altar: Control
var _badge_board: Control
var _badge_relics: Control
var _panel_layer: CanvasLayer
var _station_panel: PanelContainer
var _panel_scroll: ScrollContainer
var _panel_box: VBoxContainer
var _menu_layer: CanvasLayer
var _menu_panel: PanelContainer
var _b_menu_back: Button
var _open_station: String = ""
var _chronicle_tab: String = "history"
var _flicker: float = 0.0
var _trophies: Array = []


func _ready() -> void:
	get_tree().paused = false
	RunData.setup_tavern_practice()
	_build_room()
	_build_ui()
	_refresh_visuals()
	AudioManager.play_music("music_tavern")
	var t_lvl: int = SaveManager.get_tavern_level()
	if SaveManager.get_value("runs") == 0:
		var hname0: String = String(RunData.get_hero_meta(String(SaveManager.data.get("selected_hero", "azlan"))).get("name", "Azlan"))
		if t_lvl <= 1:
			_show_hint("Bem-vindo à Lion's Harp, %s. A estalagem está em ruínas — use Forja, Altar, Boneco ou a porta norte." % hname0)
		else:
			_show_hint("Bem-vindo à Lion's Harp, %s. Teste combos no Boneco de Treino ou use a porta ao norte." % hname0)
	else:
		_show_hint("De volta à taverna (Nv %d). Fale com Garrett/Livro de Obras ou treine no Boneco." % t_lvl)


func _build_room() -> void:
	var t_lvl: int = SaveManager.get_tavern_level()
	EnvUtil.add_world_environment(self, 0.14, 0.62 if t_lvl <= 1 else 0.66, 1.14 if t_lvl <= 1 else 1.18)
	EnvUtil.add_hd2d_tilt_shift(self, 0.50)
	EnvUtil.add_atmospheric_vignette(self, 0.30 if t_lvl <= 1 else 0.24, Color(0.05, 0.03, 0.02))

	# Iluminação ambiente quente (Stardew HD-2D / Children of Morta): calibrada para DirectionalLight2D + PointLight2D
	var cm_levels := {
		1: Color(0.34, 0.31, 0.32),
		2: Color(0.38, 0.34, 0.34),
		3: Color(0.42, 0.37, 0.35),
		4: Color(0.46, 0.40, 0.37),
		5: Color(0.50, 0.43, 0.38),
	}
	_cm = CanvasModulate.new()
	_cm.color = cm_levels.get(t_lvl, cm_levels[1])
	add_child(_cm)
	EnvUtil.add_hd2d_directional_light(self, Color(1.0, 0.86, 0.62), 0.34 if t_lvl <= 1 else 0.42, 0.40, 38.0, true)

	var wood: Texture2D = MapBuilder.tex("floor_wood_planks")
	var floor_mod := Color(0.84, 0.75, 0.66) if t_lvl <= 1 else Color(0.98, 0.88, 0.76)
	MapBuilder.tiled_lit(self, wood, ROOM, floor_mod, -20, 2.4)
	# Tábuas envelhecidas: mais comuns no Nível 1, mais raras conforme a reforma avança
	var dmg_wood: Texture2D = MapBuilder.tex("floor_wood_planks_damaged")
	var dmg_spots: Array = [
		Vector2(192, 320), Vector2(448, 704), Vector2(704, 256), Vector2(1024, 384),
		Vector2(1216, 704), Vector2(640, 832), Vector2(512, 448), Vector2(832, 320),
		Vector2(960, 576), Vector2(1344, 320), Vector2(320, 768), Vector2(1088, 832),
	]
	var dmg_count: int = dmg_spots.size() if t_lvl == 1 else (7 if t_lvl == 2 else (4 if t_lvl == 3 else 2))
	for di in range(dmg_count):
		MapBuilder.tiled_lit(self, dmg_wood, Rect2(dmg_spots[di], Vector2(128, 64)), Color(0.82, 0.72, 0.63) if t_lvl <= 1 else Color(0.88, 0.78, 0.68), -19, 2.5)

	# Parede norte com enxaimel variado e viga de rodapé
	var wall_mod := Color(0.86, 0.78, 0.70) if t_lvl <= 1 else Color(0.98, 0.90, 0.80)
	MapBuilder.tiled_lit(self, MapBuilder.tex("wall_timber_structure"), Rect2(0, 0, ROOM.size.x, WALL_H), wall_mod, -18, 2.8)
	var wall_cross: Texture2D = MapBuilder.tex("wall_timber_structure_cross")
	var wall_diag: Texture2D = MapBuilder.tex("wall_timber_structure_diagonal")
	for x in [128, 384, 640, 1088, 1344, 1536]:
		var wt: Texture2D = wall_cross if (int(x / 128) % 2 == 0) else wall_diag
		MapBuilder.tiled_lit(self, wt, Rect2(x, 12, 128, WALL_H - 24), wall_mod, -17, 2.8)
	MapBuilder.tiled_lit(self, MapBuilder.tex("wall_wood_trimsheet"), Rect2(48, WALL_H - 18, ROOM.size.x - 96, 18), Color(0.55, 0.44, 0.36) if t_lvl <= 1 else Color(0.68, 0.54, 0.42), -16, 2.2)

	var dark := Color(0.28, 0.21, 0.18) if t_lvl <= 1 else Color(0.35, 0.25, 0.2)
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
	north_ao.size = Vector2(ROOM.size.x - 96, 20)
	north_ao.color = Color(0.0, 0.0, 0.0, 0.42 if t_lvl <= 1 else 0.34)
	north_ao.z_index = -18
	add_child(north_ao)

	# Bases de zona: pedra gasta da Forja (Oeste), nicho frio do Altar (Leste) e chão batido do Treino (Sudeste)
	var forge_trim_col := Color(0.42, 0.39, 0.37) if t_lvl <= 1 else Color(0.55, 0.50, 0.46)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(140, 390, 350, 240), forge_trim_col, -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_pattern_depth" if t_lvl <= 1 else "floor_stone_pattern"), Rect2(152, 402, 326, 216), Color(0.66, 0.62, 0.59) if t_lvl <= 1 else Color(0.84, 0.78, 0.72), -18, 2.8)

	var altar_trim_col := Color(0.34, 0.38, 0.44) if t_lvl <= 1 else Color(0.45, 0.52, 0.62)
	var altar_tile_col := Color(0.54, 0.60, 0.68) if t_lvl <= 1 else Color(0.75, 0.85, 0.98)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(1240, 390, 310, 240), altar_trim_col, -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_tiles_blue_small_damaged" if t_lvl <= 1 else "floor_tiles_blue_large"), Rect2(1252, 402, 286, 216), altar_tile_col, -18, 2.8)

	# Caminho da porta e tapetes conforme nível da Taverna (Nv 1 = chão nu sem tapetes!)
	if t_lvl == 1:
		MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_pattern_depth"), Rect2(792, WALL_H, 144, 160), Color(0.54, 0.52, 0.52), -19, 2.5)
	if t_lvl >= 2:
		var runner := Sprite2D.new()
		runner.texture = MapBuilder.sprite_tex("rug_runner")
		runner.centered = false
		runner.position = Vector2(808, WALL_H)
		runner.scale = Vector2(4.0, 4.0)
		runner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		runner.modulate = Color(0.82, 0.78, 0.76) if t_lvl == 2 else Color(0.96, 0.91, 0.88)
		runner.z_index = -19
		add_child(runner)
	if t_lvl >= 3:
		var main_rug := Sprite2D.new()
		main_rug.texture = MapBuilder.sprite_tex("rug_main")
		main_rug.centered = false
		main_rug.position = Vector2(612, 560)
		main_rug.scale = Vector2(4.0, 4.0)
		main_rug.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		main_rug.modulate = Color(1.0, 0.94, 0.84) if t_lvl >= 5 else Color(0.95, 0.9, 0.88)
		main_rug.z_index = -18
		add_child(main_rug)
		var rug_shadow := ColorRect.new()
		rug_shadow.position = Vector2(616, 884)
		rug_shadow.size = Vector2(504, 6)
		rug_shadow.color = Color(0, 0, 0, 0.22)
		rug_shadow.z_index = -19
		add_child(rug_shadow)

	# Decoração da parede: brasão (Nv 2+ ou empoeirado), janelas pregadas no Nv 1 → iluminadas nos Nvs 2–5, moldura da porta
	if t_lvl >= 2:
		var sign_s := Sprite2D.new()
		sign_s.texture = MapBuilder.sprite_tex("harp_sign")
		sign_s.position = Vector2(692, 70)
		sign_s.modulate = Color(0.72, 0.68, 0.64) if t_lvl == 2 else Color.WHITE
		sign_s.z_index = -15
		add_child(sign_s)
	var door_frame := Sprite2D.new()
	door_frame.texture = MapBuilder.tex("door_wood_frame")
	door_frame.position = Vector2(864, WALL_H - 22)
	door_frame.scale = Vector2(1.16, 1.16)
	door_frame.z_index = -15
	add_child(door_frame)

	for x in [220, 1180, 1500]:
		var w := Sprite2D.new()
		if t_lvl <= 1:
			w.texture = MapBuilder.tex("window_tall_rounded_damaged")
			w.modulate = Color(0.75, 0.74, 0.78)
		elif t_lvl == 2 and x > 1000:
			w.texture = MapBuilder.tex("window_tall_rounded_damaged")
		else:
			w.texture = MapBuilder.tex("window_tall_rounded_lit")
		w.position = Vector2(x, 70)
		w.z_index = -15
		add_child(w)
		var wl_energy: float = 0.44 if t_lvl <= 1 else (0.68 if t_lvl == 2 else 0.90)
		var wl_col: Color = Color(0.95, 0.78, 0.56) if t_lvl <= 1 else Color(1.0, 0.84, 0.52)
		var wl: PointLight2D = LightUtil.make_light(wl_col, wl_energy, 2.0 if t_lvl <= 1 else 2.35)
		wl.position = Vector2(x, 118)
		add_child(wl)
		# Poça direcional de luz dourada no piso (estilo Stardew HD-2D)
		var skew: float = 96.0 if x < 864 else -88.0
		var pool := Polygon2D.new()
		pool.polygon = PackedVector2Array([
			Vector2(x - 36, WALL_H + 4),
			Vector2(x + 36, WALL_H + 4),
			Vector2(x + skew + 78, WALL_H + 235),
			Vector2(x + skew - 54, WALL_H + 235),
		])
		pool.color = Color(1.0, 0.82, 0.48, 0.065 if t_lvl <= 1 else (0.105 if t_lvl == 2 else 0.145))
		pool.z_index = -17
		add_child(pool)
		var floor_bounce: PointLight2D = LightUtil.make_light(Color(1.0, 0.80, 0.48), 0.22 if t_lvl <= 1 else (0.34 if t_lvl == 2 else 0.44), 1.9)
		floor_bounce.position = Vector2(x + skew * 0.42, WALL_H + 140)
		add_child(floor_bounce)
	_build_trophy_wall()

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	# Divisórias estruturais dividindo ala da Forja (oeste) e ala do Altar (leste)
	var wall_timb: Texture2D = MapBuilder.tex("wall_timber")
	MapBuilder.wall_block(world, Rect2(496, 360, 44, 48), trim, wall_timb, Color(0.46, 0.36, 0.28), Color(0.62, 0.50, 0.38), 44.0)
	MapBuilder.wall_block(world, Rect2(1188, 360, 44, 48), trim, wall_timb, Color(0.46, 0.36, 0.28), Color(0.62, 0.50, 0.38), 44.0)
	MapBuilder.wall_block(world, Rect2(496, 650, 44, 48), trim, wall_timb, Color(0.46, 0.36, 0.28), Color(0.62, 0.50, 0.38), 44.0)
	MapBuilder.wall_block(world, Rect2(1188, 650, 44, 48), trim, wall_timb, Color(0.46, 0.36, 0.28), Color(0.62, 0.50, 0.38), 44.0)

	# Balcão principal de Garrett (pixel art HD-2D com torneiras de hidromel e sombra projetada)
	var bar_tex: Texture2D = _load_tavern_tex("prop_bar_counter.png")
	if bar_tex != null:
		var bar_sp: Sprite2D = MapBuilder.prop(world, Vector2(205, 268), bar_tex, 1.24, 0.0)
		bar_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var bar_cs: Sprite2D = EnvUtil.make_prop_cast_shadow(bar_tex, 1.0, 0.5, 0.36)
		if bar_cs != null:
			bar_cs.show_behind_parent = true
			bar_cs.position = Vector2(-11.0 / 1.24, 4.0 / 1.24)
			bar_cs.scale = Vector2(1.04, 0.46)
			bar_sp.add_child(bar_cs)
		MapBuilder.solid_rect(world, Rect2(104, 232, 202, 36))
	else:
		MapBuilder.wall_block(world, Rect2(88, 206, 270, 48), trim, wall_timb, Color(0.62, 0.50, 0.38) if t_lvl <= 1 else Color(0.74, 0.60, 0.45), Color(0.72, 0.58, 0.46) if t_lvl <= 1 else Color(0.84, 0.68, 0.52), 36.0)

	# Lareira de pedra na parede norte (entre os troféus e o canto do bardo)
	var hearth_tex: Texture2D = _load_tavern_tex("prop_hearth.png")
	_hearth_light = null
	if hearth_tex != null:
		var hearth_sp: Sprite2D = MapBuilder.prop(world, Vector2(548, 174), hearth_tex, 1.0, 0.0)
		hearth_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var h_cs: Sprite2D = EnvUtil.make_prop_cast_shadow(hearth_tex, 1.0, 0.5, 0.34)
		if h_cs != null:
			h_cs.show_behind_parent = true
			hearth_sp.add_child(h_cs)
		MapBuilder.solid_rect(world, Rect2(474, 138, 148, 38))
		PixelFX.spawn(hearth_sp, "brazier", Vector2(0, -30), {"loop": true, "scale": Vector2(0.56, 0.56), "modulate": Color(1.35, 1.12, 0.85), "z_index": 2})
		var h_embers := EnvUtil.make_embers(Color(1.0, 0.72, 0.28, 0.88), Color(1.0, 0.28, 0.08, 0.0), 12, Vector2(20, 8), 38.0, 1.4)
		h_embers.position = Vector2(0, -34)
		hearth_sp.add_child(h_embers)
		_hearth_light = LightUtil.make_light(Color(1.0, 0.58, 0.24), 0.92 if t_lvl <= 1 else 1.28, 3.4, true)
		_hearth_light.position = Vector2(0, -36)
		hearth_sp.add_child(_hearth_light)

	var bar_light: PointLight2D = LightUtil.make_light(Color(1.0, 0.72, 0.40), 0.48 if t_lvl <= 1 else 0.76, 2.1)
	bar_light.position = Vector2(208, 224)
	add_child(bar_light)

	# Porta para a dungeon (norte central)
	var door: Interactable = Interactable.create(world, Vector2(864, WALL_H - 18), MapBuilder.tex("door_wood_window_lit" if t_lvl >= 2 else "door_wood"), "Entrar na Dungeon", 1.1)
	door.interact_radius = 110.0
	door.interacted.connect(_on_door)

	# Poeira flutuante (morna e esparsa no Nv 1 → dourada e acolhedora nos níveis superiores)
	var dust_col: Color = Color(0.95, 0.84, 0.62, 0.18) if t_lvl <= 1 else Color(1.0, 0.85, 0.52, 0.28)
	var dust := EnvUtil.make_embers(dust_col, Color(0.7, 0.55, 0.25, 0.0), 18 if t_lvl <= 1 else 26, Vector2(680, 340), 10.0, 4.2)
	dust.position = ROOM.get_center()
	dust.gravity = Vector2(3, -2)
	dust.z_index = 9
	add_child(dust)

	# Forja improvisada (Oeste) e Altar gasto (Leste) — sempre presentes desde o Nível 1
	_forge = Interactable.create(world, Vector2(280, 505), MapBuilder.sprite_tex("forge_0"), "Forja do Ferreiro", 1.0, 46.0)
	_forge.interact_radius = 120.0
	_forge.interacted.connect(_open_station_panel.bind("forge"))
	MapBuilder.prop(world, Vector2(405, 535), MapBuilder.sprite_tex("anvil"), 1.0, 26.0)
	_forge_light = LightUtil.make_light(Color(1.0, 0.5, 0.2), 0.35, 3.0, true)
	_forge_light.position = Vector2(0, -40)
	_forge.add_child(_forge_light)
	_forge_fx = PixelFX.spawn(_forge, "brazier", Vector2(0, -18), {"loop": true, "scale": Vector2(0.55, 0.55), "modulate": Color(1.3, 1.1, 0.9), "z_index": 2})
	_forge_embers = EnvUtil.make_embers(Color(1.0, 0.72, 0.28, 0.85), Color(1.0, 0.28, 0.08, 0.0), 14, Vector2(22, 10), 42.0, 1.4)
	_forge_embers.position = Vector2(0, -34)
	_forge.add_child(_forge_embers)

	_altar = Interactable.create(world, Vector2(1400, 505), MapBuilder.sprite_tex("altar_0"), "Altar de Progressão", 1.2, 40.0)
	_altar.interact_radius = 120.0
	_altar.interacted.connect(_open_station_panel.bind("altar"))
	_altar_light = LightUtil.make_light(Color(0.5, 0.82, 1.0), 0.25, 2.6)
	_altar_light.position = Vector2(0, -60)
	_altar.add_child(_altar_light)
	_altar_embers = EnvUtil.make_embers(Color(0.5, 0.9, 1.0, 0.85), Color(0.3, 0.5, 1.0, 0.0), 14, Vector2(24, 14), 32.0, 1.7)
	_altar_embers.position = Vector2(0, -44)
	_altar.add_child(_altar_embers)

	# NPCs essenciais do Nível 1: Ferreiro Borin e Taverneiro Garrett (4-frame idle pixel art)
	var borin_path: String = TAVERN_SPRITE_DIR + "npc_borin.png"
	_borin = Interactable.create(world, Vector2(368, 472), _load_tavern_tex("npc_borin.png"), "Falar com Borin", 1.0, 16.0)
	_borin.interact_radius = 90.0
	_borin.interacted.connect(_talk_to_borin)
	_borin_rig = _attach_npc_rig(_borin, borin_path, 4, 3.2)

	var garrett_path: String = TAVERN_SPRITE_DIR + "npc_garrett.png"
	_garrett = Interactable.create(world, Vector2(205, 224), _load_tavern_tex("npc_garrett.png"), "Falar com Garrett", 1.0, 16.0)
	_garrett.interact_radius = 130.0
	_garrett.interacted.connect(_talk_to_garrett)
	_garrett_rig = _attach_npc_rig(_garrett, garrett_path, 4, 3.0)

	# Escrivaninha de Obras / Reforma da Taverna (ao lado do balcão de Garrett — evolução Nv 1 -> 5)
	_renovation = Interactable.create(world, Vector2(388, 246), _load_tavern_tex("prop_renovation_desk.png"), "Livro de Obras (Reformar Taverna)", 0.96, 20.0)
	_renovation.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_renovation.interact_radius = 95.0
	_renovation.interacted.connect(_open_station_panel.bind("renovation"))
	var desk_l: PointLight2D = LightUtil.make_light(Color(1.0, 0.76, 0.38), 0.38, 1.5, true)
	desk_l.position = Vector2(16, -42)
	_renovation.add_child(desk_l)

	# Estações progressivas (desbloqueadas nos Níveis 2..5; Nv 1 mostra áreas em escombros)
	_kitchen = null
	_kitchen_light = null
	_board = null
	_chronicle = null
	_hero_room = null
	_bard = null
	_bard_rig = null
	_caravan = null
	_relic_shrine = null

	if SaveManager.is_tavern_station_unlocked("kitchen"):
		_kitchen = Interactable.create(world, Vector2(218, 286), MapBuilder.sprite_tex("table"), "Cozinha do Taverneiro", 1.0, 26.0)
		_kitchen.sprite.modulate = Color(1.0, 0.8, 0.52)
		_kitchen.interact_radius = 110.0
		_kitchen.interacted.connect(_open_station_panel.bind("kitchen"))
		_kitchen_light = LightUtil.make_light(Color(1.0, 0.62, 0.28), 0.5, 2.4)
		_kitchen_light.position = Vector2(0, -46)
		_kitchen.add_child(_kitchen_light)
		PixelFX.spawn(_kitchen, "brazier", Vector2(0, -24), {"loop": true, "scale": Vector2(0.4, 0.4), "modulate": Color(1.2, 1.0, 0.85), "z_index": 2})

	if SaveManager.is_tavern_station_unlocked("board"):
		_board = Interactable.create(world, Vector2(1082, 168), _load_tavern_tex("prop_contract_board.png"), "Mural de Contratos", 1.0, 0.0)
		_board.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_board.interact_radius = 100.0
		_board.interacted.connect(_open_station_panel.bind("board"))
		var bd_l: PointLight2D = LightUtil.make_light(Color(1.0, 0.78, 0.40), 0.48, 1.5)
		bd_l.position = Vector2(0, -48)
		_board.add_child(bd_l)
	else:
		_place_ruin_cluster(Vector2(1082, 224), false)

	if SaveManager.is_tavern_station_unlocked("chronicle"):
		_chronicle = Interactable.create(world, Vector2(1460, 260), MapBuilder.sprite_tex("table"), "Crônica da Harpa (Histórico · Bestiário · Lore)", 0.95, 24.0)
		_chronicle.sprite.modulate = Color(0.76, 0.88, 1.0)
		_chronicle.interact_radius = 100.0
		_chronicle.interacted.connect(_open_station_panel.bind("chronicle"))
		var cl_l: PointLight2D = LightUtil.make_light(Color(0.65, 0.88, 1.0), 0.55, 2.0)
		cl_l.position = Vector2(0, -40)
		_chronicle.add_child(cl_l)
	else:
		_place_ruin_cluster(Vector2(1460, 260), true)

	if SaveManager.is_tavern_station_unlocked("hero_room"):
		_hero_room = Interactable.create(world, Vector2(580, 255), MapBuilder.sprite_tex("table"), "Quarto do Herói (Trocar Herói)", 0.95, 24.0)
		_hero_room.sprite.modulate = Color(0.86, 0.78, 1.05)
		_hero_room.interact_radius = 100.0
		_hero_room.interacted.connect(_open_station_panel.bind("hero_room"))
		var hl: PointLight2D = LightUtil.make_light(Color(0.62, 0.72, 1.0), 0.55, 2.0)
		hl.position = Vector2(0, -40)
		_hero_room.add_child(hl)
	else:
		_place_ruin_cluster(Vector2(580, 255), false)

	if SaveManager.is_tavern_station_unlocked("bard"):
		var orfeo_path: String = TAVERN_SPRITE_DIR + "npc_orfeo.png"
		_bard = Interactable.create(world, Vector2(676, 210), _load_tavern_tex("npc_orfeo.png"), "Ouvir Orfeo (Bardo)", 1.0, 16.0)
		_bard.interact_radius = 95.0
		_bard.interacted.connect(_talk_to_bard)
		_bard_rig = _attach_npc_rig(_bard, orfeo_path, 4, 3.2)

	if SaveManager.is_tavern_station_unlocked("caravan"):
		_caravan = Interactable.create(world, Vector2(1060, 810), MapBuilder.sprite_tex("chest_closed"), "Mercado de Caravana (Rotativo)", 0.95, 22.0)
		_caravan.sprite.modulate = Color(0.65, 0.98, 0.78)
		_caravan.interact_radius = 100.0
		_caravan.interacted.connect(_open_station_panel.bind("caravan"))
		var car_l: PointLight2D = LightUtil.make_light(Color(0.55, 0.95, 0.72), 0.62, 2.1)
		car_l.position = Vector2(0, -34)
		_caravan.add_child(car_l)
	else:
		_place_ruin_cluster(Vector2(1060, 820), true)

	if SaveManager.is_tavern_station_unlocked("relics"):
		_relic_shrine = Interactable.create(world, Vector2(1290, 315), MapBuilder.sprite_tex("altar_2"), "Relicário da Harpa (Glifos)", 0.85, 22.0)
		_relic_shrine.sprite.modulate = Color(0.90, 0.64, 1.0)
		_relic_shrine.interact_radius = 100.0
		_relic_shrine.interacted.connect(_open_station_panel.bind("relics"))
		var rel_l: PointLight2D = LightUtil.make_light(Color(0.84, 0.52, 1.0), 0.72, 2.2)
		rel_l.position = Vector2(0, -36)
		_relic_shrine.add_child(rel_l)

	# Mobília: mesas só aparecem em quantidade nos níveis 2..5; Nv 1 mantém canto com barris velhos e poucas tábuas
	if t_lvl >= 2:
		var table_spots: Array = [Vector2(690, 690), Vector2(1010, 720)]
		if t_lvl >= 3:
			table_spots.append(Vector2(850, 840))
		for p in table_spots:
			MapBuilder.prop(world, p, MapBuilder.sprite_tex("table"), 1.0, 30.0)
			var tl: PointLight2D = LightUtil.make_light(Color(1.0, 0.75, 0.45), 0.42 + t_lvl * 0.05, 1.8)
			tl.position = p + Vector2(0, -50)
			add_child(tl)
	else:
		# Nv 1: uma única mesa gasta sem vela + caixotes/barris em abandono
		var old_tbl: Sprite2D = MapBuilder.prop(world, Vector2(680, 720), MapBuilder.sprite_tex("table"), 0.96, 28.0)
		old_tbl.modulate = Color(0.68, 0.64, 0.60)
		_place_ruin_cluster(Vector2(210, 810), true)

	for p in [Vector2(88, 926), Vector2(152, 940), Vector2(1590, 940)]:
		var bsp: Sprite2D = MapBuilder.prop(world, p, MapBuilder.sprite_tex("barrel"), 1.0, 20.0)
		if t_lvl <= 1:
			bsp.modulate = Color(0.75, 0.72, 0.70)

	# Decoração temática HD-2D: suporte de armas junto à Forja, estantes, vasos de outono e caixotes com lanterna
	var rack_tex: Texture2D = _load_tavern_tex("prop_weapon_rack.png")
	if rack_tex != null:
		var rack_sp: Sprite2D = MapBuilder.prop(world, Vector2(156, 444), rack_tex, 0.96, 22.0)
		rack_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if t_lvl <= 1:
			rack_sp.modulate = Color(0.84, 0.80, 0.76)

	var shelf_tex: Texture2D = _load_tavern_tex("prop_bookshelf.png")
	if shelf_tex != null:
		var sh_east: Sprite2D = MapBuilder.prop(world, Vector2(1610, 250), shelf_tex, 0.96, 24.0)
		sh_east.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if t_lvl <= 1:
			sh_east.modulate = Color(0.78, 0.74, 0.72)
		if t_lvl >= 2:
			var sh_west: Sprite2D = MapBuilder.prop(world, Vector2(108, 692), shelf_tex, 0.94, 24.0)
			sh_west.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var planter_tex: Texture2D = _load_tavern_tex("prop_planter.png")
	if planter_tex != null:
		var p_spots: Array = [Vector2(780, 224)] if t_lvl <= 1 else [Vector2(780, 224), Vector2(948, 224), Vector2(104, 344), Vector2(1624, 650)]
		for ppos in p_spots:
			var psp: Sprite2D = MapBuilder.prop(world, ppos, planter_tex, 0.88 if t_lvl <= 1 else 0.92, 16.0)
			psp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if t_lvl <= 1:
				psp.modulate = Color(0.78, 0.72, 0.68)

	var clutter_tex: Texture2D = _load_tavern_tex("prop_clutter.png")
	if clutter_tex != null:
		var c_spots: Array = [Vector2(132, 835), Vector2(1600, 845)]
		for cpos in c_spots:
			var csp: Sprite2D = MapBuilder.prop(world, cpos, clutter_tex, 0.96, 20.0)
			csp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var clt_l: PointLight2D = LightUtil.make_light(Color(1.0, 0.72, 0.34), 0.36 if t_lvl <= 1 else 0.46, 1.55)
			clt_l.position = Vector2(18, -54)
			csp.add_child(clt_l)

	# Tochas na parede norte: a lareira ilumina o lado oeste, tochas flanqueiam a porta e a ala leste
	var torch_xs: Array = [756] if t_lvl <= 1 else [756, 1264]
	for x in torch_xs:
		var torch: Sprite2D = MapBuilder.prop(world, Vector2(x, 130), MapBuilder.sprite_tex("torch"), 1.2)
		PixelFX.spawn(torch, "torch", Vector2(0, -34), {"loop": true, "scale": Vector2(0.45 if t_lvl <= 1 else 0.52, 0.45 if t_lvl <= 1 else 0.52), "modulate": Color(1.15, 0.98, 0.85) if t_lvl <= 1 else Color(1.35, 1.15, 0.95), "z_index": 2})
		var te := EnvUtil.make_embers(Color(1.0, 0.75, 0.3, 0.85), Color(1.0, 0.3, 0.1, 0.0), 8, Vector2(8, 6), 34.0, 1.2)
		te.position = Vector2(0, -34)
		torch.add_child(te)
		var l: PointLight2D = LightUtil.make_light(Color(1.0, 0.65, 0.3), 0.78 if t_lvl <= 1 else 1.15, 2.6 if t_lvl <= 1 else 3.1)
		torch.add_child(l)

	_spawn_patrons(t_lvl)
	_build_ambience(t_lvl)

	# Boneco de Treino (canto sudeste) com base de terra/pedra dedicada e amplo espaço de combate
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_ground_dirt" if t_lvl <= 1 else "floor_stone_trimsheet"), Rect2(1320, 725, 200, 175), Color(0.66, 0.60, 0.54) if t_lvl <= 1 else Color(0.62, 0.56, 0.48), -18, 2.4)
	var dummy := TrainingDummy.new()
	dummy.position = Vector2(1420, 815)
	world.add_child(dummy)

	# Indicadores '!' discretos acima das estações desbloqueadas com ação disponível
	_badge_forge = _make_station_badge(_forge, -84.0)
	_badge_altar = _make_station_badge(_altar, -84.0)
	_badge_board = _make_station_badge(_board, -58.0) if _board != null else null
	_badge_relics = _make_station_badge(_relic_shrine, -66.0) if _relic_shrine != null else null

	hero = _spawn_selected_hero(Vector2(864, 590))


func _place_ruin_cluster(pos: Vector2, with_barrel: bool) -> void:
	var rub1 := Sprite2D.new()
	rub1.texture = load("res://assets/sprites/game2d/decals/rubble_0.png")
	rub1.position = pos + Vector2(-18, 8)
	rub1.scale = Vector2(1.4, 1.4)
	rub1.modulate = Color(0.72, 0.68, 0.66, 0.92)
	rub1.z_index = -16
	add_child(rub1)
	var rub2 := Sprite2D.new()
	rub2.texture = load("res://assets/sprites/game2d/decals/rubble_1.png")
	rub2.position = pos + Vector2(22, -6)
	rub2.scale = Vector2(1.3, 1.3)
	rub2.modulate = Color(0.68, 0.64, 0.62, 0.9)
	rub2.z_index = -16
	add_child(rub2)
	if with_barrel:
		var br: Sprite2D = MapBuilder.prop(world, pos, MapBuilder.sprite_tex("barrel"), 0.95, 18.0)
		br.modulate = Color(0.68, 0.64, 0.60)


func _spawn_selected_hero(pos: Vector2) -> HeroBase:
	var h_id: String = RunData.resolve_selected_hero()
	var h: HeroBase
	if h_id == "mage":
		h = HeroMage.new()
	elif h_id == "rogue":
		h = HeroRogue.new()
	elif h_id == "paladin":
		h = HeroPaladin.new()
	elif h_id == "cleric":
		h = HeroCleric.new()
	else:
		h = HeroAzlan.new()
	h.combat_enabled = true
	h.position = pos
	world.add_child(h)
	h.set_camera_limits(ROOM)
	h.set_light_enabled(true)
	h.snap_camera()
	return h


func select_hero(hero_id: String) -> void:
	if not RunData.is_hero_playable(hero_id):
		return
	SaveManager.data["selected_hero"] = hero_id
	SaveManager.save_game()
	RunData.setup_tavern_practice()
	var pos: Vector2 = hero.position if (hero != null and is_instance_valid(hero)) else Vector2(800, 600)
	var was_locked: bool = hero.input_locked if (hero != null and is_instance_valid(hero)) else false
	if hero != null and is_instance_valid(hero):
		hero.queue_free()
	hero = _spawn_selected_hero(pos)
	hero.input_locked = was_locked
	var hlabel: String = "Edwin (Mago Selvagem)" if hero_id == "mage" else ("Konan (Assassina)" if hero_id == "rogue" else ("Aldric (Paladino)" if hero_id == "paladin" else ("Elara (Clériga)" if hero_id == "cleric" else "Azlan (Leonino)")))
	if _hero_badge_tex != null:
		_hero_badge_tex.texture = _hero_portrait_tex(hero_id)
	_show_hint("Herói selecionado: %s. Teste suas armas/skills no Boneco de Treino!" % hlabel)


func _hero_portrait_tex(hero_id: String) -> Texture2D:
	if hero_id == "mage":
		var t_ed: Texture2D = UIKit.ui_tex("edwin_portrait.png")
		if t_ed != null:
			return t_ed
	if hero_id == "rogue" and UIKit.ui_tex("konan_portrait.png") != null:
		return UIKit.ui_tex("konan_portrait.png")
	if hero_id == "azlan":
		var t_az: Texture2D = UIKit.ui_tex("azlan_portrait.png")
		if t_az != null:
			return t_az
	var meta: Dictionary = RunData.get_hero_meta(hero_id)
	var pfile: String = String(meta.get("portrait", "azlan.png"))
	var full: String = UIKit.SPRITE_DIR + pfile
	return load(full) if ResourceLoader.exists(full) else UIKit.ui_tex("azlan_portrait.png")


func _build_ambience(t_lvl: int = 1) -> void:
	# Feixes de luz das janelas (fracos no Nv 1, mais quentes do Nv 2 em diante), névoa, manchas/palha e teias
	var wi: int = 0
	for x in [220, 1180, 1500]:
		var alpha: float = 0.06 if t_lvl <= 1 else (0.10 if t_lvl == 2 else 0.14)
		var col: Color = Color(0.98, 0.80, 0.54) if t_lvl <= 1 else Color(1.0, 0.82, 0.52)
		Ambience.add_light_shaft(self, Vector2(x, 112), 420.0, 120.0 if x < 864 else -110.0, 44.0, 160.0, col, alpha, wi * 2.3)
		wi += 1
	Ambience.add_ground_fog(self, Rect2(0, WALL_H, ROOM.size.x, ROOM.size.y - WALL_H), Color(0.84, 0.74, 0.62) if t_lvl <= 1 else Color(1.0, 0.84, 0.62), 0.07 if t_lvl <= 1 else 0.06)
	var avoid := func(p: Vector2) -> bool:
		for c in [Vector2(280, 505), Vector2(1400, 505), Vector2(864, WALL_H), Vector2(1420, 815)]:
			if p.distance_to(c) < 130.0:
				return true
		for t in [Vector2(690, 690), Vector2(1010, 720), Vector2(850, 840)]:
			if p.distance_to(t) < 65.0:
				return true
		return Rect2(88, 190, 340, 100).has_point(p)
	var decal_count: int = 44 if t_lvl <= 1 else (30 if t_lvl == 2 else 20)
	var decal_weights: Dictionary = {"stain": 4, "straw": 5, "crack": 3} if t_lvl <= 1 else {"stain": 3, "straw": 3}
	Ambience.scatter_decals(self, Rect2(60, WALL_H + 30, ROOM.size.x - 120, ROOM.size.y - WALL_H - 90), decal_weights, {"stain": 2, "straw": 2, "crack": 2}, decal_count, 77, avoid, Color(0.9, 0.88, 0.86, 0.92), -17)
	var web_mod := Color(0.88, 0.86, 0.84, 0.62 if t_lvl <= 1 else (0.35 if t_lvl <= 3 else 0.14))
	Ambience.add_cobweb(self, Vector2(48, WALL_H), false, false, web_mod)
	Ambience.add_cobweb(self, Vector2(ROOM.size.x - 48, WALL_H), true, false, web_mod)
	if t_lvl <= 2:
		Ambience.add_cobweb(self, Vector2(48, ROOM.size.y - 48), false, true, web_mod)
		Ambience.add_cobweb(self, Vector2(ROOM.size.x - 48, ROOM.size.y - 48), true, true, web_mod)


func _load_tavern_tex(filename: String) -> Texture2D:
	var path: String = TAVERN_SPRITE_DIR + filename
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _spawn_patrons(t_lvl: int) -> void:
	_patron_rigs.clear()
	var cap: int = SaveManager.get_tavern_patron_capacity(t_lvl)
	if cap <= 0:
		return
	var spawned: int = 0
	for i in range(PATRON_SLOTS.size()):
		if spawned >= cap:
			break
		var slot: Dictionary = PATRON_SLOTS[i]
		if t_lvl < int(slot.get("min_level", 2)):
			continue
		var sp_name: String = String(slot.get("sprite", "npc_patron_0.png"))
		var sp_path: String = TAVERN_SPRITE_DIR + sp_name
		var tex: Texture2D = _load_tavern_tex(sp_name)
		if tex == null:
			continue
		var holder := Node2D.new()
		holder.position = slot.get("pos", Vector2(700, 700))
		world.add_child(holder)
		var p := CharacterAnimProfile.new()
		p.sprite_scale = 0.90
		p.shadow_radius = 15.0
		p.shadow_alpha = 0.36
		p.default_cols = 4
		p.direction_mode = "1dir_flip"
		p.idle_breath_amp = 0.012
		p.idle_breath_speed = 1.45 + (i % 3) * 0.18
		p.spring_stiffness = 260.0
		p.spring_damping = 14.0
		var rig := CharacterRig2D.new()
		holder.add_child(rig)
		rig.setup(p)
		rig.add_single_anim("idle", sp_path, 2.7 + (i % 3) * 0.35, true, "", 4, tex)
		if rig.sprite != null:
			rig.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rig.sprite.flip_h = bool(slot.get("flip", false))
			rig.sprite.play("idle")
			rig.sprite.frame = i % 4
			rig.sync_frame_anchor()
		_patron_rigs.append(rig)
		spawned += 1


func _attach_npc_rig(it: Interactable, sheet_path: String = "", cols: int = 1, fps: float = 3.2) -> CharacterRig2D:
	it.sprite.visible = false
	if it.cast_shadow != null:
		it.cast_shadow.visible = false
	var p := CharacterAnimProfile.new()
	p.sprite_scale = 0.92
	p.shadow_radius = 16.0
	p.shadow_alpha = 0.42
	p.default_cols = cols
	p.direction_mode = "1dir_flip"
	p.idle_breath_amp = 0.015
	p.idle_breath_speed = 1.6
	p.spring_stiffness = 260.0
	p.spring_damping = 14.0
	var rig := CharacterRig2D.new()
	it.add_child(rig)
	rig.setup(p)
	if sheet_path != "" and cols > 1 and ResourceLoader.exists(sheet_path):
		rig.add_single_anim("idle", sheet_path, fps, true, "", cols, it.sprite.texture)
	else:
		rig.add_static_sprite("idle", it.sprite.texture)
	if rig.sprite != null:
		rig.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rig.sprite.play("idle")
		rig.sync_frame_anchor()
	return rig


func _talk_to_borin(_h: Node) -> void:
	AudioManager.play("ui_click", 0.7, 0.0)
	var forge_lvl: int = SaveManager.get_value("forge_level")
	var runs: int = SaveManager.get_value("runs")
	var bestiary: Dictionary = SaveManager.data.get("bestiary", {})
	var hist: Array = SaveManager.data.get("run_history", [])
	var last: Dictionary = hist[0] if (not hist.is_empty() and typeof(hist[0]) == TYPE_DICTIONARY) else {}
	var all_bosses: bool = int(bestiary.get("boss", 0)) > 0 and int(bestiary.get("armored_knight", 0)) > 0 and int(bestiary.get("plague_lord", 0)) > 0
	var line: String
	var hname_b: String = String(RunData.get_hero_meta(String(SaveManager.data.get("selected_hero", "azlan"))).get("name", "Azlan"))
	if all_bosses:
		line = "Borin: Todos os três troféus brilham na parede, %s! Até o aço da Lion's Harp canta com orgulho." % hname_b
	elif not last.is_empty() and not (last.get("fusions", []) as Array).is_empty():
		line = "Borin: Senti o calor dessa Fusão Elite daqui de cima! Duas infusões bem casadas valem por dez escudos."
	elif not last.is_empty() and bool(last.get("extracted", false)):
		line = "Borin: Voltou inteiro com o Cristal de Fuga e trouxe tudo no alforje. Sábia decisão!"
	elif not last.is_empty() and bool(last.get("victory", false)):
		line = "Borin: Limpou a cripta como um verdadeiro leão! Venha gastar essa sucata na Forja."
	elif forge_lvl == 0:
		line = "Borin: Precisa de uma lâmina afiada, %s? A Forja está ali atrás." % hname_b
	elif runs < 3:
		line = "Borin: Nv %d na Forja. Ainda aprendendo o peso do aço, hein?" % forge_lvl
	else:
		line = "Borin: Já perdi a conta de quantas vezes reforjei esse aço, %s." % hname_b
	_show_hint(line)


func _talk_to_garrett(_h: Node) -> void:
	AudioManager.play("ui_click", 0.7, 0.0)
	var active_meal: String = String(SaveManager.data.get("active_meal", ""))
	var wins: int = SaveManager.get_value("wins")
	var hist: Array = SaveManager.data.get("run_history", [])
	var last: Dictionary = hist[0] if (not hist.is_empty() and typeof(hist[0]) == TYPE_DICTIONARY) else {}
	var lore_n: int = (SaveManager.data.get("lore_fragments", []) as Array).size()
	var line: String
	if active_meal != "" and MEALS.has(active_meal):
		line = "Garrett: Já separei sua encomenda — %s, pronta para a próxima jornada." % String(MEALS[active_meal]["title"])
	elif not last.is_empty() and bool(last.get("extracted", false)):
		line = "Garrett: O portal azul cuspiu você direto no pátio com %d abates no bolso. Boa escapada!" % int(last.get("kills", 0))
	elif not last.is_empty() and bool(last.get("victory", false)):
		line = "Garrett: %d abates e %d chefes caídos na última incursão! O barril de hidromel agradece." % [int(last.get("kills", 0)), int(last.get("bosses", 0))]
	elif lore_n >= 3:
		line = "Garrett: Você já reuniu %d fragmentos da Crônica da Harpa. As histórias antigas estão voltando." % lore_n
	elif wins == 0:
		line = "Garrett: A estalagem ainda está caindo aos pedaços. Junte Ouro e Sucata e veja o Livro de Obras ao lado."
	else:
		line = "Garrett: %d vitórias e ainda de pé — isso merece um gole de hidromel." % wins
	_show_hint(line)


func _talk_to_bard(_h: Node) -> void:
	AudioManager.play("ui_click", 0.7, 0.0)
	var lore_n: int = (SaveManager.data.get("lore_fragments", []) as Array).size()
	var wins: int = SaveManager.get_value("wins")
	var cur_h: String = String(SaveManager.data.get("selected_hero", "azlan"))
	var line: String
	if cur_h == "rogue":
		line = "Orfeo: Nem ouvi você entrar, Konan! Já compus uma balada sobre suas adagas — bem baixinha."
	elif cur_h == "mage":
		line = "Orfeo: As cordas da Harpa vibram com a Magia Selvagem de Edwin — só espero que ele não encolha no salão!"
	elif cur_h == "paladin":
		line = "Orfeo: O escudo de Aldric sustenta a própria Lion's Harp! A canção do Bastião ecoa forte."
	elif cur_h == "cleric":
		line = "Orfeo: A luz de Elara transforma feridas em acordes dourados pela taverna."
	elif lore_n >= 4:
		line = "Orfeo: Com %d fragmentos recuperados, a canção antiga da Lion's Harp está quase completa!" % lore_n
	elif wins > 0:
		line = "Orfeo: %d vitórias ecoadas no salão! O refrão fica mais forte a cada incursão." % wins
	else:
		line = "Orfeo: Bem-vindo à Lion's Harp. Enquanto a harpa vibrar, nenhum herói cai em vão."
	_show_hint(line)


func _build_trophy_wall() -> void:
	_trophies.clear()
	var bestiary: Dictionary = SaveManager.data.get("bestiary", {})
	var defs: Array = [
		["boss", "Zumbi Elite", 304.0, Color(0.75, 0.35, 1.0), "prop_trophy_boss.png"],
		["armored_knight", "Cavaleiro Couraçado", 366.0, Color(0.4, 0.82, 1.0), "prop_trophy_knight.png"],
		["plague_lord", "Senhor da Peste", 428.0, Color(0.45, 0.95, 0.35), "prop_trophy_plague.png"],
	]
	for d in defs:
		var bid: String = String(d[0])
		var title: String = String(d[1])
		var px: float = float(d[2])
		var col: Color = d[3]
		var sp_file: String = String(d[4])
		var kills: int = int(bestiary.get(bid, 0))
		var unlocked: bool = kills > 0
		var sp := Sprite2D.new()
		sp.texture = _load_tavern_tex(sp_file if unlocked else "prop_trophy_locked.png")
		sp.position = Vector2(px, 66.0)
		sp.z_index = -15
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sp)
		if unlocked:
			var tl: PointLight2D = LightUtil.make_light(col, 0.45, 1.15)
			tl.position = Vector2(0, 6)
			sp.add_child(tl)
		_trophies.append({"id": bid, "title": title, "unlocked": unlocked, "kills": kills, "sprite": sp})


func _build_ui() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var top := UIKit.panel(Color(0.095, 0.072, 0.058, 0.92))
	top.position = Vector2(16, 14)
	hud.add_child(top)
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top.add_child(top_hb)
	var hero_p_tex: Texture2D = _hero_portrait_tex(RunData.resolve_selected_hero())
	var p_med := UIKit.icon_medallion(hero_p_tex, 54, UIKit.C_GOLD, 3, Color(0.07, 0.052, 0.044, 0.96))
	p_med.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hb.add_child(p_med)
	_hero_badge_tex = p_med.get_meta("icon_rect") as TextureRect
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	top_hb.add_child(vb)
	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	vb.add_child(t_row)
	_title_label = UIKit.label("Taverna Lion's Harp · Nv %d (%s)" % [SaveManager.get_tavern_level(), String(SaveManager.get_tavern_tier_def().get("name", ""))], 20, UIKit.C_GOLD)
	t_row.add_child(_title_label)
	_tavern_pips_slot = UIKit.progress_pips(SaveManager.get_tavern_level(), SaveManager.MAX_TAVERN_LEVEL, UIKit.C_GOLD)
	_tavern_pips_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t_row.add_child(_tavern_pips_slot)
	_res_chips = HBoxContainer.new()
	_res_chips.add_theme_constant_override("separation", 6)
	vb.add_child(_res_chips)
	_res_label = UIKit.label("", 15)
	_res_label.visible = false
	vb.add_child(_res_label)
	_prog_label = UIKit.label("", 12, UIKit.C_MUTED)
	vb.add_child(_prog_label)

	var help_row := HBoxContainer.new()
	help_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_row.offset_left = 18
	help_row.offset_top = -38
	help_row.offset_right = 560
	help_row.offset_bottom = -12
	help_row.add_theme_constant_override("separation", 6)
	help_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(help_row)
	help_row.add_child(UIKit.keycap("WASD", 11))
	help_row.add_child(UIKit.label("Mover", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	help_row.add_child(UIKit.keycap(GameManager.describe_action("sprint"), 11))
	help_row.add_child(UIKit.label("Correr", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	help_row.add_child(UIKit.keycap(GameManager.describe_action("interact"), 11))
	help_row.add_child(UIKit.label("Interagir", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
	help_row.add_child(UIKit.keycap("Esc", 11))
	help_row.add_child(UIKit.label("Menu", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))

	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 12, 18, 9))
	_hint_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_panel.offset_left = 0
	_hint_panel.offset_right = 0
	_hint_panel.offset_top = -54
	_hint_panel.offset_bottom = -54
	_hint_panel.custom_minimum_size = Vector2(560, 0)
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hint_panel)
	_hint_label = UIKit.label("", 17, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(520, 0)
	_hint_panel.add_child(_hint_label)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_gold", 12, 18, 7))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_left = 0
	_prompt_panel.offset_right = 0
	_prompt_panel.offset_top = -114
	_prompt_panel.offset_bottom = -114
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_prompt_panel)
	_prompt_label = UIKit.label("", 17, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_prompt_panel.add_child(_prompt_label)

	# Painel de estação (modal com scroll seguro para 720p)
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 20
	add_child(_panel_layer)
	_panel_layer.add_child(UIKit.dim_rect(0.62))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.add_child(center)
	_station_panel = UIKit.panel()
	_station_panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(_station_panel)
	_panel_scroll = ScrollContainer.new()
	_panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_scroll.custom_minimum_size = Vector2(536, 200)
	_station_panel.add_child(_panel_scroll)
	_panel_box = VBoxContainer.new()
	_panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_box.add_theme_constant_override("separation", 11)
	_panel_scroll.add_child(_panel_box)
	_panel_layer.visible = false

	add_child(BalanceOverlay.new())

	# Menu da taverna (Esc)
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 30
	add_child(_menu_layer)
	_menu_layer.add_child(UIKit.dim_rect(0.62))
	var c2 := CenterContainer.new()
	c2.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(c2)
	_menu_panel = UIKit.panel()
	_menu_panel.custom_minimum_size = Vector2(390, 0)
	c2.add_child(_menu_panel)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(mvb)
	mvb.add_child(UIKit.label("Taverna", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_b_menu_back = UIKit.primary_button("Continuar", 20, 320)
	_b_menu_back.pressed.connect(_close_menu)
	mvb.add_child(_b_menu_back)
	mvb.add_child(UIKit.divider())
	var m_scroll := ScrollContainer.new()
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m_scroll.custom_minimum_size = Vector2(350, 360)
	mvb.add_child(m_scroll)
	var m_opts := VBoxContainer.new()
	m_opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_opts.add_theme_constant_override("separation", 8)
	m_scroll.add_child(m_opts)
	OptionsBuilder.add_options(m_opts)
	UIKit.fit_modal_scroll.call_deferred(m_scroll, m_opts, 380.0)
	mvb.add_child(UIKit.divider())
	var b_menu := UIKit.button("Menu principal", 18, 320)
	b_menu.pressed.connect(func(): GameManager.goto_menu())
	mvb.add_child(b_menu)
	_menu_layer.visible = false


func _process(delta: float) -> void:
	_flicker += delta
	var forge_lvl: int = SaveManager.get_value("forge_level")
	var t_lvl: int = SaveManager.get_tavern_level()
	var base_f: float = 0.16 if t_lvl <= 1 else 0.30
	_forge_light.energy = (base_f + forge_lvl * 0.45) * (0.9 + 0.1 * sin(_flicker * 11.0))
	var altar_lvl: int = SaveManager.get_value("altar_level")
	var base_a: float = 0.12 if t_lvl <= 1 else 0.22
	_altar_light.energy = (base_a + altar_lvl * 0.4) * (0.92 + 0.08 * sin(_flicker * 3.0))
	if _kitchen_light != null:
		_kitchen_light.energy = 0.52 * (0.92 + 0.08 * sin(_flicker * 8.5 + 1.2))
	if _hearth_light != null:
		var h_base: float = 0.92 if t_lvl <= 1 else 1.28
		_hearth_light.energy = h_base * (0.90 + 0.10 * sin(_flicker * 9.5 + 0.4))
	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	if _borin_rig != null:
		_borin_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	if _garrett_rig != null:
		_garrett_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	if _bard_rig != null:
		_bard_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	for prig in _patron_rigs:
		if prig != null and is_instance_valid(prig):
			(prig as CharacterRig2D).tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	var g_val: int = SaveManager.get_value("gold")
	var s_val: int = SaveManager.get_value("scrap")
	var x_val: int = SaveManager.get_value("xp")
	var r_val: int = SaveManager.get_value("relics")
	_res_label.text = "Ouro %d   ·   Sucata %d   ·   XP %d   ·   Relíquias %d" % [g_val, s_val, x_val, r_val]
	var res_key: String = "%d|%d|%d|%d" % [g_val, s_val, x_val, r_val]
	if _res_chips != null and res_key != _last_res_key:
		_last_res_key = res_key
		for c in _res_chips.get_children():
			c.queue_free()
		_res_chips.add_child(UIKit.stat_chip("gold", "Ouro %d" % g_val, UIKit.C_GOLD, 14))
		_res_chips.add_child(UIKit.stat_chip("shield", "Sucata %d" % s_val, UIKit.C_TEXT, 14))
		_res_chips.add_child(UIKit.stat_chip("star", "XP %d" % x_val, Color(0.55, 0.88, 1.0), 14))
		_res_chips.add_child(UIKit.stat_chip("trophy", "Relíquias %d" % r_val, Color(0.86, 0.56, 1.0), 14))
	var badge_y_bob: float = sin(_flicker * 4.5) * 4.0
	for bl in [_badge_forge, _badge_altar, _badge_board, _badge_relics]:
		if bl != null and bl.visible:
			bl.position.y = float(bl.get_meta("base_y", -72.0)) + badge_y_bob
	if _prog_label != null:
		var meal_id: String = String(SaveManager.data.get("active_meal", ""))
		var meal_txt: String = ("  ·  Refeição: " + String(MEALS[meal_id]["title"])) if (meal_id != "" and MEALS.has(meal_id)) else ""
		var g_id: String = String(SaveManager.data.get("active_glyph", ""))
		var g_txt: String = ("  ·  " + String(SaveManager.RELIC_GLYPHS[g_id]["title"])) if (g_id != "" and SaveManager.RELIC_GLYPHS.has(g_id)) else ""
		var tier_n: String = String(SaveManager.get_tavern_tier_def().get("name", ""))
		_prog_label.text = "Taverna Nv %d/5 (%s)  ·  Forja Nv %d (+%d%% dano)  ·  Altar Nv %d (+%d HP)%s%s" % [SaveManager.get_tavern_level(), tier_n, forge_lvl, forge_lvl * 10, altar_lvl, altar_lvl * 15, meal_txt, g_txt]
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
			if _menu_panel != null:
				UIKit.pop_in(_menu_panel, 0.96)
			if _b_menu_back != null:
				UIKit.safe_focus(_b_menu_back)


func _close_menu() -> void:
	_menu_layer.visible = false
	hero.input_locked = false


func _show_hint(text: String) -> void:
	_hint_label.text = text
	if _hint_panel != null:
		_hint_panel.visible = true
		_hint_panel.modulate.a = 1.0
	if _hint_tw != null and _hint_tw.is_running():
		_hint_tw.kill()
	_hint_tw = create_tween()
	_hint_tw.tween_interval(5.0)
	if _hint_panel != null:
		_hint_tw.tween_property(_hint_panel, "modulate:a", 0.0, 0.8)
		_hint_tw.tween_callback(func(): _hint_panel.visible = false)


func _make_station_badge(station: Interactable, y_off: float) -> Control:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.24, 0.16, 0.04, 0.96), UIKit.C_GOLD, 8, 1))
	pill.position = Vector2(-13, y_off)
	pill.custom_minimum_size = Vector2(26, 24)
	pill.z_index = 12
	pill.visible = false
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.set_meta("base_y", y_off)
	var lbl := UIKit.label("!", 17, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 3)
	pill.add_child(lbl)
	station.add_child(pill)
	return pill


func _refresh_station_badges() -> void:
	if _badge_forge != null:
		var fc: Dictionary = SaveManager.get_upgrade_cost("forge")
		_badge_forge.visible = not fc.is_empty() and SaveManager.can_afford(fc)
	if _badge_altar != null:
		var ac: Dictionary = SaveManager.get_upgrade_cost("altar")
		_badge_altar.visible = not ac.is_empty() and SaveManager.can_afford(ac)
	if _badge_board != null:
		var ready_claim: bool = false
		for c in SaveManager.get_contracts():
			if typeof(c) == TYPE_DICTIONARY and not bool(c.get("claimed", false)) and int(c.get("progress", 0)) >= int(c.get("target", 1)):
				ready_claim = true
				break
		_badge_board.visible = ready_claim
	if _badge_relics != null:
		var has_locked_glyph: bool = false
		for gid in SaveManager.RELIC_GLYPHS.keys():
			if not SaveManager.is_glyph_unlocked(String(gid)):
				has_locked_glyph = true
				break
		_badge_relics.visible = has_locked_glyph and SaveManager.get_value("relics") > 0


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
	_refresh_station_badges()


# ─── Estações ────────────────────────────────────────────────────────────────
func _open_station_panel(_hero: Node, station: String) -> void:
	_open_station = station
	hero.input_locked = true
	_rebuild_station_panel()
	_panel_layer.visible = true
	if _station_panel != null:
		UIKit.pop_in(_station_panel, 0.96)


func _close_station_panel() -> void:
	_open_station = ""
	_panel_layer.visible = false
	hero.input_locked = false
	_refresh_visuals()


func _rebuild_station_panel() -> void:
	for c in _panel_box.get_children():
		_panel_box.remove_child(c)
		c.queue_free()
	TavernPanels.build_station(self, _panel_box, _open_station)
	if _panel_scroll != null:
		UIKit.fit_modal_scroll.call_deferred(_panel_scroll, _panel_box, 510.0)


func _on_buy() -> void:
	var station: String = _open_station
	if station == "" or not SaveManager.purchase_upgrade(station):
		return
	AudioManager.play("purchase", 0.9, 0.0)
	_refresh_visuals()
	var node: Interactable = _forge if station == "forge" else _altar
	BurstFX.spawn(world, node.global_position + Vector2(0, -60), Color(1.0, 0.75, 0.3) if station == "forge" else Color(0.5, 0.85, 1.0), 110.0, 24, true, 0.7)
	_rebuild_station_panel()


func _on_renovate_tavern() -> void:
	if not SaveManager.upgrade_tavern():
		return
	AudioManager.play("level_up", 0.9, 0.0)
	_close_station_panel()
	GameManager.goto_tavern()


func _on_door(_h: Node) -> void:
	_open_station_panel(_h, "door")


func enter_dungeon_now(mode: String = "") -> void:
	if mode != "":
		SaveManager.data["preferred_mode"] = mode
		SaveManager.save_game()
	_close_station_panel()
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

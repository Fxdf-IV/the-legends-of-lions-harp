# scripts/tavern/tavern.gd
# Taverna Lion's Harp: cômodo navegável com Forja, Altar e porta para a dungeon.
# Compras persistem (SaveManager) e mudam o ambiente: fogo da forja e brilho do altar.
extends Node2D

const ROOM: Rect2 = Rect2(0, 0, 1600, 960)
const WALL_H: float = 150.0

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
var _borin: Interactable
var _garrett: Interactable
var _bard: Interactable
var _borin_rig: CharacterRig2D
var _garrett_rig: CharacterRig2D
var _bard_rig: CharacterRig2D
var _forge_light: PointLight2D
var _altar_light: PointLight2D
var _kitchen_light: PointLight2D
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
	if SaveManager.get_value("runs") == 0:
		var hname0: String = String(RunData.get_hero_meta(String(SaveManager.data.get("selected_hero", "azlan"))).get("name", "Azlan"))
		_show_hint("Bem-vindo à Lion's Harp, %s. Teste combos no Boneco de Treino ou use a porta ao norte." % hname0)
	else:
		_show_hint("De volta à taverna. Gaste ouro/sucata/XP, ou treine combos e trocas [1/2/3] no Boneco.")


func _build_room() -> void:
	EnvUtil.add_world_environment(self, 0.12, 0.62, 1.18)
	EnvUtil.add_hd2d_tilt_shift(self, 0.55)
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
	_build_trophy_wall()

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

	# Cozinha do Taverneiro (perto do balcão noroeste) — refeições pagas em Ouro
	_kitchen = Interactable.create(world, Vector2(218, 252), MapBuilder.sprite_tex("table"), "Cozinha do Taverneiro", 1.0, 26.0)
	_kitchen.sprite.modulate = Color(1.0, 0.8, 0.52)
	_kitchen.interact_radius = 110.0
	_kitchen.interacted.connect(_open_station_panel.bind("kitchen"))
	_kitchen_light = LightUtil.make_light(Color(1.0, 0.62, 0.28), 0.5, 2.4)
	_kitchen_light.position = Vector2(0, -46)
	_kitchen.add_child(_kitchen_light)
	PixelFX.spawn(_kitchen, "brazier", Vector2(0, -24), {"loop": true, "scale": Vector2(0.4, 0.4), "modulate": Color(1.2, 1.0, 0.85), "z_index": 2})

	# Mural de Contratos (parede nordeste) — objetivos opcionais por run
	_board = Interactable.create(world, Vector2(1040, 172), _build_board_texture(), "Mural de Contratos", 1.0, 0.0)
	_board.interact_radius = 100.0
	_board.interacted.connect(_open_station_panel.bind("board"))

	# Crônica da Harpa (nordeste livre) — Histórico de Runs, Bestiário e Fragmentos de Lore
	_chronicle = Interactable.create(world, Vector2(1340, 260), MapBuilder.sprite_tex("table"), "Crônica da Harpa (Histórico · Bestiário · Lore)", 0.95, 24.0)
	_chronicle.sprite.modulate = Color(0.76, 0.88, 1.0)
	_chronicle.interact_radius = 100.0
	_chronicle.interacted.connect(_open_station_panel.bind("chronicle"))
	var cl_l: PointLight2D = LightUtil.make_light(Color(0.65, 0.88, 1.0), 0.55, 2.0)
	cl_l.position = Vector2(0, -40)
	_chronicle.add_child(cl_l)

	# Quarto do Herói (centro-norte oeste) — Escolha entre Azlan e Lyra (Arcanista)
	_hero_room = Interactable.create(world, Vector2(540, 250), MapBuilder.sprite_tex("table"), "Quarto do Herói (Trocar Herói)", 0.95, 24.0)
	_hero_room.sprite.modulate = Color(0.86, 0.78, 1.05)
	_hero_room.interact_radius = 100.0
	_hero_room.interacted.connect(_open_station_panel.bind("hero_room"))
	var hl: PointLight2D = LightUtil.make_light(Color(0.62, 0.72, 1.0), 0.55, 2.0)
	hl.position = Vector2(0, -40)
	_hero_room.add_child(hl)

	# NPCs vivos: Ferreiro Borin (Forja) e Taverneiro Garrett (balcão)
	_borin = Interactable.create(world, Vector2(385, 445), _build_npc_texture(Color(0.62, 0.46, 0.34), Color(0.18, 0.15, 0.13), Color(0.42, 0.30, 0.22), Color(0.30, 0.20, 0.14)), "Falar com Borin", 1.0, 16.0)
	_borin.interact_radius = 90.0
	_borin.interacted.connect(_talk_to_borin)
	_borin_rig = _attach_npc_rig(_borin)

	_garrett = Interactable.create(world, Vector2(170, 212), _build_npc_texture(Color(0.86, 0.68, 0.56), Color(0.48, 0.30, 0.10), Color(0.24, 0.32, 0.22), Color(0.58, 0.46, 0.28)), "Falar com Garrett", 1.0, 16.0)
	_garrett.interact_radius = 90.0
	_garrett.interacted.connect(_talk_to_garrett)
	_garrett_rig = _attach_npc_rig(_garrett)

	# Bardo Orfeo (sob o brasão da Harpa do Leão) e Mercado de Caravana (rotativo a cada 3 runs)
	_bard = Interactable.create(world, Vector2(610, 195), _build_npc_texture(Color(0.88, 0.72, 0.58), Color(0.62, 0.24, 0.28), Color(0.45, 0.24, 0.58), Color(0.85, 0.68, 0.28)), "Ouvir Orfeo (Bardo)", 1.0, 16.0)
	_bard.interact_radius = 95.0
	_bard.interacted.connect(_talk_to_bard)
	_bard_rig = _attach_npc_rig(_bard)

	_caravan = Interactable.create(world, Vector2(1060, 740), MapBuilder.sprite_tex("chest_closed"), "Mercado de Caravana (Rotativo)", 0.95, 22.0)
	_caravan.sprite.modulate = Color(0.65, 0.98, 0.78)
	_caravan.interact_radius = 100.0
	_caravan.interacted.connect(_open_station_panel.bind("caravan"))
	var car_l: PointLight2D = LightUtil.make_light(Color(0.55, 0.95, 0.72), 0.62, 2.1)
	car_l.position = Vector2(0, -34)
	_caravan.add_child(car_l)

	# Relicário da Harpa (nordeste-centro) — Desbloqueia e equipa Glifos usando Relíquias do Portal de Desafio
	_relic_shrine = Interactable.create(world, Vector2(1170, 320), MapBuilder.sprite_tex("altar_2"), "Relicário da Harpa (Glifos)", 0.85, 22.0)
	_relic_shrine.sprite.modulate = Color(0.90, 0.64, 1.0)
	_relic_shrine.interact_radius = 100.0
	_relic_shrine.interacted.connect(_open_station_panel.bind("relics"))
	var rel_l: PointLight2D = LightUtil.make_light(Color(0.84, 0.52, 1.0), 0.72, 2.2)
	rel_l.position = Vector2(0, -36)
	_relic_shrine.add_child(rel_l)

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

	hero = _spawn_selected_hero(Vector2(800, 600))


func _spawn_selected_hero(pos: Vector2) -> HeroBase:
	var h_id: String = String(SaveManager.data.get("selected_hero", "azlan"))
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
	if not hero_id in ["azlan", "mage", "rogue", "paladin", "cleric"]:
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
	var hlabel: String = "Lyra (Arcanista)" if hero_id == "mage" else ("Kael (Rogue)" if hero_id == "rogue" else ("Aldric (Paladino)" if hero_id == "paladin" else ("Elara (Clériga)" if hero_id == "cleric" else "Azlan (Leonino)")))
	_show_hint("Herói selecionado: %s. Teste suas armas/skills no Boneco de Treino!" % hlabel)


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


func _attach_npc_rig(it: Interactable) -> CharacterRig2D:
	it.sprite.visible = false
	var p := CharacterAnimProfile.new()
	p.sprite_scale = 1.0
	p.shadow_radius = 16.0
	p.shadow_alpha = 0.4
	p.default_cols = 1
	p.direction_mode = "1dir_flip"
	p.idle_breath_amp = 0.015
	p.idle_breath_speed = 1.6
	p.spring_stiffness = 260.0
	p.spring_damping = 14.0
	var rig := CharacterRig2D.new()
	it.add_child(rig)
	rig.setup(p)
	rig.add_static_sprite("idle", it.sprite.texture)
	if rig.sprite != null:
		rig.sprite.play("idle")
		rig.sync_frame_anchor()
	return rig


func _build_npc_texture(skin: Color, hair: Color, shirt: Color, trim: Color) -> ImageTexture:
	var w: int = 30
	var h: int = 58
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Botas
	for y in range(50, 56):
		for x in range(9, 21):
			img.set_pixel(x, y, trim)
	# Pernas
	for y in range(38, 50):
		for x in range(10, 14):
			img.set_pixel(x, y, trim.darkened(0.2))
		for x in range(16, 20):
			img.set_pixel(x, y, trim.darkened(0.2))
	# Torso + braços
	for y in range(18, 38):
		for x in range(7, 23):
			if x < 9 or x > 20:
				img.set_pixel(x, y, skin if y > 30 else shirt)
			else:
				img.set_pixel(x, y, shirt)
	# Cabeça
	var cx: float = 15.0
	var cy: float = 10.0
	for y in range(3, 18):
		for x in range(7, 24):
			if Vector2(x - cx, y - cy).length() <= 7.2:
				img.set_pixel(x, y, skin)
	# Cabelo
	for y in range(3, 9):
		for x in range(7, 24):
			if Vector2(x - cx, y - cy).length() <= 7.2 and y < 8:
				img.set_pixel(x, y, hair)
	return ImageTexture.create_from_image(img)


func _build_board_texture() -> ImageTexture:
	var w: int = 96
	var h: int = 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wood := Color(0.42, 0.28, 0.17)
	var wood_dark := Color(0.28, 0.18, 0.11)
	var parchment := Color(0.82, 0.74, 0.56)
	var nail := Color(0.55, 0.52, 0.48)
	for y in range(4, 68):
		for x in range(2, 94):
			img.set_pixel(x, y, wood if (x + y) % 11 != 0 else wood_dark)
	for i in range(3):
		var px: int = 10 + i * 28
		for y in range(12, 56):
			for x in range(px, px + 22):
				img.set_pixel(x, y, parchment)
		img.set_pixel(px + 11, 10, nail)
	return ImageTexture.create_from_image(img)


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
		line = "Garrett: Ainda não trouxe nenhuma vitória para casa, hã? A Cozinha está sempre aberta."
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
		line = "Orfeo: Passos silenciosos nas sombras, Kael! Já compus baladas sobre suas adagas."
	elif cur_h == "mage":
		line = "Orfeo: As cordas da Harpa ressoam com o Fluxo Arcano de Lyra."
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
		["boss", "Zumbi Elite", 315.0, Color(0.75, 0.35, 1.0)],
		["armored_knight", "Cavaleiro Couraçado", 495.0, Color(0.4, 0.82, 1.0)],
		["plague_lord", "Senhor da Peste", 950.0, Color(0.45, 0.95, 0.35)],
	]
	for d in defs:
		var bid: String = String(d[0])
		var title: String = String(d[1])
		var px: float = float(d[2])
		var col: Color = d[3]
		var kills: int = int(bestiary.get(bid, 0))
		var unlocked: bool = kills > 0
		var sp := Sprite2D.new()
		sp.texture = _build_trophy_texture(col, unlocked)
		sp.position = Vector2(px, 66.0)
		sp.z_index = -15
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sp)
		if unlocked:
			var tl: PointLight2D = LightUtil.make_light(col, 0.42, 1.1)
			tl.position = Vector2(0, 8)
			sp.add_child(tl)
		_trophies.append({"id": bid, "title": title, "unlocked": unlocked, "kills": kills, "sprite": sp})


func _build_trophy_texture(accent: Color, unlocked: bool) -> ImageTexture:
	var w: int = 40
	var h: int = 46
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var frame := Color(0.46, 0.34, 0.18) if unlocked else Color(0.24, 0.20, 0.18)
	var bg := Color(0.20, 0.14, 0.10) if unlocked else Color(0.11, 0.10, 0.11)
	var emblem := accent if unlocked else Color(0.22, 0.22, 0.24, 0.65)
	for y in range(2, h - 2):
		for x in range(3, w - 3):
			var border: bool = x <= 5 or x >= w - 6 or y <= 4 or y >= h - 5
			img.set_pixel(x, y, frame if border else bg)
	var cx: float = w * 0.5
	var cy: float = h * 0.48
	for y in range(10, h - 10):
		for x in range(8, w - 8):
			var dist: float = Vector2(x - cx, y - cy).length()
			if dist <= 10.5:
				var c: Color = emblem.lightened(0.25) if (unlocked and dist <= 5.5) else emblem
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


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
	if _kitchen_light != null:
		_kitchen_light.energy = 0.52 * (0.92 + 0.08 * sin(_flicker * 8.5 + 1.2))
	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	if _borin_rig != null:
		_borin_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	if _garrett_rig != null:
		_garrett_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	if _bard_rig != null:
		_bard_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, 0.0, Color.WHITE, Color(1, 1, 1, 0), flashes_on, 1.0)
	_res_label.text = "◆ Ouro %d   ·   ⚙ Sucata %d   ·   ★ XP %d   ·   ✦ Relíquias %d" % [SaveManager.get_value("gold"), SaveManager.get_value("scrap"), SaveManager.get_value("xp"), SaveManager.get_value("relics")]
	if _prog_label != null:
		var meal_id: String = String(SaveManager.data.get("active_meal", ""))
		var meal_txt: String = ("  ·  Refeição: " + String(MEALS[meal_id]["title"])) if (meal_id != "" and MEALS.has(meal_id)) else ""
		var g_id: String = String(SaveManager.data.get("active_glyph", ""))
		var g_txt: String = ("  ·  " + String(SaveManager.RELIC_GLYPHS[g_id]["title"])) if (g_id != "" and SaveManager.RELIC_GLYPHS.has(g_id)) else ""
		_prog_label.text = "Forja Nv %d (+%d%% dano)  ·  Altar Nv %d (+%d HP)%s%s" % [forge_lvl, forge_lvl * 10, altar_lvl, altar_lvl * 15, meal_txt, g_txt]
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
	if station == "kitchen":
		_build_kitchen_panel()
		return
	if station == "board":
		_build_board_panel()
		return
	if station == "chronicle":
		_build_chronicle_panel()
		return
	if station == "hero_room":
		_build_hero_room_panel()
		return
	if station == "caravan":
		_build_caravan_panel()
		return
	if station == "relics":
		_build_relic_shrine_panel()
		return
	if station == "door":
		_build_door_panel()
		return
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


func _build_kitchen_panel() -> void:
	_panel_box.add_child(UIKit.label("Cozinha do Taverneiro", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_panel_box.add_child(UIKit.label("Compre uma refeição em Ouro para fortalecer a próxima run.", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var active_meal: String = String(SaveManager.data.get("active_meal", ""))
	if active_meal != "" and MEALS.has(active_meal):
		_panel_box.add_child(UIKit.label("Refeição ativa: %s" % String(MEALS[active_meal]["title"]), 17, Color(0.55, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 3))
	var gold_now: int = SaveManager.get_value("gold")
	for meal_id in ["stew", "mead", "bread"]:
		var m: Dictionary = MEALS[meal_id]
		var cost: int = int(m["cost"])
		var is_active: bool = meal_id == active_meal
		var b := UIKit.button("%s (%d Ouro)" % [m["title"], cost], 17, 420)
		b.disabled = is_active or gold_now < cost
		b.pressed.connect(func():
			if SaveManager.buy_meal(meal_id, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(world, _kitchen.global_position + Vector2(0, -48), Color(1.0, 0.72, 0.3), 85.0, 18, true, 0.5)
				_rebuild_station_panel()
		)
		_panel_box.add_child(b)
		_panel_box.add_child(UIKit.label(String(m["desc"]), 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var close := UIKit.button("Fechar [Esc]", 18, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)


func _build_board_panel() -> void:
	_panel_box.add_child(UIKit.label("Mural de Contratos", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_panel_box.add_child(UIKit.label("Cumpra objetivos opcionais na dungeon e resgate recompensas.", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var contracts: Array = SaveManager.get_contracts()
	for c in contracts:
		var cid: String = String(c.get("id", ""))
		var prog: int = int(c.get("progress", 0))
		var target: int = int(c.get("target", 1))
		var claimed: bool = bool(c.get("claimed", false))
		var done: bool = prog >= target and not claimed
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_panel_box.add_child(row)
		var info := UIKit.label("%s\nProgresso: %d/%d  ·  +%d Ouro · +%d Sucata" % [String(c.get("title", "")), prog, target, int(c.get("reward_gold", 0)), int(c.get("reward_scrap", 0))], 14, Color(0.55, 1.0, 0.65) if done else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var btn := UIKit.button("Resgatar" if done else ("Pago" if claimed else "Em aberto"), 15, 120)
		btn.disabled = not done
		btn.pressed.connect(func():
			if SaveManager.claim_contract(cid):
				AudioManager.play("purchase", 0.9, 0.0)
				_rebuild_station_panel()
		)
		row.add_child(btn)
	var close := UIKit.button("Fechar [Esc]", 18, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)


func _build_chronicle_panel() -> void:
	_panel_box.add_child(UIKit.label("Crônica da Harpa", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	_panel_box.add_child(tabs)
	for pair in [["history", "Histórico"], ["bestiary", "Bestiário"], ["lore", "Lore"], ["achievements", "Conquistas"]]:
		var tid: String = String(pair[0])
		var tb := UIKit.button(String(pair[1]), 15, 140)
		tb.disabled = (_chronicle_tab == tid)
		tb.pressed.connect(func():
			_chronicle_tab = tid
			_rebuild_station_panel()
		)
		tabs.add_child(tb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 260)
	_panel_box.add_child(scroll)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vb)

	match _chronicle_tab:
		"history":
			var hist: Array = SaveManager.data.get("run_history", [])
			if hist.is_empty():
				list_vb.add_child(UIKit.label("Nenhuma incursão registrada ainda. Entre pela porta norte!", 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
			else:
				for item in hist:
					if typeof(item) != TYPE_DICTIONARY:
						continue
					var tag: String = "EXTRAÇÃO" if bool(item.get("extracted", false)) else ("VITÓRIA" if bool(item.get("victory", false)) else "DERROTA")
					var col: Color = Color(0.45, 0.95, 1.0) if bool(item.get("extracted", false)) else (UIKit.C_GOLD if bool(item.get("victory", false)) else UIKit.C_RED)
					var mode_label: String = "Demo 15m" if String(item.get("mode", "short")) == "demo" else "Curta 5:30"
					var row_txt: String = "%s · %s · Tempo %s · Nv %d · %d abates · %d chefes" % [
						tag, mode_label, UIKit.format_time(float(item.get("time", 0.0))),
						int(item.get("level", 1)), int(item.get("kills", 0)), int(item.get("bosses", 0)),
					]
					list_vb.add_child(UIKit.label(row_txt, 14, col, HORIZONTAL_ALIGNMENT_LEFT, 1))
		"bestiary":
			var bst: Dictionary = SaveManager.data.get("bestiary", {})
			var notes: Dictionary = {
				"common": "Horda lenta com windup curto.",
				"runner": "Flanqueador rápido; puna no dash.",
				"ranged": "Mantém distância e dispara orbes.",
				"shielded": "Escudo frontal bloqueia 60%: flanqueie!",
				"charger": "Telegrafa investida em linha reta.",
				"summoner": "Mantém distância e invoca lacaios.",
				"bomber": "Corre e detona ao colidir ou morrer.",
				"elite": "Resiste a empurrão e derruba ouro.",
				"boss": "1º Chefe: slam circular + evocação.",
				"armored_knight": "2º Chefe: armadura pesada e saltos.",
				"plague_lord": "3º Chefe: orbes venenosos e fúria.",
			}
			for tid in Enemy.TYPES.keys():
				var def: Dictionary = Enemy.TYPES[tid]
				var count: int = int(bst.get(tid, 0))
				var col: Color = UIKit.C_TEXT if count > 0 else UIKit.C_MUTED
				var txt: String = "%s — %d abates\n   %s" % [String(def.get("name", tid)), count, String(notes.get(tid, ""))]
				var lbl := UIKit.label(txt, 14, col, HORIZONTAL_ALIGNMENT_LEFT, 1)
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				list_vb.add_child(lbl)
		"lore":
			var unlocked: Array = SaveManager.data.get("lore_fragments", [])
			for entry in SaveManager.LORE_CODEX:
				var lid: String = String(entry["id"])
				var has_it: bool = lid in unlocked
				var title_s: String = "%s (%s)" % [String(entry["title"]), String(entry["subtitle"])] if has_it else "??? — Fragmento ainda oculto na Dungeon"
				var body_s: String = String(entry["body"]) if has_it else "Examine o altar de Lore ao sul da arena durante uma run."
				var t_lbl := UIKit.label(title_s, 15, UIKit.C_GOLD if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2)
				list_vb.add_child(t_lbl)
				var b_lbl := UIKit.label(body_s, 13, UIKit.C_TEXT if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
				b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				list_vb.add_child(b_lbl)
		"achievements":
			var achs: Array = SaveManager.data.get("achievements", [])
			for aentry in SaveManager.ACHIEVEMENTS:
				var aid: String = String(aentry["id"])
				var done: bool = aid in achs
				var prefix: String = "✓ " if done else "○ "
				var acol: Color = UIKit.C_GOLD if done else UIKit.C_MUTED
				var albl := UIKit.label("%s%s — %s" % [prefix, String(aentry["title"]), String(aentry["desc"])], 14, acol, HORIZONTAL_ALIGNMENT_LEFT, 1)
				albl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				list_vb.add_child(albl)

	var close := UIKit.button("Fechar [Esc]", 18, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)


func _build_hero_room_panel() -> void:
	_panel_box.add_child(UIKit.label("Quarto do Herói", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_panel_box.add_child(UIKit.label("Escolha qual herói entrará na Dungeon:", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var cur: String = String(SaveManager.data.get("selected_hero", "azlan"))
	var heroes: Array = [
		["azlan", "Azlan — Leonino Fighter", "FOR / DEX · Espada, Machado, Lança · Passo do Predador · Forma Bestial"],
		["mage", "Lyra — Arcanista", "INT / WIS · Cajado, Tomo, Orbe · Blink Arcano · Chuva de Meteoros"],
		["rogue", "Kael — Assassino de Sombras", "DEX / FOR · Adagas, Arco, Besta · Passo de Sombra (2×) · X-Strike"],
		["paladin", "Aldric — Bastião Sagrado", "FOR / CON · Maça, Martelo, Lança · Investida de Escudo · Santuário Inviolável"],
		["cleric", "Elara — Oráculo de Luz", "WIS / CHA · Chama Sagrada, Raio Guiado, Maça · Passo Etéreo · Intervenção Divina"],
	]
	for hdef in heroes:
		var hid: String = String(hdef[0])
		var active: bool = cur == hid
		var b := UIKit.button(("%s  [ATIVO]" % String(hdef[1])) if active else String(hdef[1]), 18, 460)
		b.disabled = active
		b.pressed.connect(func():
			select_hero(hid)
			AudioManager.play("purchase", 0.85, 0.0)
			_rebuild_station_panel()
		)
		_panel_box.add_child(b)
		var dl := UIKit.label(String(hdef[2]), 13, UIKit.C_TEXT if active else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(460, 0)
		_panel_box.add_child(dl)
	var close := UIKit.button("Fechar [Esc]", 18, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)


func _build_relic_shrine_panel() -> void:
	_panel_box.add_child(UIKit.label("Relicário da Harpa", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var relics_n: int = SaveManager.get_value("relics")
	var active_g: String = String(SaveManager.data.get("active_glyph", ""))
	_panel_box.add_child(UIKit.label("Relíquias disponíveis: ✦ %d (obtidas no Portal de Desafio)." % relics_n, 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	for gid in SaveManager.RELIC_GLYPHS.keys():
		var gdef: Dictionary = SaveManager.RELIC_GLYPHS[gid]
		var unlocked: bool = SaveManager.is_glyph_unlocked(gid)
		var equipped: bool = unlocked and active_g == gid
		var cost: int = int(gdef.get("cost", 1))
		var title_s: String = "%s — [ATIVO]" % String(gdef["title"]) if equipped else ("%s — Equipar" % String(gdef["title"]) if unlocked else "%s (Desbloquear: ✦ %d)" % [String(gdef["title"]), cost])
		var b := UIKit.button(title_s, 16, 460)
		b.disabled = equipped or (not unlocked and relics_n < cost)
		b.pressed.connect(func():
			if unlocked:
				SaveManager.equip_glyph(gid)
			else:
				SaveManager.unlock_glyph(gid)
			AudioManager.play("purchase", 0.85, 0.0)
			_rebuild_station_panel()
		)
		_panel_box.add_child(b)
		var dl := UIKit.label(String(gdef["desc"]), 13, UIKit.C_TEXT if equipped else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(460, 0)
		_panel_box.add_child(dl)
	var close_r := UIKit.button("Fechar [Esc]", 18, 200)
	close_r.pressed.connect(_close_station_panel)
	_panel_box.add_child(close_r)


func _build_caravan_panel() -> void:
	_panel_box.add_child(UIKit.label("Mercado de Caravana", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var runs_done: int = SaveManager.get_value("runs")
	var next_rot: int = 3 - (runs_done % 3)
	_panel_box.add_child(UIKit.label("Estoque rotativo da caravana (muda em %d run(s))." % next_rot, 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var active_c: String = String(SaveManager.data.get("caravan_buff", ""))
	if active_c != "":
		_panel_box.add_child(UIKit.label("Item preparado para a próxima run: %s" % active_c, 15, Color(0.55, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 2))
	var gold_now: int = SaveManager.get_value("gold")
	for item in SaveManager.get_caravan_offers():
		var iid: String = String(item["id"])
		var cost: int = int(item["cost"])
		var b := UIKit.button("%s (%d Ouro)" % [String(item["title"]), cost], 16, 440)
		b.disabled = (iid == active_c) or gold_now < cost
		b.pressed.connect(func():
			if SaveManager.buy_caravan_item(iid, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(world, _caravan.global_position + Vector2(0, -32), Color(0.55, 0.95, 0.72), 80.0, 16, true, 0.45)
				_rebuild_station_panel()
		)
		_panel_box.add_child(b)
		_panel_box.add_child(UIKit.label(String(item["desc"]), 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var close_c := UIKit.button("Fechar [Esc]", 18, 200)
	close_c.pressed.connect(_close_station_panel)
	_panel_box.add_child(close_c)


func _build_door_panel() -> void:
	_panel_box.add_child(UIKit.label("Partir para a Dungeon", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	_panel_box.add_child(UIKit.label("Escolha o formato e o bioma da incursão:", 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var pref_b: int = clampi(int(SaveManager.data.get("preferred_biome", -1)), -1, 2)
	var b_names := {-1: "Aleatório", 0: "Cripta Sombria", 1: "Colunas Gélidas", 2: "Catacumbas da Peste"}
	var b_bio := UIKit.button("Bioma: %s (Alternar)" % String(b_names.get(pref_b, "Aleatório")), 16, 430)
	b_bio.pressed.connect(func():
		var cur_b: int = clampi(int(SaveManager.data.get("preferred_biome", -1)), -1, 2)
		var next_b: int = -1 if cur_b >= 2 else (cur_b + 1)
		SaveManager.data["preferred_biome"] = next_b
		SaveManager.save_game()
		AudioManager.play("ui_click", 0.75, 0.0)
		_rebuild_station_panel()
	)
	_panel_box.add_child(b_bio)
	var b_demo := UIKit.button("Demo 15 min (3 Chefes · Kit Nv 3)", 18, 430)
	b_demo.pressed.connect(func(): enter_dungeon_now("demo"))
	_panel_box.add_child(b_demo)
	var b_short := UIKit.button("Run Curta 5:30 (1 Chefe · Treino rápido)", 18, 430)
	b_short.pressed.connect(func(): enter_dungeon_now("short"))
	_panel_box.add_child(b_short)
	var b_endless := UIKit.button("Modo Infinito (Chefes sem fim · Escalando)", 18, 430)
	b_endless.pressed.connect(func(): enter_dungeon_now("endless"))
	_panel_box.add_child(b_endless)
	var close := UIKit.button("Cancelar [Esc]", 17, 200)
	close.pressed.connect(_close_station_panel)
	_panel_box.add_child(close)
	b_demo.grab_focus.call_deferred()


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

# scripts/dungeon/dungeon.gd
# Run de 5–8 minutos: arena, diretor de encontros, XP/level up, fonte, baú, chefe e resultado.
# Pacing (GDD v3.0, seção 13.0): 1º minuto ensina movimento/dash; armas e infusões depois;
# chefe aos 5:30 de combate; vitória ao derrotá-lo. Pausas não contam no relógio.
extends Node2D

const ARENA: Rect2 = Rect2(0, 0, 2560, 1664)
const WALL: float = 64.0
const BOSS_TIME: float = 330.0
const MAX_PICKUPS: int = 260

var arena_preset: int = -1
var biome_name: String = "Cripta Sombria"
var boss_time: float = BOSS_TIME
var boss_schedule: Array = []
var boss_index: int = 0
var _endless_cycle: int = 0
var _last_kit_upgraded: String = ""

var world: Node2D
var hero: HeroBase
var hud: GameHUD
var _choice: ChoiceScreen
var _pause: PauseMenu
var _result: ResultScreen

var _inner: Rect2
var _block_rects: Array = []
var _pillars: Array = []
var _torches: Array = []
var _fountain: Interactable
var _chest: Interactable
var _lore_stone: Interactable = null
var _extraction_portal: Interactable = null
var _cursed_altar: Interactable = null
var _challenge_portal: Interactable = null
var _biome_shrine: Interactable = null
var _biome_hazard_t: float = 16.0
var _traps: Array = []
var _current_lore_def: Dictionary = {}
var nav_grid: ArenaGridNav = null


class RunicTrap extends Node2D:
	var _armed: bool = true
	var _cooldown: float = 0.0
	var _windup: float = 0.0
	var _pulse: float = 0.0

	func _ready() -> void:
		z_index = -3

	func _process(delta: float) -> void:
		_pulse += delta
		if not _armed:
			_cooldown -= delta
			if _cooldown <= 0.0:
				_armed = true
			queue_redraw()
			return
		if _windup > 0.0:
			_windup -= delta
			if _windup <= 0.0:
				_trigger()
			queue_redraw()
			return
		var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
		if hero != null and is_instance_valid(hero) and not (hero.has_method("is_dead") and hero.is_dead()):
			var d: float = global_position.distance_to(hero.global_position)
			if d < 32.0:
				_windup = 0.38
				Telegraph.spawn_circle(get_parent(), global_position, 52.0, 0.38, Color(1.0, 0.32, 0.25))
				AudioManager.play("telegraph", 0.55, 0.08)
			elif d < 140.0 or RunData.get_attribute("WIS") >= 3:
				queue_redraw()

	func _trigger() -> void:
		_armed = false
		_cooldown = 25.0
		HazardZone.spawn(get_parent(), global_position, 52.0, 1.8, 12.0, 0.55, Color(1.0, 0.35, 0.22), true)
		BurstFX.spawn(get_parent(), global_position, Color(1.0, 0.35, 0.22), 54.0, 12, true, 0.35)

	func _draw() -> void:
		if not _armed:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
			draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 16, Color(0.35, 0.35, 0.42, 0.25), 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var wis_high: bool = RunData.get_attribute("WIS") >= 3
		var near: bool = false
		if is_inside_tree():
			var h: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
			near = h != null and is_instance_valid(h) and global_position.distance_to(h.global_position) < 120.0
		var alpha: float = 0.88 if (_windup > 0.0 or wis_high) else (0.45 if near else 0.14)
		var pulse_c: float = 0.8 + 0.2 * sin(_pulse * 4.0)
		var col := Color(1.0, 0.34 * pulse_c, 0.24, alpha)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 20, col, 2.2)
		draw_circle(Vector2.ZERO, 10.0, Color(1.0, 0.28, 0.20, alpha * 0.45))
		if wis_high:
			draw_arc(Vector2.ZERO, 34.0, _pulse, _pulse + PI, 12, Color(0.55, 0.92, 1.0, 0.65), 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
var _merchant: Interactable = null
var _merchant_timer: float = 0.0
var _merchant_times: Array = []
var _merchant_idx: int = 0
var _invasion_time: float = 210.0
var _invasion_done: bool = false
var _invader_ref: Enemy = null
var _fountain_cd: float = 0.0
var bounty_active: bool = false
var bounty_kills: int = 0
var bounty_target: int = 10
var bounty_time_left: float = 0.0
var _bounty_done: bool = false
var _bounty_time: float = 145.0
var challenge_active: bool = false
var challenge_kills: int = 0
var challenge_target: int = 5
var challenge_time_left: float = 0.0

var _modal: int = 0
var _menu_open: bool = false
var _running: bool = false
var _ending: bool = false
var _pending_levels: int = 0
var _choice_mode: String = ""
var _current_offers: Array = []

var _spawn_t: float = 1.0
var _elite_t: float = 70.0
var _boss: BossZombieElite = null
var _boss_spawned: bool = false
var _hints_done: Dictionary = {}
var _flicker_t: float = 0.0
var _cm: CanvasModulate
var _fog: ColorRect

# Luz ambiente acompanha o ritmo da run: começa fria, escurece rumo ao chefe e pulsa durante a luta
const CM_START: Color = Color(0.46, 0.45, 0.56)
const CM_TENSE: Color = Color(0.39, 0.37, 0.49)
const CM_BOSS: Color = Color(0.44, 0.34, 0.45)
const CM_VICTORY: Color = Color(0.52, 0.48, 0.52)


func _ready() -> void:
	add_to_group("dungeon")
	GameManager.start_run()
	if arena_preset < 0:
		var pref_b: int = int(SaveManager.data.get("preferred_biome", -1))
		arena_preset = pref_b if (pref_b >= 0 and pref_b <= 2) else (randi() % 3)
	var bdef: Dictionary = DungeonBiomes.get_def(arena_preset)
	biome_name = String(bdef.get("name", "Cripta Sombria"))
	var h_iv: float = float(bdef.get("hazard_interval", 0.0))
	_biome_hazard_t = h_iv if h_iv > 0.0 else 9999.0
	RunData.biome_name = biome_name
	_endless_cycle = 0
	if RunData.run_mode == "demo":
		boss_schedule = [
			{"time": 300.0, "type": "boss"},
			{"time": 600.0, "type": "armored_knight"},
			{"time": 900.0, "type": "plague_lord"},
		]
		_merchant_times = [420.0, 720.0]
		_invasion_time = 480.0
		_bounty_time = 145.0
	elif RunData.run_mode == "endless":
		boss_schedule = [
			{"time": 180.0, "type": "boss"},
			{"time": 360.0, "type": "armored_knight"},
			{"time": 540.0, "type": "plague_lord"},
		]
		_merchant_times = [150.0, 330.0, 510.0, 690.0]
		_invasion_time = 240.0
		_bounty_time = 120.0
	else:
		boss_schedule = [{"time": BOSS_TIME, "type": "boss"}]
		_merchant_times = [160.0]
		_invasion_time = 210.0
		_bounty_time = 130.0
	boss_index = 0
	boss_time = float(boss_schedule[0]["time"])
	_inner = ARENA.grow(-WALL)
	_build_world()
	_spawn_hero()
	_build_ui()
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.hero_died.connect(_on_hero_died)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.plasma_activated.connect(_on_plasma)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.ultimate_charge_changed.connect(_on_ult_charge)
	EventBus.auto_pause_requested.connect(_on_auto_pause)
	AudioManager.set_boss_music(false)
	AudioManager.set_music_muffled(false)
	AudioManager.play_music("music_dungeon")
	_open_kit_choice()


# ─── Construção do cenário ───────────────────────────────────────────────────
func _build_world() -> void:
	EnvUtil.add_world_environment(self, 0.12, 0.62, 1.18)
	EnvUtil.add_hd2d_tilt_shift(self, 0.75)
	EnvUtil.add_atmospheric_vignette(self, 0.36)

	_cm = CanvasModulate.new()
	_cm.color = CM_START
	add_child(_cm)

	# Piso com normal map e variação de lajotas conforme bioma (extraído para DungeonBiomes)
	var bdef: Dictionary = DungeonBiomes.get_def(arena_preset)
	var blay: Dictionary = DungeonBiomes.get_layout(arena_preset)
	var floor_tint: Color = bdef["floor_tint"]
	var tile_tint: Color = bdef["tile_tint"]
	var fog_tint: Color = bdef["fog_tint"]
	var wall_tint: Color = bdef["wall_tint"]
	var base_floor: Sprite2D = MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_pattern"), ARENA, floor_tint, -20, 2.5)
	var floor_sh: Shader = load("res://assets/shaders/floor_breakup.gdshader")
	if floor_sh != null:
		var fmat := ShaderMaterial.new()
		fmat.shader = floor_sh
		fmat.set_shader_parameter("strength", 0.17)
		fmat.set_shader_parameter("moisture_tint", 0.09)
		base_floor.material = fmat

	# Zonas arquitetônicas de marco visual: Praça Central + Fonte + Baú + caminhos de pedra (leading lines)
	var center: Vector2 = ARENA.get_center()
	var fountain_pos: Vector2 = blay["fountain_pos"]
	var chest_pos: Vector2 = blay["chest_pos"]

	var path_tex: Texture2D = MapBuilder.tex("floor_stone_pattern_depth")
	var path_col := Color(tile_tint.r * 1.08, tile_tint.g * 1.08, tile_tint.b * 1.12, 0.78)
	for target_pos in [fountain_pos, chest_pos]:
		var steps: int = 8
		for si in range(1, steps):
			var pt: Vector2 = center.lerp(target_pos, float(si) / float(steps))
			var snapped := Vector2(roundf(pt.x / 64.0) * 64.0 - 48.0, roundf(pt.y / 64.0) * 64.0 - 48.0)
			MapBuilder.tiled_lit(self, path_tex, Rect2(snapped, Vector2(96, 96)), path_col, -19, 2.6)

	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(center - Vector2(288, 224), Vector2(576, 448)), Color(0.50, 0.49, 0.60), -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_pattern_depth"), Rect2(center - Vector2(256, 192), Vector2(512, 384)), Color(0.74, 0.72, 0.84), -18, 2.9)

	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_trimsheet"), Rect2(fountain_pos - Vector2(140, 130), Vector2(280, 260)), Color(0.42, 0.52, 0.66), -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_tiles_blue_large"), Rect2(fountain_pos - Vector2(126, 116), Vector2(252, 232)), Color(0.72, 0.86, 1.0), -18, 2.8)

	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_stone_sand_inset"), Rect2(chest_pos - Vector2(130, 120), Vector2(260, 240)), Color(0.76, 0.64, 0.44), -19, 2.4)
	MapBuilder.tiled_lit(self, MapBuilder.tex("floor_tiles_tan_large"), Rect2(chest_pos - Vector2(116, 106), Vector2(232, 212)), Color(0.92, 0.82, 0.64), -18, 2.8)

	# Sombras de oclusão ao longo das paredes externas
	for ao_rect in [
		Rect2(WALL, WALL * 1.6, ARENA.size.x - WALL * 2.0, 18),
		Rect2(WALL, WALL * 1.6, 16, ARENA.size.y - WALL * 2.6),
		Rect2(ARENA.size.x - WALL - 16, WALL * 1.6, 16, ARENA.size.y - WALL * 2.6),
	]:
		var ao := ColorRect.new()
		ao.position = ao_rect.position
		ao.size = ao_rect.size
		ao.color = Color(0.0, 0.0, 0.0, 0.32)
		ao.z_index = -16
		add_child(ao)

	# Névoa rasteira fria sobre o piso (abaixo de props, personagens e antecipações)
	_fog = Ambience.add_ground_fog(self, Rect2(WALL, WALL * 1.6, ARENA.size.x - WALL * 2.0, ARENA.size.y - WALL * 2.6), fog_tint, 0.16)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	# Paredes externas + estandartes e grades na parede norte
	var brick: Texture2D = MapBuilder.tex("wall_brick_stone_center")
	var banner: Texture2D = MapBuilder.tex("wall_brick_stone_center_banner")
	var stone: Texture2D = MapBuilder.tex("floor_stone")
	var dark := Color(0.34, 0.33, 0.42)
	MapBuilder.tiled_lit(self, brick, Rect2(0, 0, ARENA.size.x, WALL * 1.6), wall_tint, -18, 3.0)
	for bx in [512, 1024, 1536, 2048]:
		MapBuilder.tiled_lit(self, banner, Rect2(bx - 32, 18, 64, WALL * 1.25), Color(0.88, 0.84, 0.92), -17, 3.0)
	for gx in [384, 896, 1664, 2176]:
		var grate := Sprite2D.new()
		grate.texture = MapBuilder.tex("window_square_metal_fortified")
		grate.position = Vector2(gx, 60)
		grate.z_index = -16
		add_child(grate)
	MapBuilder.tiled_lit(self, stone, Rect2(0, 0, ARENA.size.x, WALL * 0.5), dark, -17, 2.2)
	MapBuilder.tiled_lit(self, stone, Rect2(0, 0, WALL, ARENA.size.y), dark, -17, 2.2)
	MapBuilder.tiled_lit(self, stone, Rect2(ARENA.size.x - WALL, 0, WALL, ARENA.size.y), dark, -17, 2.2)
	MapBuilder.tiled_lit(self, stone, Rect2(0, ARENA.size.y - WALL, ARENA.size.x, WALL), dark, -17, 2.2)
	MapBuilder.solid_rect(self, Rect2(0, 0, ARENA.size.x, WALL * 1.6))
	MapBuilder.solid_rect(self, Rect2(0, 0, WALL, ARENA.size.y))
	MapBuilder.solid_rect(self, Rect2(ARENA.size.x - WALL, 0, WALL, ARENA.size.y))
	MapBuilder.solid_rect(self, Rect2(0, ARENA.size.y - WALL, ARENA.size.x, WALL))
	_inner = Rect2(WALL, WALL * 1.6, ARENA.size.x - WALL * 2.0, ARENA.size.y - WALL * 2.6)

	# Blocos internos e pilares carregados de DungeonBiomes
	_block_rects = blay["block_rects"]
	_pillars = blay["pillars"]
	for r in _block_rects:
		MapBuilder.wall_block(world, r, stone, brick, dark, Color(0.7, 0.7, 0.8))
	var pillar_tex_name: String = String(bdef.get("pillar_tex", "pillar"))
	for p in _pillars:
		MapBuilder.prop(world, p, MapBuilder.sprite_tex(pillar_tex_name), 1.0, 22.0, true)
	nav_grid = ArenaGridNav.new()
	nav_grid.build(ARENA, _inner, _block_rects, _pillars)

	# Tochas na parede superior (chama pixelfx + brasas + sombras dinâmicas)
	for x in [256, 768, 1280, 1792, 2304]:
		var torch: Sprite2D = MapBuilder.prop(world, Vector2(x, 96), MapBuilder.sprite_tex("torch"), 1.2)
		PixelFX.spawn(torch, "torch", Vector2(0, -34), {
			"loop": true,
			"scale": Vector2(0.5, 0.5),
			"modulate": Color(1.35, 1.15, 0.95),
			"z_index": 2,
		})
		var embers := EnvUtil.make_embers(Color(1.0, 0.75, 0.3, 0.9), Color(0.95, 0.3, 0.1, 0.0), 10, Vector2(8, 6), 34.0, 1.2)
		embers.position = Vector2(0, -36)
		torch.add_child(embers)
		var cast: bool = x in [256, 1280, 2304]
		var light: PointLight2D = LightUtil.make_light(Color(1.0, 0.62, 0.3), 0.95, 3.3, cast)
		light.position = Vector2(0, -10) / 1.2
		torch.add_child(light)
		_torches.append(light)
	for p in [Vector2(320, 1300), Vector2(2200, 300), Vector2(1280, 1500)]:
		var l2: PointLight2D = LightUtil.make_light(Color(0.45, 0.75, 1.0), 0.75, 3.3)
		l2.position = p
		add_child(l2)

	# Braseiros nos cantos da Praça Central + barris nos cantos externos
	for boff in [Vector2(-240, -172), Vector2(240, -172), Vector2(-240, 172), Vector2(240, 172)]:
		var bpos: Vector2 = ARENA.get_center() + boff
		var br: Sprite2D = MapBuilder.prop(world, bpos, MapBuilder.sprite_tex("brazier"), 1.05, 16.0)
		PixelFX.spawn(br, "brazier", Vector2(0, -16), {"loop": true, "scale": Vector2(0.48, 0.48), "modulate": Color(1.35, 1.15, 0.9), "z_index": 2})
		var bl: PointLight2D = LightUtil.make_light(Color(1.0, 0.64, 0.28), 0.75, 2.3)
		bl.position = Vector2(0, -16)
		br.add_child(bl)
		_torches.append(bl)
	for bp in [Vector2(106, 150), Vector2(150, 146), Vector2(2446, 1560), Vector2(2396, 1574), Vector2(110, 1554)]:
		MapBuilder.prop(world, bp, MapBuilder.sprite_tex("barrel"), 1.0, 18.0)

	# Poeira atmosférica flutuante no centro da arena
	var dust := EnvUtil.make_embers(Color(0.65, 0.72, 0.9, 0.22), Color(0.5, 0.55, 0.75, 0.0), 28, Vector2(960, 560), 12.0, 4.0)
	dust.position = ARENA.get_center()
	dust.gravity = Vector2(4, -3)
	dust.z_index = 9
	add_child(dust)

	# Fonte de Vitalidade e Baú de Relíquias (posicionados conforme preset)
	_fountain = Interactable.create(world, fountain_pos, MapBuilder.sprite_tex("fountain_active"), "Beber da Fonte de Vitalidade", 1.0, 30.0)
	_fountain.interact_radius = 95.0
	_fountain.interacted.connect(_on_fountain)
	var fl: PointLight2D = LightUtil.make_light(Color(0.4, 0.85, 1.0), 1.05, 2.4)
	fl.position = Vector2(0, -30)
	_fountain.add_child(fl)
	var f_motes := EnvUtil.make_embers(Color(0.45, 0.95, 1.0, 0.7), Color(0.3, 0.65, 1.0, 0.0), 12, Vector2(26, 8), 26.0, 1.5)
	f_motes.position = Vector2(0, -28)
	_fountain.add_child(f_motes)
	_chest = Interactable.create(world, chest_pos, MapBuilder.sprite_tex("chest_closed"), "Abrir Baú de Relíquias", 1.0, 26.0)
	_chest.interact_radius = 90.0
	_chest.interacted.connect(_on_chest)
	var cl: PointLight2D = LightUtil.make_light(Color(1.0, 0.85, 0.4), 0.95, 1.9)
	cl.position = Vector2(0, -20)
	_chest.add_child(cl)
	var c_motes := EnvUtil.make_embers(Color(1.0, 0.9, 0.45, 0.65), Color(1.0, 0.6, 0.2, 0.0), 8, Vector2(20, 8), 22.0, 1.4)
	c_motes.position = Vector2(0, -22)
	_chest.add_child(c_motes)

	# Fragmento de Lore (sul-centro, área livre em todos os 3 presets)
	var lore_pos := Vector2(ARENA.size.x * 0.5, ARENA.size.y - WALL - 160.0)
	_lore_stone = Interactable.create(world, lore_pos, MapBuilder.sprite_tex("altar_lore"), "Examinar Fragmento de Lore", 0.85, 22.0)
	_lore_stone.interact_radius = 90.0
	_lore_stone.interacted.connect(_on_lore_stone)
	var ll: PointLight2D = LightUtil.make_light(Color(0.55, 0.90, 1.0), 0.85, 2.0)
	ll.position = Vector2(0, -28)
	_lore_stone.add_child(ll)

	# Altar de Maldição (GDD §9): +2× Ouro e XP por 45s vs +35% dano sofrido
	var curse_pos: Vector2 = blay["curse_pos"]
	_cursed_altar = Interactable.create(world, curse_pos, MapBuilder.sprite_tex("altar_curse"), "Ativar Maldição da Dungeon (2× Loot / +35% Dano)", 0.86, 22.0)
	_cursed_altar.interact_radius = 90.0
	_cursed_altar.interacted.connect(_on_cursed_altar)
	var cal: PointLight2D = LightUtil.make_light(Color(0.98, 0.25, 0.38), 0.95, 2.1)
	cal.position = Vector2(0, -28)
	_cursed_altar.add_child(cal)

	# Portal de Desafio (onda Elite por Relíquia + Ouro + Baú)
	var ch_pos: Vector2 = blay["challenge_pos"]
	_challenge_portal = Interactable.create(world, ch_pos, MapBuilder.sprite_tex("portal_challenge"), "Ativar Portal de Desafio (Onda Elite · +Relíquia)", 0.90, 22.0)
	_challenge_portal.interact_radius = 95.0
	_challenge_portal.interacted.connect(_on_challenge_portal)
	var cpl: PointLight2D = LightUtil.make_light(Color(0.82, 0.45, 1.0), 1.0, 2.2)
	cpl.position = Vector2(0, -28)
	_challenge_portal.add_child(cpl)

	# Santuário de Bioma exclusivo (Chama / Glacial / Peste)
	var sh_pos: Vector2 = blay["shrine_pos"]
	var sh_col: Color = bdef["shrine_color"]
	_biome_shrine = Interactable.create(world, sh_pos, MapBuilder.sprite_tex(String(bdef.get("shrine_tex", "shrine_flame"))), String(bdef["shrine_prompt"]), 0.88, 22.0)
	_biome_shrine.interact_radius = 95.0
	_biome_shrine.interacted.connect(_on_biome_shrine)
	var shl: PointLight2D = LightUtil.make_light(sh_col, 1.0, 2.2)
	shl.position = Vector2(0, -28)
	_biome_shrine.add_child(shl)

	# 3 Armadilhas Rúnicas (detectáveis com WIS >= 3)
	_traps.clear()
	for cand in [Vector2(900, 832), Vector2(1660, 832), Vector2(1280, 1100), Vector2(1020, 620), Vector2(1540, 1020)]:
		if _traps.size() >= 3:
			break
		if not is_point_blocked(cand) and not is_point_blocked(cand + Vector2(28, 0)) and not is_point_blocked(cand - Vector2(28, 0)):
			var tr := RunicTrap.new()
			tr.position = cand
			world.add_child(tr)
			_traps.append(tr)
	_build_ambience(fountain_pos, chest_pos)


func _build_ambience(fountain_pos: Vector2 = Vector2(330, 1340), chest_pos: Vector2 = Vector2(2240, 260)) -> void:
	# Feixes de luz fria entrando pelas grades da parede norte
	var gi: int = 0
	for gx in [384, 896, 1664, 2176]:
		Ambience.add_light_shaft(self, Vector2(gx, 92), 470.0, 150.0 if gi % 2 == 0 else -130.0, 40.0, 160.0, Color(0.62, 0.76, 1.0), 0.12, gi * 1.9)
		gi += 1
	# Decalques de chão: rachaduras, entulho, ossos, musgo e poças (baixo contraste)
	var avoid := func(p: Vector2) -> bool:
		if is_point_blocked(p) or not _inner.grow(-24.0).has_point(p):
			return true
		for r in _block_rects:
			if r.grow(28.0).has_point(p):
				return true
		for c in _pillars:
			if p.distance_to(c) < 56.0:
				return true
		return p.distance_to(fountain_pos) < 130.0 or p.distance_to(chest_pos) < 120.0 or p.distance_to(ARENA.get_center()) < 150.0
	Ambience.scatter_decals(self, _inner, {"crack": 6, "rubble": 5, "bones": 2, "moss": 3, "puddle": 2}, {"crack": 3, "rubble": 3, "bones": 2, "moss": 2, "puddle": 2}, 95, 4242, avoid, Color(0.92, 0.92, 1.0, 0.85))
	# Teias nos quatro cantos internos
	var web_mod := Color(0.8, 0.84, 0.95, 0.55)
	Ambience.add_cobweb(self, Vector2(WALL, WALL * 1.6), false, false, web_mod)
	Ambience.add_cobweb(self, Vector2(ARENA.size.x - WALL, WALL * 1.6), true, false, web_mod)
	Ambience.add_cobweb(self, Vector2(WALL, ARENA.size.y - WALL), false, true, web_mod)
	Ambience.add_cobweb(self, Vector2(ARENA.size.x - WALL, ARENA.size.y - WALL), true, true, web_mod)


func _update_ambience(delta: float) -> void:
	if _cm == null:
		return
	var total_dur: float = 900.0 if RunData.run_mode == "demo" else BOSS_TIME
	var k: float = clampf(RunData.run_time / total_dur, 0.0, 1.0)
	var target: Color = CM_START.lerp(CM_TENSE, k * k)
	if _ending and _boss_spawned and (_boss == null or not is_instance_valid(_boss) or _boss.dead):
		target = CM_VICTORY
	elif _boss_spawned and _boss != null and is_instance_valid(_boss) and not _boss.dead:
		var pulse: float = 0.5 + 0.5 * sin(_flicker_t * 1.7)
		target = CM_BOSS.lerp(CM_BOSS * 1.08, pulse)
	if RunData.is_cursed():
		target = target.lerp(Color(0.55, 0.25, 0.34), 0.35)
	_cm.color = _cm.color.lerp(target, 1.0 - exp(-1.6 * delta))
	if _fog != null and _fog.material != null:
		(_fog.material as ShaderMaterial).set_shader_parameter("density", 0.15 + 0.09 * k + (0.04 if _boss_spawned else 0.0))


func _spawn_hero() -> void:
	if RunData.hero_type == "mage":
		hero = HeroMage.new()
	elif RunData.hero_type == "rogue":
		hero = HeroRogue.new()
	elif RunData.hero_type == "paladin":
		hero = HeroPaladin.new()
	elif RunData.hero_type == "cleric":
		hero = HeroCleric.new()
	else:
		hero = HeroAzlan.new()
	hero.position = ARENA.get_center() + Vector2(0, 80)
	world.add_child(hero)
	hero.set_camera_limits(ARENA)
	hero.set_light_enabled(true)
	hero.snap_camera()
	if RunData.active_glyph == "vanguard" and hero.has_method("add_shield"):
		hero.add_shield(18.0, 50.0, 12.0)
	if RunData.has_escape_crystal:
		spawn_extraction_portal()


func _build_ui() -> void:
	hud = GameHUD.new()
	hud.hero = hero
	hud.dungeon = self
	add_child(hud)
	_choice = ChoiceScreen.new()
	add_child(_choice)
	_choice.chosen.connect(_on_choice)
	_choice.reroll_requested.connect(_on_reroll_requested)
	_pause = PauseMenu.new()
	add_child(_pause)
	_pause.resumed.connect(_on_pause_closed)
	_pause.abandon_requested.connect(_on_abandon)
	_result = ResultScreen.new()
	add_child(_result)
	_result.tavern_requested.connect(func(): GameManager.goto_tavern())
	_result.retry_requested.connect(func(): GameManager.goto_dungeon())
	add_child(BalanceOverlay.new())


# ─── Colisão lógica (projéteis) ──────────────────────────────────────────────
func is_point_blocked(p: Vector2) -> bool:
	if not _inner.has_point(p):
		return true
	for r in _block_rects:
		if r.has_point(p):
			return true
	for c in _pillars:
		if p.distance_to(c) < 24.0:
			return true
	return false


func get_nav_direction(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	if nav_grid == null:
		return Vector2.ZERO
	return nav_grid.get_next_direction(from_pos, to_pos)


# ─── Loop ────────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	_flicker_t += delta
	for i in range(_torches.size()):
		_torches[i].energy = 0.95 + 0.12 * sin(_flicker_t * 9.0 + i * 1.7) + 0.06 * sin(_flicker_t * 23.0 + i)
	_update_ambience(delta)
	if not _running or _ending:
		return
	RunData.run_time += delta
	RunData.tick_temp_buffs(delta)
	var bdef_tick: Dictionary = DungeonBiomes.get_def(arena_preset)
	var hiv: float = float(bdef_tick.get("hazard_interval", 0.0))
	if hiv > 0.0:
		_biome_hazard_t -= delta
		if _biome_hazard_t <= 0.0:
			_biome_hazard_t = hiv
			DungeonBiomes.spawn_biome_hazard(arena_preset, world, hero, _inner, self)
	if RunData.curse_time_left > 0.0:
		RunData.curse_time_left = maxf(0.0, RunData.curse_time_left - delta)
		if RunData.curse_time_left <= 0.0:
			EventBus.emit_signal("hint_requested", "A Maldição da Dungeon se dissipou.", 3.0)
	if bounty_active:
		bounty_time_left = maxf(0.0, bounty_time_left - delta)
		if bounty_time_left <= 0.0:
			bounty_active = false
			EventBus.emit_signal("hint_requested", "Contrato de Caçador expirou.", 3.0)
	if challenge_active:
		challenge_time_left = maxf(0.0, challenge_time_left - delta)
		if challenge_time_left <= 0.0:
			challenge_active = false
			EventBus.emit_signal("hint_requested", "Portal de Desafio encerrou.", 3.0)
	_update_hints()
	_update_director(delta)
	if _fountain_cd > 0.0:
		_fountain_cd -= delta
		if _fountain_cd <= 0.0:
			_fountain.enabled = true
			_fountain.set_texture(MapBuilder.sprite_tex("fountain_active"))
			EventBus.emit_signal("hint_requested", "A Fonte de Vitalidade voltou a jorrar.", 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _running and not _ending and _modal == 0 and not _menu_open:
		get_viewport().set_input_as_handled()
		_open_pause_menu()


func _on_auto_pause() -> void:
	if _running and not _ending and _modal == 0 and not _menu_open:
		_open_pause_menu()


func _open_pause_menu() -> void:
	_menu_open = true
	GameManager.state = GameManager.GameState.PAUSED
	get_tree().paused = true
	AudioManager.set_music_muffled(true)
	_pause.open()


func _on_pause_closed() -> void:
	_menu_open = false
	GameManager.state = GameManager.GameState.PLAYING
	if _modal == 0:
		get_tree().paused = false
		AudioManager.set_music_muffled(false)


func _push_modal() -> void:
	_modal += 1
	get_tree().paused = true
	AudioManager.set_music_muffled(true)


func _pop_modal() -> void:
	_modal = maxi(0, _modal - 1)
	if _modal == 0 and not _menu_open:
		get_tree().paused = false
		AudioManager.set_music_muffled(false)


# ─── Diretor de encontros ────────────────────────────────────────────────────
func _update_director(delta: float) -> void:
	var t: float = RunData.run_time
	if boss_index < boss_schedule.size() and not _boss_spawned and t >= boss_time:
		_spawn_boss(String(boss_schedule[boss_index]["type"]))
	if _merchant_idx < _merchant_times.size() and t >= float(_merchant_times[_merchant_idx]) and _merchant == null:
		_merchant_idx += 1
		spawn_merchant_event()
	if not _invasion_done and t >= _invasion_time and not _boss_spawned:
		_invasion_done = true
		spawn_elite_invasion()
	if not _bounty_done and t >= _bounty_time and not _boss_spawned:
		_bounty_done = true
		start_bounty_event()
	if _merchant != null and is_instance_valid(_merchant):
		_merchant_timer -= delta
		if _merchant_timer <= 0.0:
			_despawn_merchant()
	var alive: int = get_tree().get_nodes_in_group("enemy").size()
	var interval: float
	var max_alive: int
	var weights: Dictionary
	if _boss_spawned:
		interval = 1.7
		max_alive = 16
		weights = {"common": 6, "runner": 4}
	elif t < 40.0:
		interval = 1.5
		max_alive = 12
		weights = {"common": 1}
	elif t < 120.0:
		interval = 0.95
		max_alive = 28
		weights = {"common": 7, "runner": 3}
	elif t < 240.0:
		interval = 0.62
		max_alive = 45
		weights = {"common": 42, "runner": 26, "ranged": 16, "shielded": 6 if t >= 150.0 else 0, "charger": 4 if t >= 210.0 else 0, "bomber": 6 if arena_preset == 2 else 2, "summoner": 5 if arena_preset == 1 else 2}
	else:
		interval = 0.42
		max_alive = 64
		weights = {"common": 32, "runner": 24, "ranged": 16, "shielded": 10, "charger": 8, "bomber": 6, "summoner": 4}
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = interval
		if alive < max_alive:
			var pack: int = 1 if t < 60.0 else randi_range(1, 3)
			var type_id: String = _weighted(weights)
			var pos: Vector2 = _find_spawn_point()
			if pos != Vector2.INF:
				for i in range(pack):
					spawn_enemy(type_id, pos + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
	if t >= 120.0 and not _boss_spawned:
		_elite_t -= delta
		if _elite_t <= 0.0:
			var elite_mult: float = float(RunData.get_difficulty_def().get("elite_mult", 1.0))
			_elite_t = (50.0 if t < 240.0 else 34.0) * elite_mult
			var ep: Vector2 = _find_spawn_point()
			if ep != Vector2.INF:
				spawn_enemy("elite", ep)
				_hint_once("elite", "Um Zumbi Couraçado se aproxima — ele resiste a empurrões.", 4.0)


func _weighted(weights: Dictionary) -> String:
	var total: float = 0.0
	for k in weights.keys():
		total += float(weights[k])
	var r: float = randf() * total
	for k in weights.keys():
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _hp_scale() -> float:
	return (1.0 + RunData.run_time / 60.0 * 0.22) * RunData.get_enemy_hp_mult()


func _find_spawn_point() -> Vector2:
	for attempt in range(14):
		var ang: float = randf() * TAU
		var dist: float = randf_range(560.0, 820.0)
		var p: Vector2 = hero.global_position + Vector2.from_angle(ang) * dist
		var safe: Rect2 = _inner.grow(-30.0)
		if not safe.has_point(p):
			continue
		if is_point_blocked(p) or is_point_blocked(p + Vector2(0, -20)):
			continue
		return p
	return Vector2.INF


func spawn_enemy(type_id: String, pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(type_id, _hp_scale(), hero)
	e.position = pos
	world.add_child(e)
	return e


func spawn_enemy_near(type_id: String, center: Vector2, radius: float) -> void:
	for attempt in range(8):
		var p: Vector2 = center + Vector2.from_angle(randf() * TAU) * radius
		if not is_point_blocked(p):
			spawn_enemy(type_id, p)
			return


func _spawn_boss(boss_type: String = "boss") -> void:
	_boss_spawned = true
	var pos: Vector2 = Vector2.INF
	for attempt in range(20):
		var p: Vector2 = hero.global_position + Vector2.from_angle(randf() * TAU) * 430.0
		if _inner.grow(-80.0).has_point(p) and not is_point_blocked(p):
			pos = p
			break
	if pos == Vector2.INF:
		pos = ARENA.get_center()
	_boss = BossZombieElite.new()
	var endless_mult: float = (1.0 + float(_endless_cycle) * 0.45) if (RunData.run_mode == "endless" and _endless_cycle > 0) else 1.0
	_boss.setup(boss_type, endless_mult, hero)
	_boss.position = pos
	world.add_child(_boss)
	BurstFX.spawn(world, pos + Vector2(0, -60), Color(0.7, 0.3, 1.0), 180.0, 30, true, 0.8, "dark-explosion")
	PixelFX.spawn(world, "magic-circle-cast", pos, {"scale": Vector2(1.25, 0.8), "modulate": Color(0.95, 0.55, 1.35), "speed_scale": 1.6, "z_index": -1})
	AudioManager.play("boss_roar", 1.0, 0.0)
	AudioManager.set_boss_music(true)
	EventBus.emit_signal("screen_shake_requested", 12.0)
	EventBus.emit_signal("boss_spawned", _boss)
	EventBus.emit_signal("hint_requested", "%s despertou! Observe as marcas no chão e puna na recuperação." % _boss.display_name.to_upper(), 5.0)


func spawn_merchant_event() -> void:
	if _merchant != null and is_instance_valid(_merchant):
		return
	var pos: Vector2 = ARENA.get_center() + Vector2(randf_range(-180, 180), randf_range(-120, 120))
	for attempt in range(12):
		var cand: Vector2 = ARENA.get_center() + Vector2.from_angle(randf() * TAU) * randf_range(120.0, 320.0)
		if _inner.grow(-60.0).has_point(cand) and not is_point_blocked(cand):
			pos = cand
			break
	_merchant = Interactable.create(world, pos, MapBuilder.sprite_tex("chest_closed"), "Negociar com Mercador Errante", 0.9, 20.0)
	_merchant.sprite.modulate = Color(0.55, 1.0, 0.72)
	_merchant.interact_radius = 95.0
	_merchant.interacted.connect(_on_merchant)
	var ml: PointLight2D = LightUtil.make_light(Color(0.4, 1.0, 0.55), 1.0, 2.2)
	ml.position = Vector2(0, -24)
	_merchant.add_child(ml)
	_merchant_timer = 60.0
	EventBus.emit_signal("hint_requested", "EVENTO: Um Mercador Errante apareceu perto da Praça Central (60 s)!", 5.0)


func _despawn_merchant() -> void:
	if _merchant != null and is_instance_valid(_merchant):
		_merchant.enabled = false
		_merchant.queue_free()
	_merchant = null


func _on_merchant(_h: Node) -> void:
	_despawn_merchant()
	_choice_mode = "merchant"
	_push_modal()
	_current_offers = LevelUpSystem.generate_merchant_offers()
	_choice.open("Mercador Errante", "Gaste o ouro desta run em reforços imediatos.", _current_offers, 0)


func spawn_extraction_portal() -> void:
	if _extraction_portal != null and is_instance_valid(_extraction_portal):
		return
	var ppos := Vector2(ARENA.size.x * 0.5, WALL + 150.0)
	_extraction_portal = Interactable.create(world, ppos, MapBuilder.sprite_tex("altar_3"), "Extrair com 100% do loot [Cristal de Fuga]", 0.9, 24.0)
	_extraction_portal.sprite.modulate = Color(0.45, 0.96, 1.0)
	_extraction_portal.interact_radius = 105.0
	_extraction_portal.interacted.connect(_on_extract)
	var pl: PointLight2D = LightUtil.make_light(Color(0.35, 0.92, 1.0), 1.35, 2.8)
	pl.position = Vector2(0, -34)
	_extraction_portal.add_child(pl)
	BurstFX.spawn(world, ppos + Vector2(0, -30), Color(0.4, 0.95, 1.0), 120.0, 22, true, 0.65)
	AudioManager.play("portal_open", 0.85, 0.0)
	EventBus.emit_signal("hint_requested", "PORTAL DE EXTRAÇÃO aberto ao norte! Interaja para sair com 100% do loot.", 6.0)


func _on_extract(_h: Node) -> void:
	if _ending or not RunData.has_escape_crystal:
		return
	RunData.has_escape_crystal = false
	RunData.extracted = true
	if _extraction_portal != null and is_instance_valid(_extraction_portal):
		_extraction_portal.enabled = false
	_ending = true
	_clear_modals_on_end()
	AudioManager.play("victory", 0.9, 0.0)
	_finish(true, "Extração segura via Cristal de Fuga! 100% do ouro e espólios preservados.", true)


func _on_lore_stone(_h: Node) -> void:
	if _lore_stone == null or not _lore_stone.enabled:
		return
	_lore_stone.enabled = false
	_lore_stone.sprite.modulate = Color(0.55, 0.58, 0.62)
	AudioManager.play("portal_open", 0.72, 0.0)
	_current_lore_def = SaveManager.get_next_locked_lore()
	_choice_mode = "lore"
	_push_modal()
	_current_offers = LevelUpSystem.generate_lore_offers(_current_lore_def)
	var sub: String = "%s — \"%s\"" % [String(_current_lore_def.get("subtitle", "")), String(_current_lore_def.get("body", ""))]
	_choice.open(String(_current_lore_def.get("title", "Fragmento de Lore")), sub, _current_offers, 0)


func _on_cursed_altar(_h: Node) -> void:
	if _cursed_altar == null or not _cursed_altar.enabled:
		return
	_cursed_altar.enabled = false
	_cursed_altar.sprite.modulate = Color(0.42, 0.35, 0.38)
	RunData.activate_curse(45.0)
	AudioManager.play("portal_open", 0.85, 0.0)
	BurstFX.spawn(world, _cursed_altar.global_position + Vector2(0, -28), Color(0.98, 0.25, 0.42), 110.0, 20, true, 0.55)
	EventBus.emit_signal("screen_shake_requested", 6.0)
	EventBus.emit_signal("hint_requested", "MALDIÇÃO DA DUNGEON (45s): 2× Ouro e XP · +35% dano sofrido!", 5.5)


func _on_biome_shrine(_h: Node) -> void:
	if _biome_shrine == null or not _biome_shrine.enabled:
		return
	_biome_shrine.enabled = false
	_biome_shrine.sprite.modulate = Color(0.45, 0.45, 0.48)
	var bdef: Dictionary = DungeonBiomes.get_def(arena_preset)
	var sid: String = String(bdef.get("shrine_id", "flame"))
	var scol: Color = bdef.get("shrine_color", Color(1.0, 0.72, 0.35))
	RunData.activate_shrine_buff(sid, 30.0)
	AudioManager.play("portal_open", 0.85, 0.05)
	BurstFX.spawn(world, _biome_shrine.global_position + Vector2(0, -28), scol, 120.0, 20, true, 0.55)
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e is Enemy and not e.dead:
			if sid == "frost" and e.has_method("apply_chill"):
				e.apply_chill(0.35, 3.5)
			elif sid == "plague" and e.has_method("apply_poison"):
				e.apply_poison(6.0, 4.0)
			elif sid == "flame" and e.has_method("apply_burn"):
				e.apply_burn(8.0, 4.0)
	EventBus.emit_signal("hint_requested", "SANTUÁRIO DE BIOMA: %s" % String(bdef.get("shrine_prompt", "")), 5.0)


func spawn_elite_invasion() -> Enemy:
	var ep: Vector2 = _find_spawn_point()
	if ep == Vector2.INF:
		ep = ARENA.get_center() + Vector2(280, 0)
	var inv: Enemy = spawn_enemy("elite", ep)
	inv.display_name = "Invasor de Elite"
	inv.max_hp *= 1.6
	inv.hp = inv.max_hp
	inv.move_speed *= 1.15
	_invader_ref = inv
	AudioManager.play("boss_roar", 0.8, 0.1)
	EventBus.emit_signal("screen_shake_requested", 8.0)
	EventBus.emit_signal("hint_requested", "EVENTO: Invasão de Elite! Derrote o Invasor para ganhar +35%% Ult e +1 Reroll.", 5.0)
	return inv


func start_bounty_event(target_kills: int = 10, duration: float = 28.0) -> void:
	if bounty_active:
		return
	_bounty_done = true
	bounty_active = true
	bounty_kills = 0
	bounty_target = maxi(1, target_kills)
	bounty_time_left = maxf(5.0, duration)
	var btypes := ["common", "runner", "ranged", "shielded"]
	for i in range(4):
		var bp: Vector2 = _find_spawn_point()
		if bp != Vector2.INF:
			spawn_enemy(btypes[i % btypes.size()], bp)
	AudioManager.play("portal_open", 0.7, 0.15)
	EventBus.emit_signal("hint_requested", "CONTRATO DE CAÇADOR: abata %d inimigos em %d s (+35 Ouro, +1 Reroll, +30%% Ult)!" % [bounty_target, int(round(bounty_time_left))], 5.5)


func _on_challenge_portal(_h: Node) -> void:
	if _challenge_portal == null or not _challenge_portal.enabled or challenge_active:
		return
	_challenge_portal.enabled = false
	_challenge_portal.sprite.modulate = Color(0.45, 0.38, 0.52)
	start_challenge_event(5, 30.0)


func start_challenge_event(target_kills: int = 5, duration: float = 30.0) -> void:
	if challenge_active:
		return
	challenge_active = true
	challenge_kills = 0
	challenge_target = maxi(1, target_kills)
	challenge_time_left = maxf(5.0, duration)
	var ctypes := ["elite", "shielded", "runner", "elite", "ranged"]
	for i in range(challenge_target):
		var cp: Vector2 = _find_spawn_point()
		if cp == Vector2.INF:
			cp = ARENA.get_center() + Vector2.from_angle(TAU * i / float(challenge_target)) * 260.0
		spawn_enemy(ctypes[i % ctypes.size()], cp)
	AudioManager.play("portal_open", 0.9, 0.1)
	if _challenge_portal != null and is_instance_valid(_challenge_portal):
		BurstFX.spawn(world, _challenge_portal.global_position + Vector2(0, -24), Color(0.84, 0.56, 1.0), 120.0, 22, true, 0.6)
	EventBus.emit_signal("hint_requested", "PORTAL DE DESAFIO (%s): abata %d inimigos em %d s por +1 Relíquia!" % [biome_name, challenge_target, int(round(challenge_time_left))], 5.5)


# ─── Recompensas ─────────────────────────────────────────────────────────────
func _on_enemy_killed(enemy: Node) -> void:
	RunData.kills += 1
	var ks_mile: int = RunData.register_killstreak_kill()
	if ks_mile > 0:
		var bonus_g: int = 10 if ks_mile == 10 else (25 if ks_mile == 25 else 45)
		RunData.add_gold(bonus_g)
		AudioManager.play("crit", 0.72, 0.08)
		EventBus.emit_signal("hint_requested", "SEQUÊNCIA ×%d! Frenesi de Combate (+velocidade e +%d Ouro)!" % [ks_mile, bonus_g], 3.5)
	if RunData.active_glyph == "reaper" and hero != null and is_instance_valid(hero) and not hero.is_dead():
		hero.heal(1.5, false)
		if not hero.is_ultimate_active():
			RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + 1.5)
			EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)
	if enemy != null:
		RunData.record_enemy_kill(String(enemy.get("type_id")))
	if bounty_active:
		bounty_kills += 1
		if bounty_kills >= bounty_target:
			bounty_active = false
			RunData.add_gold(35)
			RunData.rerolls_left += 1
			RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + 30.0)
			EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)
			AudioManager.play("level_up", 0.75, 0.1)
			if hero != null and is_instance_valid(hero):
				BurstFX.spawn(world, hero.global_position + Vector2(0, -34), Color(1.0, 0.82, 0.28), 85.0, 16, true, 0.45)
			EventBus.emit_signal("hint_requested", "Contrato de Caçador cumprido! +35 Ouro · +1 Reroll · +30%% Ult.", 5.0)
	if challenge_active:
		challenge_kills += 1
		if challenge_kills >= challenge_target:
			challenge_active = false
			RunData.add_gold(50)
			if SaveManager.has_method("add_relic"):
				SaveManager.add_relic(1)
			AudioManager.play("level_up", 0.85, 0.1)
			if hero != null and is_instance_valid(hero):
				BurstFX.spawn(world, hero.global_position + Vector2(0, -34), Color(0.88, 0.58, 1.0), 95.0, 18, true, 0.5)
			EventBus.emit_signal("hint_requested", "DESAFIO CONCLUÍDO! +50 Ouro · +1 Relíquia · Escolha de Baú!", 5.5)
			if not _ending and _choice_mode == "":
				_open_chest_choice()
	var pos: Vector2 = enemy.global_position
	if enemy == _invader_ref:
		_invader_ref = null
		RunData.rerolls_left += 1
		RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + 35.0)
		EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)
		EventBus.emit_signal("hint_requested", "Invasor derrotado! +35%% Ultimate e +1 Reroll.", 4.0)
	var too_many: bool = get_tree().get_nodes_in_group("pickup").size() > MAX_PICKUPS
	if enemy is BossZombieElite:
		for i in range(8):
			Pickup.spawn(world, pos + Vector2.from_angle(TAU * i / 8.0) * 40.0, "xp", 5)
		for i in range(10):
			Pickup.spawn(world, pos + Vector2.from_angle(randf() * TAU) * randf_range(20, 90), "gold", 3)
		return
	if too_many:
		on_xp_collected(int(enemy.xp_value))
	else:
		Pickup.spawn(world, pos, "xp", int(enemy.xp_value))
	if enemy.is_elite:
		for i in range(randi_range(3, 5)):
			Pickup.spawn(world, pos, "gold", 1)
	elif randf() < 0.05:
		Pickup.spawn(world, pos, "gold", 1)


func on_xp_collected(value: int) -> void:
	if _ending:
		RunData.add_xp(value)
		return
	var levels: int = RunData.add_xp(value)
	if levels > 0:
		_pending_levels += levels
		AudioManager.play("level_up", 0.8, 0.0)
		if _choice_mode == "":
			_open_level_up()


# ─── Escolhas (kit inicial e level up) ───────────────────────────────────────
func _open_kit_choice() -> void:
	_choice_mode = "kit"
	_push_modal()
	if RunData.hero_type == "mage":
		_current_offers = [
			{"tag": "DASH", "title": "Blink Arcano II", "desc": "Teleporte 20% mais longo e recarga reduzida (0,85 s). Ótimo para reposicionar.", "color": Color(0.55, 0.9, 1.0)},
			{"tag": "PASSIVA", "title": "Fluxo Arcano II", "desc": "Atinge sobrecarga com apenas 4 acúmulos de Mana, dobrando a próxima Ativa.", "color": Color(0.65, 0.72, 1.0)},
			{"tag": "ATIVA", "title": "Onda de Choque II", "desc": "Recarga de 5,5 s → 4,2 s e +25% de dano com repulsão ampliada.", "color": Color(1.0, 0.56, 0.35)},
		]
		_choice.open("Prepare-se, Lyra", "Escolha a melhoria inicial do seu kit arcano — ela define o ritmo da run.", _current_offers)
	elif RunData.hero_type == "rogue":
		_current_offers = [
			{"tag": "DASH", "title": "Passo de Sombra II", "desc": "Dash 20% mais longo e recarga por carga reduzida (0,85 s).", "color": Color(0.55, 0.95, 0.72)},
			{"tag": "PASSIVA", "title": "Oportunista II", "desc": "Críticos pelas costas, HP cheio ou Stealth causam +25% de dano extra.", "color": Color(0.95, 0.52, 0.56)},
			{"tag": "ATIVA", "title": "Bomba de Fumaça II", "desc": "Stealth dura 3,2 s (+dano e lentidão), recarga cai para 5,2 s.", "color": Color(0.65, 0.92, 0.85)},
		]
		_choice.open("Prepare-se, Kael", "Escolha a melhoria inicial do seu kit furtivo — ela define sua abordagem.", _current_offers)
	elif RunData.hero_type == "paladin":
		_current_offers = [
			{"tag": "DASH", "title": "Investida de Escudo II", "desc": "Recarga 1,15 s e +25% de dano ao esmagar inimigos contra paredes.", "color": Color(1.0, 0.88, 0.38)},
			{"tag": "PASSIVA", "title": "Aura Retributiva II", "desc": "Pulso sagrado ampliado e +25% de carga do Santuário ao sofrer dano.", "color": Color(1.0, 0.78, 0.35)},
			{"tag": "ATIVA", "title": "Julgamento II", "desc": "Recarga cai para 6,0 s com +28% dano e +8 de Escudo de Absorção.", "color": Color(0.75, 0.90, 1.0)},
		]
		_choice.open("Prepare-se, Aldric", "Escolha a bênção inicial do Bastião Sagrado — defesa e retribuição.", _current_offers)
	elif RunData.hero_type == "cleric":
		_current_offers = [
			{"tag": "DASH", "title": "Passo Etéreo II", "desc": "Intangibilidade estendida e recarga reduzida (0,96 s).", "color": Color(1.0, 0.94, 0.58)},
			{"tag": "PASSIVA", "title": "Conduíte Divino II", "desc": "Golpe carregado após curar ou usar Chama Guia causa +65% de dano.", "color": Color(1.0, 0.86, 0.38)},
			{"tag": "ATIVA", "title": "Chama Guia II", "desc": "Recarga cai para 4,8 s com +28% de dano, cura ampliada e marcação de 5 s.", "color": Color(0.72, 0.96, 1.0)},
		]
		_choice.open("Prepare-se, Elara", "Escolha a bênção inicial do Oráculo de Luz — cura e punição sagrada.", _current_offers)
	else:
		_current_offers = [
			{"tag": "DASH", "title": "Passo do Predador II", "desc": "Dash 20% mais longo e recarga 30% menor. Ótimo para atravessar a horda.", "color": Color(0.95, 0.8, 0.5)},
			{"tag": "PASSIVA", "title": "Maestria de Troca II", "desc": "Crítico da troca causa 2,5× (antes 2×), empurrão maior e +50% de carga da ultimate ao trocar.", "color": Color(1.0, 0.7, 0.35)},
			{"tag": "ATIVA", "title": "Ponteiro de Ferro II", "desc": "Recarga de 6 s → 4,5 s e +50% de dano. A Vulnerabilidade (+30% de dano recebido) dura 4 s.", "color": Color(1.0, 0.5, 0.35)},
		]
		_choice.open("Prepare-se, Azlan", "Escolha a melhoria inicial do seu kit — ela define o estilo desta run.", _current_offers)


func _open_level_up() -> void:
	_choice_mode = "level"
	_push_modal()
	_current_offers = LevelUpSystem.generate_offers()
	_choice.open("Nível %d!" % (RunData.current_level - _pending_levels + 1), "Escolha uma melhoria (1, 2 ou 3).", _current_offers, RunData.rerolls_left)


func _open_chest_choice() -> void:
	_choice_mode = "chest"
	_push_modal()
	_current_offers = LevelUpSystem.generate_chest_offers()
	_choice.open("Baú de Relíquias", "Escolha a recompensa do baú (1, 2 ou 3).", _current_offers, RunData.rerolls_left)


func _open_boss_kit_choice() -> void:
	_choice_mode = "boss_kit"
	_push_modal()
	_current_offers = LevelUpSystem.generate_boss_kit_offers(_last_kit_upgraded)
	_choice.open("Evolução de Kit!", "Chefe derrotado! Escolha uma evolução de habilidade (até Nv 3).", _current_offers, 0)


func _on_reroll_requested() -> void:
	if RunData.rerolls_left <= 0:
		return
	if _choice_mode != "level" and _choice_mode != "chest":
		return
	RunData.rerolls_left -= 1
	if _choice_mode == "level":
		_current_offers = LevelUpSystem.generate_offers()
		_choice.open("Nível %d!" % (RunData.current_level - _pending_levels + 1), "Escolha uma melhoria (1, 2 ou 3).", _current_offers, RunData.rerolls_left)
	else:
		_current_offers = LevelUpSystem.generate_chest_offers()
		_choice.open("Baú de Relíquias", "Escolha a recompensa do baú (1, 2 ou 3).", _current_offers, RunData.rerolls_left)


func _on_choice(index: int) -> void:
	var mode: String = _choice_mode
	_choice_mode = ""
	if mode == "kit":
		var keys: Array = ["dash", "passive", "active"]
		var chosen_key: String = String(keys[index])
		RunData.kit_levels[chosen_key] = 2
		_last_kit_upgraded = chosen_key
		_pop_modal()
		_running = true
		hero.snap_camera()
		if RunData.caravan_start_lv2:
			RunData.caravan_start_lv2 = false
			on_xp_collected(RunData.xp_to_next_level)
		return
	if mode == "boss_kit":
		var off: Dictionary = _current_offers[index]
		if String(off.get("kind", "")) == "kit_upgrade":
			_last_kit_upgraded = String(off.get("key", ""))
		LevelUpSystem.apply_offer(off)
		_pop_modal()
		if _pending_levels > 0:
			_open_level_up()
		return
	if mode == "level" or mode == "chest" or mode == "merchant" or mode == "lore":
		var chosen_offer: Dictionary = _current_offers[index]
		LevelUpSystem.apply_offer(chosen_offer)
		if mode == "merchant" and String(chosen_offer.get("kind", "")) == "merchant_crystal":
			spawn_extraction_portal()
		if mode == "level":
			_pending_levels = maxi(0, _pending_levels - 1)
		_pop_modal()
		if _pending_levels > 0:
			_open_level_up()


# ─── Interações ──────────────────────────────────────────────────────────────
func _on_fountain(h: Node) -> void:
	if RunData.hp >= RunData.max_hp:
		EventBus.emit_signal("hint_requested", "Você já está com a vida cheia.", 2.0)
		return
	RunData.fountain_used = true
	h.heal(RunData.max_hp * 0.4)
	AudioManager.play("heal", 0.8, 0.0)
	BurstFX.spawn(world, h.global_position + Vector2(0, -40), Color(0.4, 1.0, 0.6), 70.0, 16, true, 0.5, "heal-aoe")
	_fountain.enabled = false
	_fountain.set_texture(MapBuilder.sprite_tex("fountain_empty"))
	_fountain_cd = 90.0
	EventBus.emit_signal("hint_requested", "A fonte secou. Ela volta a jorrar em 90 segundos.", 3.0)


func _on_chest(_h: Node) -> void:
	_chest.enabled = false
	_chest.set_texture(MapBuilder.sprite_tex("chest_open"))
	AudioManager.play("chest", 0.9, 0.0)
	BurstFX.spawn(world, _chest.global_position + Vector2(0, -30), Color(1.0, 0.85, 0.4), 80.0, 18, true, 0.6)
	_open_chest_choice()


func _on_weapon_equipped(slot: int, weapon: WeaponData) -> void:
	if not _running:
		return
	EventBus.emit_signal("hint_requested", "Nova arma no slot %d: %s! Troque com 1/2/3 ou a roda do mouse — o próximo golpe é CRÍTICO." % [slot + 1, weapon.weapon_name], 6.0)


func _on_plasma() -> void:
	AudioManager.play("explosion", 0.7, 0.0)
	EventBus.emit_signal("hint_requested", "FUSÃO ELITE: PLASMA! A arma de Fogo marca, a arma de Raio detona em área.", 6.0)


func _on_ult_charge(value: float) -> void:
	if value >= 100.0:
		var hm: Dictionary = RunData.get_hero_meta()
		_hint_once("ult", "Ultimate pronta! [%s] %s." % [GameManager.describe_action("ultimate"), String(hm["ult"])], 4.0)


# ─── Dicas de ritmo ──────────────────────────────────────────────────────────
func _hint_once(id: String, text: String, duration: float) -> void:
	if _hints_done.has(id):
		return
	_hints_done[id] = true
	EventBus.emit_signal("hint_requested", text, duration)


func _update_hints() -> void:
	var t: float = RunData.run_time
	var hm: Dictionary = RunData.get_hero_meta()
	if t > 0.5:
		_hint_once("move", "WASD para mover · o mouse mira · clique (ou segure) para atacar em combo.", 6.0)
	if t > 9.0:
		_hint_once("dash", "[%s] %s: mobilidade com invulnerabilidade." % [GameManager.describe_action("dash"), String(hm["dash"])], 5.0)
	if t > 22.0:
		_hint_once("active", "[%s] %s: use sua Habilidade Ativa tática contra a horda." % [GameManager.describe_action("active_skill"), String(hm["active"])], 5.0)
	if t > 50.0 and _chest.enabled:
		_hint_once("chest", "Um baú de arma brilha a nordeste. Chegue perto e use [%s]." % GameManager.describe_action("interact"), 6.0)
	if RunData.hp < RunData.max_hp * 0.4 and _fountain.enabled:
		_hint_once("fountain", "Vida baixa! A Fonte de Vitalidade fica a sudoeste.", 4.0)
	if not _boss_spawned and t >= boss_time - 30.0:
		_hint_once("boss_soon_%d" % boss_index, "Algo desperta nas profundezas... o chefe chega em 30 segundos.", 4.0)


# ─── Fim da run ──────────────────────────────────────────────────────────────
func _clear_modals_on_end() -> void:
	if _choice != null:
		_choice._open = false
		_choice.visible = false
	_choice_mode = ""
	_pending_levels = 0
	_modal = 0
	if not _menu_open:
		get_tree().paused = false


func _on_hero_died() -> void:
	if _ending:
		return
	_ending = true
	_clear_modals_on_end()
	await get_tree().create_timer(1.6, false).timeout
	var hname: String = String(RunData.get_hero_meta().get("name", "Herói"))
	_finish(false, "%s caiu em combate aos %s." % [hname, UIKit.format_time(RunData.run_time)])


func _on_boss_defeated(_boss_id: String) -> void:
	if _ending:
		return
	if _boss_id == "plague_lord" and SaveManager.has_method("add_relic"):
		SaveManager.add_relic(1)
	AudioManager.set_boss_music(false)
	if RunData.run_mode == "endless":
		var def_endless: String = _boss.display_name if (_boss != null and is_instance_valid(_boss)) else "Chefe"
		_boss = null
		_boss_spawned = false
		boss_index += 1
		if boss_index >= boss_schedule.size():
			boss_index = 0
			_endless_cycle += 1
		boss_time = RunData.run_time + 180.0
		if hero != null and is_instance_valid(hero) and not hero.is_dead():
			hero.heal(RunData.max_hp * 0.30)
		RunData.rerolls_left += 1
		EventBus.emit_signal("hint_requested", "%s derrotado (Ciclo %d)! +30%% HP · +1 Reroll · Próximo em 3:00!" % [def_endless, _endless_cycle + 1], 4.5)
		if _choice_mode == "":
			var has_kit_up: bool = false
			for klv in RunData.kit_levels.values():
				if int(klv) < RunData.MAX_KIT_LEVEL:
					has_kit_up = true
					break
			if has_kit_up:
				_open_boss_kit_choice()
			else:
				_open_chest_choice()
		return
	if boss_index < boss_schedule.size() - 1:
		var defeated_name: String = _boss.display_name if (_boss != null and is_instance_valid(_boss)) else "Chefe"
		_boss = null
		_boss_spawned = false
		boss_index += 1
		boss_time = float(boss_schedule[boss_index]["time"])
		if hero != null and is_instance_valid(hero) and not hero.is_dead():
			hero.heal(RunData.max_hp * 0.30)
		RunData.rerolls_left += 1
		EventBus.emit_signal("hint_requested", "%s derrotado! +30%% HP, +1 Reroll e Evolução de Kit!" % defeated_name, 4.0)
		if _choice_mode == "":
			_open_boss_kit_choice()
		return
	RunData.boss_defeated = true
	_ending = true
	_clear_modals_on_end()
	EventBus.emit_signal("hint_requested", "Vitória total! Todos os chefes tombaram!", 3.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		e.die()
	for p in get_tree().get_nodes_in_group("pickup"):
		p.attract()
	await get_tree().create_timer(2.8, false).timeout
	_finish(true, "A masmorra foi purgada. A taverna celebra seu retorno!")


func _on_abandon() -> void:
	_menu_open = false
	if _ending:
		return
	_ending = true
	_finish(false, "Você abandonou a run.")


func _finish(victory: bool, cause: String, is_extraction: bool = false) -> void:
	_running = false
	AudioManager.set_boss_music(false)
	AudioManager.set_music_muffled(false)
	get_tree().paused = true
	var r: Dictionary = GameManager.end_run(victory, is_extraction)
	if victory and not is_extraction:
		var diff_relic: int = int(RunData.get_difficulty_def().get("bonus_relic", 0))
		if diff_relic > 0:
			SaveManager.add_relic(diff_relic)
			r["difficulty_relic"] = diff_relic
	if RunData.best_killstreak > SaveManager.get_value("best_killstreak"):
		SaveManager.data["best_killstreak"] = RunData.best_killstreak
		SaveManager.save_game()
	SaveManager.record_bestiary(RunData.enemy_kills_by_type)
	SaveManager.record_run_history({
		"victory": victory,
		"extracted": is_extraction,
		"mode": RunData.run_mode,
		"difficulty": RunData.difficulty,
		"time": RunData.run_time,
		"kills": RunData.kills,
		"level": RunData.current_level,
		"bosses": RunData.bosses_killed,
		"fusions": RunData.active_fusions.duplicate(),
	})
	if SaveManager.has_method("update_contract_progress"):
		r["completed_contracts"] = SaveManager.update_contract_progress({
			"kills": RunData.kills,
			"bosses_killed": RunData.bosses_killed,
			"active_skill_hits": RunData.active_skill_hits,
			"fusions_count": RunData.active_fusions.size(),
			"victory": victory,
			"fountain_used": RunData.fountain_used,
			"fire_kills": RunData.fire_kills,
		})
	r["fusions"] = RunData.active_fusions.duplicate()
	if SaveManager.has_method("evaluate_achievements"):
		r["new_achievements"] = SaveManager.evaluate_achievements({
			"kills": RunData.kills,
			"bosses_killed": RunData.bosses_killed,
			"fusions_count": RunData.active_fusions.size(),
			"victory": victory,
			"mode": RunData.run_mode,
			"difficulty": RunData.difficulty,
			"best_killstreak": RunData.best_killstreak,
			"time": RunData.run_time,
		})
	_result.show_result(r, cause)


func _exit_tree() -> void:
	Pickup.clear_pool()
	Projectile.clear_pool()
	HeroProjectile.clear_pool()
	FloatText.clear_pool()
	BurstFX.clear_pool()

# scripts/dungeon/dungeon_biomes.gd
# Definições visuais, layouts de obstáculos e mecânicas exclusivas dos 3 Biomas da Arena.
class_name DungeonBiomes
extends RefCounted

const DEFS: Dictionary = {
	0: {
		"name": "Cripta Sombria",
		"subtitle": "Santuário da Chama · Sem perigo passivo",
		"floor_tint": Color(0.66, 0.65, 0.74),
		"tile_tint": Color(0.56, 0.56, 0.65),
		"fog_tint": Color(0.60, 0.68, 0.86),
		"wall_tint": Color(0.76, 0.76, 0.86),
		"shrine_id": "flame",
		"shrine_tex": "shrine_flame",
		"shrine_prompt": "Tocar Braseiro Ancestral (+20% Dano de Arma · 30s)",
		"shrine_color": Color(1.0, 0.58, 0.24),
		"pillar_tex": "pillar",
		"hazard_interval": 0.0,
	},
	1: {
		"name": "Salão das Colunas Gélidas",
		"subtitle": "Nevasca intermitente · Santuário Glacial",
		"floor_tint": Color(0.54, 0.66, 0.84),
		"tile_tint": Color(0.46, 0.58, 0.78),
		"fog_tint": Color(0.42, 0.72, 0.96),
		"wall_tint": Color(0.62, 0.76, 0.92),
		"shrine_id": "frost",
		"shrine_tex": "shrine_frost",
		"shrine_prompt": "Tocar Obelisco Glacial (+25% Vel. Ataque · 30s)",
		"shrine_color": Color(0.48, 0.90, 1.0),
		"pillar_tex": "pillar_frost",
		"hazard_interval": 22.0,
	},
	2: {
		"name": "Catacumbas da Peste",
		"subtitle": "Poças Tóxicas · Altar do Botim",
		"floor_tint": Color(0.54, 0.66, 0.56),
		"tile_tint": Color(0.45, 0.58, 0.47),
		"fog_tint": Color(0.42, 0.74, 0.48),
		"wall_tint": Color(0.62, 0.74, 0.64),
		"shrine_id": "plague",
		"shrine_tex": "shrine_plague",
		"shrine_prompt": "Tocar Relíquia da Peste (+30% Ouro & XP · 30s)",
		"shrine_color": Color(0.55, 0.96, 0.42),
		"pillar_tex": "pillar_plague",
		"hazard_interval": 20.0,
	},
}


static func get_def(preset: int) -> Dictionary:
	return DEFS.get(clampi(preset, 0, 2), DEFS[0])


static func get_layout(preset: int) -> Dictionary:
	if preset == 1:
		return {
			"use_abyss": false,
			"arena_size": Vector2(2560.0, 1664.0),
			"fountain_pos": Vector2(330.0, 320.0),
			"chest_pos": Vector2(2230.0, 1340.0),
			"curse_pos": Vector2(330.0, 832.0),
			"challenge_pos": Vector2(2230.0, 832.0),
			"shrine_pos": Vector2(330.0, 1340.0),
			"block_rects": [
				Rect2(448, 512, 256, 64), Rect2(1856, 512, 256, 64),
				Rect2(448, 1088, 256, 64), Rect2(1856, 1088, 256, 64),
			],
			"pillars": [
				Vector2(768, 384), Vector2(1088, 384), Vector2(1472, 384), Vector2(1792, 384),
				Vector2(768, 1280), Vector2(1088, 1280), Vector2(1472, 1280), Vector2(1792, 1280),
			],
		}
	if preset == 2:
		return {
			"use_abyss": false,
			"arena_size": Vector2(2560.0, 1664.0),
			"fountain_pos": Vector2(2220.0, 832.0),
			"chest_pos": Vector2(340.0, 832.0),
			"curse_pos": Vector2(1280.0, 440.0),
			"challenge_pos": Vector2(1856.0, 1340.0),
			"shrine_pos": Vector2(680.0, 1340.0),
			"block_rects": [
				Rect2(768, 448, 192, 64), Rect2(768, 448, 64, 192),
				Rect2(1600, 448, 192, 64), Rect2(1728, 448, 64, 192),
				Rect2(768, 1152, 192, 64), Rect2(768, 1024, 64, 192),
				Rect2(1600, 1152, 192, 64), Rect2(1728, 1024, 64, 192),
			],
			"pillars": [
				Vector2(448, 448), Vector2(2112, 448),
				Vector2(448, 1216), Vector2(2112, 1216),
				Vector2(1280, 320), Vector2(1280, 1344),
			],
		}

	# Preset 0 — Cripta Sombria (Dungeon Base consolidada, inspirada em Gatekeeper):
	# 5 macro-setores sobre abismo escuro, 3 níveis de elevação, pontes e anel de fuga sem becos.
	var platforms: Array = [
		{"id": "center", "rect": Rect2(1728, 1088, 1152, 896), "elevation": 0, "tex": "floor_stone_pattern", "tint": Color(0.68, 0.67, 0.76)},
		{"id": "west", "rect": Rect2(320, 896, 896, 1088), "elevation": 1, "tex": "floor_stone_pattern", "tint": Color(0.76, 0.78, 0.90)},
		{"id": "east", "rect": Rect2(3392, 896, 896, 1280), "elevation": 0, "tex": "floor_stone_pattern", "tint": Color(0.66, 0.64, 0.74)},
		{"id": "north", "rect": Rect2(1600, 192, 1408, 576), "elevation": 1, "tex": "floor_stone_pattern", "tint": Color(0.75, 0.76, 0.88)},
		{"id": "south", "rect": Rect2(1600, 2304, 1408, 576), "elevation": -1, "tex": "floor_stone_pattern_depth", "tint": Color(0.56, 0.56, 0.66)},
	]
	var bridges: Array = [
		{"rect": Rect2(1216, 1344, 512, 256), "tex": "floor_stone_pattern_depth", "tint": Color(0.60, 0.62, 0.74)}, # Centro <-> Oeste
		{"rect": Rect2(2880, 1344, 512, 256), "tex": "floor_stone_pattern_depth", "tint": Color(0.58, 0.59, 0.70)}, # Centro <-> Leste
		{"rect": Rect2(2176, 768, 256, 320), "tex": "floor_stone_pattern_depth", "tint": Color(0.62, 0.64, 0.76)},  # Centro <-> Norte
		{"rect": Rect2(2176, 1984, 256, 320), "tex": "floor_stone_pattern_depth", "tint": Color(0.54, 0.55, 0.66)}, # Centro <-> Sul
		{"rect": Rect2(704, 384, 896, 192), "tex": "floor_stone_trimsheet", "tint": Color(0.62, 0.65, 0.78)},       # Passadiço NW (H)
		{"rect": Rect2(704, 576, 192, 320), "tex": "floor_stone_trimsheet", "tint": Color(0.62, 0.65, 0.78)},       # Passadiço NW (V)
		{"rect": Rect2(3008, 384, 896, 192), "tex": "floor_stone_trimsheet", "tint": Color(0.60, 0.62, 0.74)},      # Passadiço NE (H)
		{"rect": Rect2(3712, 576, 192, 320), "tex": "floor_stone_trimsheet", "tint": Color(0.60, 0.62, 0.74)},      # Passadiço NE (V)
		{"rect": Rect2(704, 1984, 192, 576), "tex": "floor_stone_trimsheet", "tint": Color(0.56, 0.58, 0.68)},      # Passadiço SW (V)
		{"rect": Rect2(704, 2496, 896, 192), "tex": "floor_stone_trimsheet", "tint": Color(0.56, 0.58, 0.68)},      # Passadiço SW (H)
		{"rect": Rect2(3008, 2496, 896, 192), "tex": "floor_stone_trimsheet", "tint": Color(0.55, 0.57, 0.67)},     # Passadiço SE (H)
		{"rect": Rect2(3712, 2176, 192, 320), "tex": "floor_stone_trimsheet", "tint": Color(0.55, 0.57, 0.67)},     # Passadiço SE (V)
	]
	var walkable: Array = []
	for p in platforms:
		walkable.append(p["rect"])
	for b in bridges:
		walkable.append(b["rect"])
	var stairs: Array = [
		{"rect": Rect2(1216, 1352, 128, 240), "dir": "left"},   # Subindo ao Platô Oeste (+1)
		{"rect": Rect2(2184, 768, 240, 128), "dir": "up"},      # Subindo à Bastilha Norte (+1)
		{"rect": Rect2(2184, 2176, 240, 128), "dir": "down"},   # Descendo à Ala Sul (-1)
		{"rect": Rect2(712, 1984, 176, 112), "dir": "down"},    # Descendo do Platô Oeste para SW
		{"rect": Rect2(3720, 576, 176, 112), "dir": "up"},      # Subindo de Leste para NE
	]
	return {
		"use_abyss": true,
		"arena_size": Vector2(4608.0, 3072.0),
		"hero_spawn": Vector2(2304.0, 1580.0),
		"platforms": platforms,
		"bridges": bridges,
		"stairs": stairs,
		"walkable_rects": walkable,
		"fountain_pos": Vector2(576.0, 1440.0),
		"chest_pos": Vector2(4032.0, 1152.0),
		"curse_pos": Vector2(4032.0, 1920.0),
		"challenge_pos": Vector2(2752.0, 480.0),
		"shrine_pos": Vector2(2752.0, 2592.0),
		"lore_pos": Vector2(1856.0, 2592.0),
		"extraction_pos": Vector2(2304.0, 352.0),
		"resonance_pillars": [
			Vector2(896.0, 1152.0),
			Vector2(3648.0, 1536.0),
			Vector2(2304.0, 2656.0),
		],
		"trap_cands": [
			Vector2(1472.0, 1472.0),
			Vector2(3136.0, 1472.0),
			Vector2(2304.0, 928.0),
			Vector2(1152.0, 480.0),
			Vector2(3456.0, 2592.0),
		],
		"torch_positions": [
			Vector2(1792, 1110), Vector2(2816, 1110),
			Vector2(384, 918), Vector2(1152, 918),
			Vector2(3456, 918), Vector2(4224, 918),
			Vector2(1664, 214), Vector2(2944, 214),
			Vector2(1664, 2326), Vector2(2944, 2326),
		],
		"block_rects": [
			# Átrio Central (cantos, sem bloquear as 4 pontes)
			Rect2(1856, 1152, 128, 64), Rect2(2624, 1152, 128, 64),
			Rect2(1856, 1856, 128, 64), Rect2(2624, 1856, 128, 64),
			# Platô Oeste
			Rect2(448, 1088, 64, 192), Rect2(448, 1600, 64, 192),
			# Ala Leste (quebra de LoS e rota em L)
			Rect2(3584, 1088, 192, 64), Rect2(3584, 1856, 192, 64), Rect2(4096, 1408, 64, 256),
			# Bastilha Norte & Ala Sul
			Rect2(1856, 320, 128, 64), Rect2(2624, 320, 128, 64),
			Rect2(1984, 2432, 64, 128), Rect2(2560, 2432, 64, 128),
		],
		"pillars": [
			Vector2(2048, 1344), Vector2(2560, 1344), Vector2(2048, 1728), Vector2(2560, 1728),
			Vector2(768, 1312), Vector2(768, 1568), Vector2(1024, 1152), Vector2(1024, 1728),
			Vector2(3840, 1280), Vector2(3840, 1792), Vector2(3520, 1280), Vector2(3520, 1792),
			Vector2(1984, 576), Vector2(2624, 576), Vector2(2144, 384), Vector2(2464, 384),
			Vector2(2112, 2720), Vector2(2496, 2720),
		],
	}


static func spawn_biome_hazard(preset: int, world: Node, hero: Node2D, inner: Rect2, dungeon: Node) -> bool:
	if world == null or hero == null or not is_instance_valid(hero):
		return false
	if preset == 1:
		# Rajada Glacial no Salão das Colunas Gélidas
		var p: Vector2 = _pick_open_near(hero.global_position, 140.0, 240.0, inner, dungeon)
		Telegraph.spawn_circle(world, p, 115.0, 0.75, Color(0.45, 0.88, 1.0))
		HazardZone.spawn(world, p, 115.0, 3.2, 8.0, 0.7, Color(0.45, 0.88, 1.0), true)
		return true
	if preset == 2:
		# Erupção de Esporos nas Catacumbas da Peste
		for i in range(2):
			var p: Vector2 = _pick_open_near(hero.global_position, 130.0, 260.0, inner, dungeon)
			Telegraph.spawn_circle(world, p, 88.0, 0.75, Color(0.45, 0.92, 0.32))
			HazardZone.spawn(world, p, 88.0, 4.0, 10.0, 0.65, Color(0.45, 0.92, 0.32), true)
		return true
	return false


static func _pick_open_near(origin: Vector2, min_d: float, max_d: float, inner: Rect2, dungeon: Node) -> Vector2:
	var safe: Rect2 = inner.grow(-60.0)
	for _i in range(10):
		var cand: Vector2 = origin + Vector2.from_angle(randf() * TAU) * randf_range(min_d, max_d)
		if not safe.has_point(cand):
			continue
		if dungeon != null and dungeon.has_method("is_point_blocked") and bool(dungeon.call("is_point_blocked", cand)):
			continue
		return cand
	return origin.clamp(safe.position, safe.end)

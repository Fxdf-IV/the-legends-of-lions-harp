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
	return {
		"fountain_pos": Vector2(330.0, 1340.0),
		"chest_pos": Vector2(2240.0, 260.0),
		"curse_pos": Vector2(330.0, 832.0),
		"challenge_pos": Vector2(2230.0, 832.0),
		"shrine_pos": Vector2(2160.0, 1280.0),
		"block_rects": [
			Rect2(640, 448, 64, 320), Rect2(640, 448, 256, 64),
			Rect2(1856, 1088, 64, 320), Rect2(1664, 1344, 256, 64),
			Rect2(1152, 1216, 256, 64), Rect2(1856, 384, 320, 64),
		],
		"pillars": [
			Vector2(448, 1150), Vector2(1088, 512), Vector2(1472, 512), Vector2(2240, 832),
			Vector2(1024, 1000), Vector2(832, 1408), Vector2(2304, 1408), Vector2(384, 320),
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

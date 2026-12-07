# scripts/dungeon/arena_grid_nav.gd
# Grade de pathfinding real AStarGrid2D sobre os obstáculos e paredes da arena.
# Elimina mínimos locais ao redor de blocos em L (presets 0, 1 e 2) sem custo alto por frame.
class_name ArenaGridNav
extends RefCounted

const CELL_SIZE: float = 64.0

var _grid: AStarGrid2D = null
var _region: Rect2i = Rect2i(0, 0, 40, 26)


func build(arena: Rect2, inner: Rect2, blocks: Array, pillars: Array, walkable_rects: Array = []) -> void:
	var cols: int = maxi(4, int(ceil(arena.size.x / CELL_SIZE)))
	var rows: int = maxi(4, int(ceil(arena.size.y / CELL_SIZE)))
	_region = Rect2i(0, 0, cols, rows)

	var g := AStarGrid2D.new()
	g.region = _region
	g.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	g.offset = Vector2(CELL_SIZE * 0.5, CELL_SIZE * 0.5)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()

	var use_walk_rects: bool = not walkable_rects.is_empty()
	for y in range(rows):
		for x in range(cols):
			var center := Vector2((x + 0.5) * CELL_SIZE, (y + 0.5) * CELL_SIZE)
			var walkable: bool = false
			if use_walk_rects:
				for wr in walkable_rects:
					if (wr as Rect2).has_point(center):
						walkable = true
						break
			else:
				walkable = inner.has_point(center)
			var solid: bool = not walkable
			if not solid:
				var cell_rect := Rect2(x * CELL_SIZE, y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
				for b in blocks:
					if (b as Rect2).intersects(cell_rect):
						solid = true
						break
			if not solid:
				for p in pillars:
					if center.distance_to(p) < 36.0:
						solid = true
						break
			if solid:
				g.set_point_solid(Vector2i(x, y), true)

	_grid = g


func get_next_direction(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	if _grid == null:
		return Vector2.ZERO
	var c_from: Vector2i = _nearest_free(_to_cell(from_pos))
	var c_to: Vector2i = _nearest_free(_to_cell(to_pos))
	if c_from.x < 0 or c_to.x < 0 or c_from == c_to:
		return Vector2.ZERO
	var pts: PackedVector2Array = _grid.get_point_path(c_from, c_to)
	if pts.size() < 2:
		return Vector2.ZERO
	var wp: Vector2 = pts[1]
	if from_pos.distance_to(wp) < 18.0 and pts.size() >= 3:
		wp = pts[2]
	var delta: Vector2 = wp - from_pos
	return delta.normalized() if delta.length_squared() > 0.01 else Vector2.ZERO


func _to_cell(pos: Vector2) -> Vector2i:
	var cx: int = clampi(int(floor(pos.x / CELL_SIZE)), 0, _region.size.x - 1)
	var cy: int = clampi(int(floor(pos.y / CELL_SIZE)), 0, _region.size.y - 1)
	return Vector2i(cx, cy)


func _nearest_free(c: Vector2i) -> Vector2i:
	if _grid == null:
		return Vector2i(-1, -1)
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var cand := Vector2i(c.x + dx, c.y + dy)
				if _region.has_point(cand) and not _grid.is_point_solid(cand):
					return cand
	return Vector2i(-1, -1)

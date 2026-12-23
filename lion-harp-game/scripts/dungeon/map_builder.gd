# scripts/dungeon/map_builder.gd
# Montagem de cenário 2D top-down HD-2D com normal maps, sombras e oclusores dinâmicos.
class_name MapBuilder
extends RefCounted

const TEX_DIR: String = "res://assets/textures/PNG/"
const SPRITE_DIR: String = "res://assets/sprites/game2d/"

static var _tex_cache: Dictionary = {}
static var _ao_grad_tex: Texture2D = null


static func clear_cache() -> void:
	_tex_cache.clear()
	_ao_grad_tex = null


static func _get_ao_grad() -> Texture2D:
	if _ao_grad_tex == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.0, 0.0, 0.0, 0.44), Color(0.0, 0.0, 0.0, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 16
		gt.height = 32
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		_ao_grad_tex = gt
	return _ao_grad_tex


static func tex(name: String) -> Texture2D:
	var key: String = "t:" + name
	if not _tex_cache.has(key):
		_tex_cache[key] = load(TEX_DIR + name + ".png")
	return _tex_cache[key]


static func sprite_tex(name: String) -> Texture2D:
	var key: String = "s:" + name
	if not _tex_cache.has(key):
		_tex_cache[key] = load(SPRITE_DIR + name + ".png")
	return _tex_cache[key]


# Sprite repetido cobrindo um retângulo (piso, faixas de parede)
static func tiled(parent: Node, texture: Texture2D, rect: Rect2, modulate: Color = Color.WHITE, z: int = -10) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(Vector2.ZERO, rect.size)
	s.position = rect.position
	s.modulate = modulate
	s.z_index = z
	parent.add_child(s)
	return s


static func tiled_lit(parent: Node, texture: Texture2D, rect: Rect2, modulate: Color = Color.WHITE, z: int = -10, normal_strength: float = 2.6) -> Sprite2D:
	return tiled(parent, EnvUtil.normal_canvas_tex(texture, normal_strength), rect, modulate, z)


# Corpo de colisão retangular (camada 1 = cenário)
static func solid_rect(parent: Node, rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = rect.get_center()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func solid_circle(parent: Node, pos: Vector2, radius: float) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


# Bloco de parede visto de cima: tampo com normal map + face frontal + sombra no piso + LightOccluder2D.
static func wall_block(ysort_parent: Node, rect: Rect2, top_tex: Texture2D, face_tex: Texture2D, top_mod: Color, face_mod: Color, face_h: float = 56.0) -> Node2D:
	var root := Node2D.new()
	root.position = Vector2(rect.position.x, rect.end.y)
	ysort_parent.add_child(root)

	var ao := Sprite2D.new()
	ao.texture = _get_ao_grad()
	ao.centered = false
	ao.position = Vector2(-4, 0)
	ao.scale = Vector2((rect.size.x + 8.0) / 16.0, 18.0 / 32.0)
	ao.z_index = -2
	ao.z_as_relative = false
	root.add_child(ao)

	var wall_sh := Polygon2D.new()
	wall_sh.polygon = PackedVector2Array([
		Vector2(-10, 0),
		Vector2(rect.size.x, 0),
		Vector2(rect.size.x + 12, 22),
		Vector2(2, 22),
	])
	wall_sh.color = Color(0.03, 0.02, 0.06, 0.24)
	wall_sh.z_index = -3
	wall_sh.z_as_relative = false
	root.add_child(wall_sh)

	var top_rect := Rect2(Vector2(0, -rect.size.y - face_h * 0.5), Vector2(rect.size.x, rect.size.y))
	var top: Sprite2D = tiled_lit(root, top_tex, top_rect, top_mod, 0, 2.2)
	top.z_as_relative = true
	var bevel := ColorRect.new()
	bevel.color = Color(0.58, 0.59, 0.76, 0.32)
	bevel.position = Vector2(0, -face_h * 0.5 - 3.0)
	bevel.size = Vector2(rect.size.x, 3.0)
	root.add_child(bevel)
	var face_rect := Rect2(Vector2(0, -face_h * 0.5), Vector2(rect.size.x, face_h * 0.5 + 6.0))
	var face: Sprite2D = tiled_lit(root, face_tex, face_rect, face_mod, 0, 3.0)
	face.z_as_relative = true

	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(2, -rect.size.y + 2),
		Vector2(rect.size.x - 2, -rect.size.y + 2),
		Vector2(rect.size.x - 2, -2),
		Vector2(2, -2),
	])
	occ.occluder = poly
	root.add_child(occ)

	solid_rect(root, Rect2(Vector2(0, -rect.size.y), rect.size))
	return root


static func prop(ysort_parent: Node, pos: Vector2, texture: Texture2D, scale: float = 1.0, solid_radius: float = 0.0, cast_shadow: bool = false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.scale = Vector2(scale, scale)
	if texture != null:
		s.offset = Vector2(0, -texture.get_height() * 0.5)
	s.position = pos
	ysort_parent.add_child(s)
	if solid_radius > 0.0:
		var safe_s: float = maxf(scale, 0.01)
		if texture != null:
			var cs: Sprite2D = EnvUtil.make_prop_cast_shadow(texture, 1.0, 0.5, 0.36)
			if cs != null:
				cs.show_behind_parent = true
				cs.position = Vector2(-11.0 / safe_s, 4.0 / safe_s)
				cs.scale = Vector2(1.04, 0.46)
				s.add_child(cs)
		var sh: Sprite2D = EnvUtil.make_shadow(solid_radius * 1.35 / safe_s, 0.48)
		s.add_child(sh)
		solid_circle(s, Vector2.ZERO, solid_radius / safe_s)
	if cast_shadow and solid_radius > 0.0:
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		var r: float = (solid_radius * 0.85) / scale
		var pts := PackedVector2Array()
		for i in range(8):
			var a: float = TAU * i / 8.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.65 - 6.0))
		poly.polygon = pts
		occ.occluder = poly
		s.add_child(occ)
	return s


# Desenha um paredão 2.5D abaixo da borda sul de plataformas/platôs sobre o abismo ou nível inferior.
static func cliff_wall(parent: Node, rect: Rect2, face_tex: Texture2D, face_mod: Color, cliff_h: float = 72.0, z: int = -23) -> void:
	if rect.size.x <= 0.0:
		return
	var bevel := ColorRect.new()
	bevel.position = Vector2(rect.position.x, rect.position.y - 3.0)
	bevel.size = Vector2(rect.size.x, 4.0)
	bevel.color = Color(0.60, 0.62, 0.78, 0.42)
	bevel.z_index = z + 2
	parent.add_child(bevel)

	tiled_lit(parent, face_tex, Rect2(rect.position.x, rect.position.y, rect.size.x, cliff_h), face_mod, z, 2.8)

	var ao := Sprite2D.new()
	ao.texture = _get_ao_grad()
	ao.centered = false
	ao.position = Vector2(rect.position.x, rect.position.y + cliff_h - 2.0)
	ao.scale = Vector2(rect.size.x / 16.0, 26.0 / 32.0)
	ao.z_index = z - 1
	parent.add_child(ao)


# Escadaria de pedra 2.5D conectando dois níveis de altura (dir: "up", "down", "left", "right").
static func stair_ramp(parent: Node, rect: Rect2, dir: String, step_tex: Texture2D, mod: Color, z: int = -18) -> void:
	tiled_lit(parent, step_tex, rect, mod, z, 2.4)
	var is_vert: bool = dir == "up" or dir == "down"
	var steps: int = maxi(4, int((rect.size.y if is_vert else rect.size.x) / 28.0))
	for i in range(steps):
		var t: float = float(i) / float(steps)
		var shade: float = (0.10 + 0.16 * (1.0 - t)) if (dir == "up" or dir == "left") else (0.10 + 0.16 * t)
		var tread := ColorRect.new()
		if is_vert:
			var sy: float = rect.position.y + rect.size.y * t
			tread.position = Vector2(rect.position.x + 6.0, sy)
			tread.size = Vector2(rect.size.x - 12.0, 4.0)
		else:
			var sx: float = rect.position.x + rect.size.x * t
			tread.position = Vector2(sx, rect.position.y + 6.0)
			tread.size = Vector2(4.0, rect.size.y - 12.0)
		tread.color = Color(0.0, 0.0, 0.0, shade)
		tread.z_index = z + 1
		parent.add_child(tread)
		var hi := ColorRect.new()
		hi.position = tread.position + (Vector2(0, -2) if is_vert else Vector2(-2, 0))
		hi.size = Vector2(tread.size.x, 2.0) if is_vert else Vector2(2.0, tread.size.y)
		hi.color = Color(0.75, 0.78, 0.92, 0.18)
		hi.z_index = z + 1
		parent.add_child(hi)


# Constrói colisão estanque ao redor das plataformas caminháveis sobre o abismo (grade 64 px)
# e gera paredões de abismo na borda sul + muretas de contorno nas bordas expostas.
static func build_abyss_borders(parent: Node, arena: Rect2, walkable_rects: Array, cliff_tex: Texture2D, trim_tex: Texture2D, wall_tint: Color) -> void:
	const CELL: float = 64.0
	var cols: int = maxi(4, int(ceil(arena.size.x / CELL)))
	var rows: int = maxi(4, int(ceil(arena.size.y / CELL)))
	var grid: Array = []
	for y in range(rows):
		var row := PackedByteArray()
		row.resize(cols)
		for x in range(cols):
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var ok: bool = false
			for wr in walkable_rects:
				if (wr as Rect2).has_point(c):
					ok = true
					break
			row[x] = 1 if ok else 0
		grid.append(row)

	# 1) Colisores mesclados horizontalmente em toda célula de abismo adjacente (8 direções) a piso caminhável
	for y in range(rows):
		var run_start: int = -1
		for x in range(cols + 1):
			var needs_solid: bool = false
			if x < cols and grid[y][x] == 0:
				for dy in range(-1, 2):
					var ny: int = y + dy
					if ny < 0 or ny >= rows:
						continue
					for dx in range(-1, 2):
						var nx: int = x + dx
						if nx >= 0 and nx < cols and grid[ny][nx] == 1:
							needs_solid = true
							break
					if needs_solid:
						break
			if needs_solid and run_start < 0:
				run_start = x
			elif not needs_solid and run_start >= 0:
				solid_rect(parent, Rect2(run_start * CELL, y * CELL, (x - run_start) * CELL, CELL))
				run_start = -1

	# Limite externo absoluto da arena (para projéteis/câmera/margens externas)
	solid_rect(parent, Rect2(-64, -64, arena.size.x + 128, 64))
	solid_rect(parent, Rect2(-64, arena.size.y, arena.size.x + 128, 64))
	solid_rect(parent, Rect2(-64, 0, 64, arena.size.y))
	solid_rect(parent, Rect2(arena.size.x, 0, 64, arena.size.y))

	# 2) Bordas visuais das plataformas voltadas para o abismo
	var curb_col: Color = wall_tint.darkened(0.32)
	for y in range(rows):
		# Borda Sul: paredão descendo para o abismo
		var rs: int = -1
		for x in range(cols + 1):
			var south_drop: bool = x < cols and grid[y][x] == 1 and (y + 1 >= rows or grid[y + 1][x] == 0)
			if south_drop and rs < 0:
				rs = x
			elif not south_drop and rs >= 0:
				cliff_wall(parent, Rect2(rs * CELL, (y + 1) * CELL, (x - rs) * CELL, 0.0), cliff_tex, wall_tint.darkened(0.38), 76.0, -23)
				rs = -1
		# Borda Norte: mureta baixa/beiral superior
		var rn: int = -1
		for x in range(cols + 1):
			var north_edge: bool = x < cols and grid[y][x] == 1 and (y - 1 < 0 or grid[y - 1][x] == 0)
			if north_edge and rn < 0:
				rn = x
			elif not north_edge and rn >= 0:
				tiled_lit(parent, trim_tex, Rect2(rn * CELL, y * CELL - 10.0, (x - rn) * CELL, 14.0), curb_col, -17, 2.4)
				rn = -1

	# Bordas Oeste/Leste: mureta lateral fina
	for x in range(cols):
		var rw: int = -1
		var re: int = -1
		for y in range(rows + 1):
			var west_edge: bool = y < rows and grid[y][x] == 1 and (x - 1 < 0 or grid[y][x - 1] == 0)
			if west_edge and rw < 0:
				rw = y
			elif not west_edge and rw >= 0:
				tiled_lit(parent, trim_tex, Rect2(x * CELL - 8.0, rw * CELL, 12.0, (y - rw) * CELL), curb_col, -17, 2.4)
				rw = -1
			var east_edge: bool = y < rows and grid[y][x] == 1 and (x + 1 >= cols or grid[y][x + 1] == 0)
			if east_edge and re < 0:
				re = y
			elif not east_edge and re >= 0:
				tiled_lit(parent, trim_tex, Rect2((x + 1) * CELL - 4.0, re * CELL, 12.0, (y - re) * CELL), curb_col, -17, 2.4)
				re = -1

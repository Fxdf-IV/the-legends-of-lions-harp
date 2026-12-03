# scripts/vfx/ambience.gd
# Ambientação compartilhada por dungeon e taverna (DESIGN.md: pedra fria + pontos âmbar;
# madeira/cobre quente). Tudo fica abaixo das entidades e com contraste subordinado às silhuetas.
class_name Ambience
extends RefCounted

const DECAL_DIR: String = "res://assets/sprites/game2d/decals/"
const FOG_SHADER: Shader = preload("res://assets/shaders/ground_fog.gdshader")
const SHAFT_SHADER: Shader = preload("res://assets/shaders/light_shaft.gdshader")

static var _decal_cache: Dictionary = {}


static func clear_cache() -> void:
	_decal_cache.clear()


static func _noise_tex(seed: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	return t


# Névoa rasteira: fica sobre o piso (z -14) e abaixo de props, personagens e antecipações.
static func add_ground_fog(parent: Node, rect: Rect2, color: Color, density: float, z: int = -14) -> ColorRect:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = z
	var mat := ShaderMaterial.new()
	mat.shader = FOG_SHADER
	mat.set_shader_parameter("noise_a", _noise_tex(11, 0.012))
	mat.set_shader_parameter("noise_b", _noise_tex(29, 0.02))
	mat.set_shader_parameter("fog_color", color)
	mat.set_shader_parameter("density", density)
	mat.set_shader_parameter("rect_size", rect.size)
	r.material = mat
	parent.add_child(r)
	return r


# Feixe de luz inclinado saindo de uma janela/grade, com poeira flutuando dentro dele.
static func add_light_shaft(parent: Node, origin: Vector2, length: float, slant: float, top_w: float, bottom_w: float, color: Color, alpha: float, phase: float, z: int = -13) -> Polygon2D:
	var poly := Polygon2D.new()
	var end: Vector2 = origin + Vector2(slant, length)
	poly.polygon = PackedVector2Array([
		origin + Vector2(-top_w * 0.5, 0), origin + Vector2(top_w * 0.5, 0),
		end + Vector2(bottom_w * 0.5, 0), end + Vector2(-bottom_w * 0.5, 0),
	])
	var top := Color(color.r, color.g, color.b, alpha)
	var bottom := Color(color.r, color.g, color.b, 0.0)
	poly.vertex_colors = PackedColorArray([top, top, bottom, bottom])
	poly.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_SHADER
	mat.set_shader_parameter("phase", phase)
	poly.material = mat
	poly.z_index = z
	parent.add_child(poly)
	var motes := EnvUtil.make_embers(Color(color.r, color.g, color.b, 0.55), Color(color.r, color.g, color.b, 0.0), 8, Vector2(bottom_w * 0.3, length * 0.35), 6.0, 5.0)
	motes.position = origin + Vector2(slant * 0.5, length * 0.5)
	motes.gravity = Vector2(slant / maxf(length, 1.0) * 4.0, 2.0)
	motes.z_index = z + 1
	parent.add_child(motes)
	return poly


static func decal_tex(decal_name: String) -> Texture2D:
	if not _decal_cache.has(decal_name):
		_decal_cache[decal_name] = load(DECAL_DIR + decal_name + ".png")
	return _decal_cache[decal_name]


# Espalha decalques (rachaduras, entulho, ossos...) com semente fixa, evitando áreas bloqueadas.
# weights: {"crack": 5, "rubble": 3, ...}; variants: {"crack": 3, ...} (arquivos nome_0..n-1).
static func scatter_decals(parent: Node, rect: Rect2, weights: Dictionary, variants: Dictionary, count: int, seed: int, avoid: Callable, modulate: Color, z: int = -17) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var total: float = 0.0
	for k in weights:
		total += float(weights[k])
	var placed: int = 0
	var attempts: int = 0
	while placed < count and attempts < count * 8:
		attempts += 1
		var p := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if avoid.is_valid() and bool(avoid.call(p)):
			continue
		var roll: float = rng.randf() * total
		var kind: String = ""
		for k in weights:
			roll -= float(weights[k])
			if roll <= 0.0:
				kind = k
				break
		if kind == "":
			kind = weights.keys()[0]
		var tex: Texture2D = decal_tex("%s_%d" % [kind, rng.randi() % int(variants.get(kind, 1))])
		if tex == null:
			continue
		var s := Sprite2D.new()
		s.texture = tex
		s.position = p.round()
		s.flip_h = rng.randf() < 0.5
		s.flip_v = kind in ["crack", "moss", "stain", "straw"] and rng.randf() < 0.5
		# rachaduras giram em passos de 90° (sem serrilhar o pixel art); o resto fica alinhado
		if kind == "crack" and rng.randf() < 0.35:
			s.rotation = PI * 0.5
		s.scale = Vector2(2.0, 2.0) if kind in ["crack", "moss", "puddle", "stain"] else Vector2(1.5, 1.5)
		s.modulate = modulate
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_index = z
		parent.add_child(s)
		placed += 1


# Teia nos cantos: flip escolhe o canto (a arte tem o canto no topo-esquerdo).
static func add_cobweb(parent: Node, pos: Vector2, flip_h: bool, flip_v: bool, modulate: Color, z: int = -15) -> void:
	var s := Sprite2D.new()
	s.texture = decal_tex("cobweb_0")
	s.centered = false
	s.flip_h = flip_h
	s.flip_v = flip_v
	s.scale = Vector2(2.0, 2.0)
	s.position = pos - Vector2(104.0 if flip_h else 0.0, 104.0 if flip_v else 0.0)
	s.modulate = modulate
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = z
	parent.add_child(s)

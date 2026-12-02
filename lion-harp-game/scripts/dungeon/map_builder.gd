# scripts/dungeon/map_builder.gd
# Montagem de cenário 2D top-down com as texturas Kenney (CC0) do projeto.
class_name MapBuilder
extends RefCounted

const TEX_DIR: String = "res://assets/textures/PNG/"
const SPRITE_DIR: String = "res://assets/sprites/game2d/"


static func tex(name: String) -> Texture2D:
	return load(TEX_DIR + name + ".png")


static func sprite_tex(name: String) -> Texture2D:
	return load(SPRITE_DIR + name + ".png")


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


# Bloco de parede visto de cima: tampo escuro + face frontal de tijolos.
# O nó fica na base do bloco para ordenar corretamente com y-sort.
static func wall_block(ysort_parent: Node, rect: Rect2, top_tex: Texture2D, face_tex: Texture2D, top_mod: Color, face_mod: Color, face_h: float = 56.0) -> Node2D:
	var root := Node2D.new()
	root.position = Vector2(rect.position.x, rect.end.y)
	ysort_parent.add_child(root)
	var top_rect := Rect2(Vector2(0, -rect.size.y - face_h * 0.5), Vector2(rect.size.x, rect.size.y))
	var top: Sprite2D = tiled(root, top_tex, top_rect, top_mod, 0)
	top.z_as_relative = true
	var face_rect := Rect2(Vector2(0, -face_h * 0.5), Vector2(rect.size.x, face_h * 0.5 + 6.0))
	var face: Sprite2D = tiled(root, face_tex, face_rect, face_mod, 0)
	face.z_as_relative = true
	solid_rect(root, Rect2(Vector2(0, -rect.size.y), rect.size))
	return root


static func prop(ysort_parent: Node, pos: Vector2, texture: Texture2D, scale: float = 1.0, solid_radius: float = 0.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.scale = Vector2(scale, scale)
	if texture != null:
		s.offset = Vector2(0, -texture.get_height() * 0.5)
	s.position = pos
	ysort_parent.add_child(s)
	if solid_radius > 0.0:
		solid_circle(s, Vector2.ZERO, solid_radius / scale)
	return s

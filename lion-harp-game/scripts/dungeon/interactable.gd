# scripts/dungeon/interactable.gd
# Objeto com interação por tecla (E): contorno dourado via shader ao se aproximar.
class_name Interactable
extends Node2D

signal interacted(hero: Node)

var prompt: String = "Interagir"
var interact_radius: float = 80.0
var enabled: bool = true
var sprite: Sprite2D
var cast_shadow: Sprite2D = null
var _pulse: float = 0.0
var _mat: ShaderMaterial = null
var _outline_w: float = 0.0


static func create(parent: Node, pos: Vector2, texture: Texture2D, p_prompt: String, tex_scale: float = 1.0, solid_radius: float = 0.0) -> Interactable:
	var it := Interactable.new()
	it.position = pos
	it.prompt = p_prompt
	if solid_radius > 0.0:
		it.add_child(EnvUtil.make_shadow(solid_radius * 1.25, 0.45))
		if texture != null:
			it.cast_shadow = EnvUtil.make_prop_cast_shadow(texture, tex_scale, 0.5, 0.36)
			if it.cast_shadow != null:
				it.cast_shadow.show_behind_parent = true
				it.add_child(it.cast_shadow)
	it.sprite = Sprite2D.new()
	it.sprite.texture = texture
	it.sprite.scale = Vector2(tex_scale, tex_scale)
	if texture != null:
		it.sprite.offset = Vector2(0, -texture.get_height() * 0.5)
	it._mat = EnvUtil.make_entity_material()
	it._mat.set_shader_parameter("outline_color", Color(1.0, 0.85, 0.4, 1.0))
	it.sprite.material = it._mat
	it.add_child(it.sprite)
	if solid_radius > 0.0:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = solid_radius
		col.shape = shape
		body.add_child(col)
		it.add_child(body)
	parent.add_child(it)
	return it


func _ready() -> void:
	add_to_group("interactable")


func can_interact() -> bool:
	return enabled


func get_prompt() -> String:
	return prompt


func set_texture(texture: Texture2D) -> void:
	sprite.texture = texture
	if texture != null:
		sprite.offset = Vector2(0, -texture.get_height() * 0.5)
	if cast_shadow != null:
		cast_shadow.texture = texture
		if texture != null:
			cast_shadow.offset = Vector2(0, -texture.get_height() * 0.5)


func interact(hero: Node) -> void:
	if enabled:
		interacted.emit(hero)


func _process(delta: float) -> void:
	_pulse += delta
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	var near: bool = enabled and hero != null and hero.get("current_interactable") == self
	var target_w: float = 1.6 if near else 0.0
	_outline_w = lerpf(_outline_w, target_w, 0.25)
	if _mat != null:
		_mat.set_shader_parameter("outline_width", _outline_w)
		var rim_a: float = (0.28 + 0.16 * sin(_pulse * 6.0)) if near else 0.0
		_mat.set_shader_parameter("rim_color", Color(1.0, 0.88, 0.45, rim_a))

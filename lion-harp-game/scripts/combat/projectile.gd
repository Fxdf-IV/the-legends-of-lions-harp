# scripts/combat/projectile.gd
# Projétil hostil simples (atirador e chefe). Colide com paredes e com o herói.
class_name Projectile
extends Node2D

var velocity: Vector2 = Vector2.ZERO
var damage: int = 5
var radius: float = 8.0
var life: float = 4.5
var _sprite: Sprite2D
var _glow: Color = Color(0.4, 1.0, 0.9)


static func spawn(parent: Node, pos: Vector2, vel: Vector2, dmg: int, tex_name: String, p_radius: float) -> Projectile:
	var p := Projectile.new()
	p.position = pos
	p.velocity = vel
	p.damage = dmg
	p.radius = p_radius
	p.z_index = 8
	if tex_name == "boss_orb":
		p._glow = Color(0.8, 0.4, 1.0)
	p._sprite = Sprite2D.new()
	p._sprite.texture = load("res://assets/sprites/game2d/%s.png" % tex_name)
	p._sprite.modulate = Color(1.8, 1.8, 1.8)
	p.self_modulate = Color(1.9, 1.9, 1.9)
	p.add_child(p._sprite)
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and dungeon.has_method("is_point_blocked") and dungeon.is_point_blocked(global_position + Vector2(0, 42)):
		BurstFX.spawn(get_parent(), global_position, _glow, 16.0, 5, false, 0.25)
		queue_free()
		return
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	if hero != null and hero.global_position.distance_to(global_position + Vector2(0, 42)) < radius + 18.0:
		if hero.has_method("take_damage"):
			hero.take_damage(damage, self)
		BurstFX.spawn(get_parent(), global_position, _glow, 18.0, 6, false, 0.25)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius * 1.8, Color(_glow.r, _glow.g, _glow.b, 0.18))

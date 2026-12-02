# scripts/dungeon/pickup.gd
# Coletáveis da run: gemas de XP e moedas. Atraídos pelo herói dentro do raio de coleta.
class_name Pickup
extends Node2D

var kind: String = "xp"   # "xp" | "gold"
var value: int = 1
var _vel: Vector2 = Vector2.ZERO
var _attracted: bool = false
var _t: float = 0.0
var _sprite: Sprite2D


static func spawn(parent: Node, pos: Vector2, p_kind: String, p_value: int) -> Pickup:
	var p := Pickup.new()
	p.kind = p_kind
	p.value = p_value
	p.position = pos + Vector2(randf_range(-12, 12), randf_range(-8, 8))
	p._sprite = Sprite2D.new()
	var tex_name: String = "gold"
	if p_kind == "xp":
		tex_name = "xp_gem_big" if p_value >= 5 else "xp_gem"
	p._sprite.texture = load("res://assets/sprites/game2d/%s.png" % tex_name)
	p._sprite.scale = Vector2(0.8, 0.8)
	p.add_child(p._sprite)
	p.add_to_group("pickup")
	parent.add_child(p)
	return p


func _process(delta: float) -> void:
	_t += delta
	var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
	if hero == null or (hero.has_method("is_dead") and hero.is_dead()):
		_sprite.position.y = -8.0 + sin(_t * 4.0) * 3.0
		return
	var target: Vector2 = hero.global_position + Vector2(0, -30)
	var to: Vector2 = target - global_position
	var d: float = to.length()
	if not _attracted and d < RunData.get_pickup_radius():
		_attracted = true
	if _attracted:
		_vel = _vel.move_toward(to.normalized() * 620.0, 2400.0 * delta)
		position += _vel * delta
		if d < 22.0:
			_collect()
	else:
		_sprite.position.y = -8.0 + sin(_t * 4.0) * 3.0


func attract() -> void:
	_attracted = true


func _collect() -> void:
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if kind == "xp":
		AudioManager.play("pickup", 0.35, 0.15)
		if dungeon != null and dungeon.has_method("on_xp_collected"):
			dungeon.on_xp_collected(value)
	else:
		AudioManager.play("pickup", 0.45, 0.0)
		RunData.add_gold(value)
	queue_free()

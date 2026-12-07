# scripts/combat/hero_projectile.gd
# Projéteis mágicos/à distância lançados por heróis (com pooling, varredura de parede, pierce e AoE).
class_name HeroProjectile
extends Node2D

static var _pool: Array[HeroProjectile] = []


static func clear_pool() -> void:
	for p in _pool:
		if is_instance_valid(p):
			p.queue_free()
	_pool.clear()


var dir: Vector2 = Vector2.RIGHT
var speed: float = 520.0
var damage: float = 14.0
var knockback: float = 120.0
var slot: int = 0
var hero_ref: Node2D = null
var crit: bool = false
var pierce: int = 0
var aoe_radius: float = 0.0
var radius: float = 10.0
var life: float = 1.4
var color: Color = Color(0.45, 0.88, 1.0)
var _hit_ids: Dictionary = {}
var _t: float = 0.0


static func spawn(
	parent: Node,
	pos: Vector2,
	p_dir: Vector2,
	p_speed: float,
	p_damage: float,
	p_slot: int,
	p_hero: Node2D,
	opts: Dictionary = {}
) -> HeroProjectile:
	if parent == null or not is_instance_valid(parent):
		return null
	var pr: HeroProjectile = null
	while not _pool.is_empty():
		var cand: HeroProjectile = _pool.pop_back()
		if is_instance_valid(cand):
			pr = cand
			break
	if pr == null:
		pr = HeroProjectile.new()
	pr.position = pos
	pr.dir = p_dir.normalized() if p_dir.length_squared() > 0.0001 else Vector2.RIGHT
	pr.speed = p_speed
	pr.damage = p_damage
	pr.slot = p_slot
	pr.hero_ref = p_hero
	pr.crit = bool(opts.get("crit", false))
	pr.pierce = maxi(0, int(opts.get("pierce", 0)))
	pr.aoe_radius = maxf(0.0, float(opts.get("aoe_radius", 0.0)))
	pr.knockback = float(opts.get("knockback", 120.0))
	pr.life = maxf(0.15, float(opts.get("life", 1.25)))
	pr.radius = float(opts.get("radius", 10.0))
	pr.color = opts.get("color", Color(0.45, 0.88, 1.0))
	pr._hit_ids.clear()
	pr._t = 0.0
	pr.z_index = 14
	pr.visible = true
	pr.set_process(true)
	parent.add_child(pr)
	return pr


func _process(delta: float) -> void:
	_t += delta
	life -= delta
	if life <= 0.0:
		_release()
		return
	var prev_pos: Vector2 = position
	var next_pos: Vector2 = position + dir * speed * delta
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and (dungeon.has_method("is_point_solid") or dungeon.has_method("is_point_blocked")):
		var use_solid: bool = dungeon.has_method("is_point_solid")
		for step_i in range(1, 4):
			var check_p: Vector2 = prev_pos.lerp(next_pos, float(step_i) / 3.0)
			if (dungeon.is_point_solid(check_p) if use_solid else dungeon.is_point_blocked(check_p)):
				_detonate(check_p, null)
				_release()
				return
	position = next_pos

	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var oid: int = e.get_instance_id()
		if _hit_ids.has(oid):
			continue
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		var target_pos: Vector2 = (e as Node2D).global_position + Vector2(0, -18)
		if global_position.distance_to(target_pos) <= radius + er + 8.0:
			_hit_ids[oid] = true
			if aoe_radius > 0.0:
				_detonate(global_position, e)
				_release()
				return
			else:
				_apply_direct_hit(e, 1.0)
				if pierce <= 0:
					BurstFX.spawn(get_parent(), global_position, color, 28.0, 6, false, 0.22)
					_release()
					return
				pierce -= 1
	queue_redraw()


func _apply_direct_hit(enemy: Node, mult: float) -> void:
	if enemy == null or not is_instance_valid(enemy) or bool(enemy.get("dead")):
		return
	var h: Node2D = hero_ref if is_instance_valid(hero_ref) else self
	Combat.hit_with_weapon(h, enemy, damage * mult, slot, crit, dir * knockback)


func _detonate(pos: Vector2, direct_target: Node) -> void:
	if aoe_radius <= 0.0:
		BurstFX.spawn(get_parent(), pos, color, 26.0, 6, false, 0.2)
		return
	BurstFX.spawn(get_parent(), pos, color, aoe_radius, 16, true, 0.36)
	AudioManager.play_at("explosion" if aoe_radius >= 65.0 else "hit", pos, 0.5, 0.15)
	if direct_target != null and is_instance_valid(direct_target):
		_apply_direct_hit(direct_target, 1.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e == direct_target or bool(e.get("dead")):
			continue
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		if pos.distance_to((e as Node2D).global_position) <= aoe_radius + er:
			if Combat.has_line_of_sight(get_tree(), pos, (e as Node2D).global_position):
				_apply_direct_hit(e, 0.78)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius * 1.35, Color(color.r, color.g, color.b, 0.28))
	draw_circle(Vector2.ZERO, radius * 0.75, color)
	draw_circle(Vector2.ZERO, radius * 0.36, Color(1.0, 1.0, 1.0, 0.92))
	draw_line(-dir * radius * 1.9, Vector2.ZERO, Color(color.r, color.g, color.b, 0.65), radius * 0.6)


func _release() -> void:
	set_process(false)
	if get_parent() != null:
		get_parent().remove_child(self)
	if _pool.size() < 80:
		_pool.append(self)
	else:
		queue_free()

# scripts/combat/hazard_zone.gd
# Zona de efeito persistente no solo (veneno, chamas, runa/armadilha).
# Suporta dano hostil (contra o herói) ou aliado (contra inimigos).
class_name HazardZone
extends Node2D

var radius: float = 55.0
var duration: float = 4.0
var life: float = 4.0
var tick_interval: float = 0.6
var damage: float = 8.0
var color: Color = Color(0.48, 0.95, 0.30)
var hostile: bool = true
var _tick_t: float = 0.15
var _anim_t: float = 0.0


static func spawn(
	parent: Node,
	pos: Vector2,
	p_radius: float,
	p_duration: float,
	p_dmg: float,
	p_tick: float,
	p_color: Color,
	p_hostile: bool = true
) -> HazardZone:
	if parent == null or not is_instance_valid(parent):
		return null
	var hz := HazardZone.new()
	hz.position = pos
	hz.radius = p_radius
	hz.duration = maxf(0.1, p_duration)
	hz.life = hz.duration
	hz.damage = p_dmg
	hz.tick_interval = maxf(0.1, p_tick)
	hz.color = p_color
	hz.hostile = p_hostile
	hz._tick_t = 0.12
	hz.z_index = -1
	parent.add_child(hz)
	return hz


func _process(delta: float) -> void:
	_anim_t += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = tick_interval
		_apply_tick()
	queue_redraw()


func _apply_tick() -> void:
	if not is_inside_tree():
		return
	if hostile:
		var hero: Node2D = get_tree().get_first_node_in_group("hero") as Node2D
		if hero != null and is_instance_valid(hero):
			if hero.has_method("is_invulnerable") and bool(hero.is_invulnerable()):
				return
			if global_position.distance_to(hero.global_position) <= radius + 16.0:
				if hero.has_method("take_damage"):
					hero.take_damage(maxi(1, int(round(damage))), self)
	else:
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
			if global_position.distance_to((e as Node2D).global_position) <= radius + er:
				if e.has_method("take_hit"):
					var hd: float = e.take_hit(damage, {"color": color})
					if hd > 0.0 and RunData.has_method("record_damage"):
						RunData.record_damage("Zona Elemental", hd)


func _draw() -> void:
	var fade: float = clampf(life / minf(0.6, duration), 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_anim_t * 6.0)
	var hc: bool = bool(SaveManager.get_setting("high_contrast"))
	var draw_col: Color = (Color(1.0, 0.38, 0.82) if hostile else Color(0.22, 0.92, 1.0)) if hc else color
	var edge_width: float = 3.6 if hc else 2.5
	var edge_alpha: float = (0.85 + 0.10 * pulse) * fade if hc else (0.55 + 0.25 * pulse) * fade
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
	draw_circle(Vector2.ZERO, radius, Color(draw_col.r, draw_col.g, draw_col.b, (0.16 + 0.06 * pulse) * fade))
	draw_circle(Vector2.ZERO, radius * 0.58, Color(draw_col.r, draw_col.g, draw_col.b, 0.22 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(draw_col.r, draw_col.g, draw_col.b, edge_alpha), edge_width)
	if hc and hostile:
		draw_arc(Vector2.ZERO, radius * 0.78, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.78 * fade), 1.8)
	for i in range(4):
		var a: float = _anim_t * 1.4 + i * TAU * 0.25
		var bp := Vector2(cos(a), sin(a)) * (radius * (0.35 + 0.35 * fmod(_anim_t * 0.8 + i * 0.3, 1.0)))
		draw_circle(bp, 3.2, Color(minf(1.0, draw_col.r + 0.25), minf(1.0, draw_col.g + 0.25), minf(1.0, draw_col.b + 0.25), 0.65 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

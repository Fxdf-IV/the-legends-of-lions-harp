# scripts/combat/hero_projectile.gd
# Projéteis mágicos/à distância lançados por heróis (com pooling, varredura de parede, pierce e AoE).
class_name HeroProjectile
extends Node2D

static var _pool: Array[HeroProjectile] = []

# O corpo voador é SPRITE da biblioteca `pixelfx`, nunca polígono desenhado em código
# (docs/GUIA_VFX_2D.md §2.1). Desenhar a forma em GDScript reintroduz borda dura e
# paleta chapada dentro do combate — foi assim que nasceu a "colagem de revista".
const SHEET_BY_SPELL: Dictionary = {
	"flame_dart": "proj-flame-dart",
	"arcane_missile": "proj-arcane-missile",
	"chromatic_orb": "proj-chromatic-orb",
}
const SHEET_FALLBACK: String = "proj-arcane-missile"


static func _seg_to_seg_dist_sq(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a0, a1, b0, b1) != null:
		return 0.0
	var c0: Vector2 = Geometry2D.get_closest_point_to_segment(a0, b0, b1)
	var c1: Vector2 = Geometry2D.get_closest_point_to_segment(a1, b0, b1)
	var c2: Vector2 = Geometry2D.get_closest_point_to_segment(b0, a0, a1)
	var c3: Vector2 = Geometry2D.get_closest_point_to_segment(b1, a0, a1)
	return minf(minf(a0.distance_squared_to(c0), a1.distance_squared_to(c1)), minf(b0.distance_squared_to(c2), b1.distance_squared_to(c3)))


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
var homing: float = 0.0
var effect: String = ""
var spell_id: String = ""
var ambush: bool = false   # disparado de dentro da furtividade (Oportunista)
var color: Color = Color(0.45, 0.88, 1.0)
var _hit_ids: Dictionary = {}

var _body: AnimatedSprite2D = null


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
	pr.homing = maxf(0.0, float(opts.get("homing", 0.0)))
	pr.effect = String(opts.get("effect", ""))
	pr.spell_id = String(opts.get("spell_id", ""))
	pr.ambush = bool(opts.get("ambush", false))
	pr.color = opts.get("color", Color(0.45, 0.88, 1.0))
	pr._hit_ids.clear()
	pr._attach_body(opts)
	pr.z_index = 14
	pr.visible = true
	pr.set_process(true)
	parent.add_child(pr)
	return pr


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_release()
		return
	if homing > 0.0:
		var best_e: Node2D = null
		var best_d: float = 460.0
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or bool(e.get("dead")) or _hit_ids.has(e.get_instance_id()):
				continue
			var d: float = (e as Node2D).global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best_e = e as Node2D
		if best_e != null:
			var want_ang: float = (best_e.global_position + Vector2(0, -30) - global_position).angle()
			var cur_ang: float = dir.angle()
			var diff: float = wrapf(want_ang - cur_ang, -PI, PI)
			dir = Vector2.from_angle(cur_ang + clampf(diff, -homing * delta, homing * delta))
	var prev_pos: Vector2 = position
	var next_pos: Vector2 = position + dir * speed * delta
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and (dungeon.has_method("is_point_solid") or dungeon.has_method("is_point_blocked")):
		var use_solid: bool = dungeon.has_method("is_point_solid")
		for step_i in range(1, 4):
			var check_p: Vector2 = prev_pos.lerp(next_pos, float(step_i) / 3.0)
			var ground_p: Vector2 = check_p + (Vector2(0, 24.0) if spell_id != "" else Vector2.ZERO)
			if (dungeon.is_point_solid(ground_p) if use_solid else dungeon.is_point_blocked(ground_p)):
				_detonate(check_p, null)
				_release()
				return
	var prev_global: Vector2 = global_position
	position = next_pos
	var next_global: Vector2 = global_position
	if _body != null and is_instance_valid(_body):
		_body.rotation = dir.angle()

	var hit_candidates: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var oid: int = e.get_instance_id()
		if _hit_ids.has(oid):
			continue
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		var e_pos: Vector2 = (e as Node2D).global_position
		var foot_p: Vector2 = e_pos + Vector2(0, -4.0)
		var head_p: Vector2 = e_pos + Vector2(0, -48.0)
		var hit_r: float = radius + er + 9.0
		if _seg_to_seg_dist_sq(prev_global, next_global, foot_p, head_p) <= hit_r * hit_r:
			hit_candidates.append({
				"node": e,
				"oid": oid,
				"along": (e_pos - prev_global).dot(dir),
			})
	if hit_candidates.size() > 1:
		hit_candidates.sort_custom(func(a, b): return float(a["along"]) < float(b["along"]))
	var seg_len: float = prev_global.distance_to(next_global)
	for cand in hit_candidates:
		var e: Node = cand["node"]
		var oid: int = int(cand["oid"])
		if not is_instance_valid(e) or bool(e.get("dead")) or _hit_ids.has(oid):
			continue
		_hit_ids[oid] = true
		var hit_pos: Vector2 = prev_global + dir * clampf(float(cand["along"]), 0.0, seg_len) if seg_len > 0.01 else next_global
		if aoe_radius > 0.0:
			global_position = hit_pos
			_detonate(hit_pos, e)
			_release()
			return
		else:
			_apply_direct_hit(e, 1.0)
			if pierce <= 0:
				global_position = hit_pos
				_spawn_impact(hit_pos)
				_release()
				return
			pierce -= 1
			BurstFX.spawn(get_parent(), hit_pos, color, 20.0, 4, false, 0.16)


func _apply_direct_hit(enemy: Node, mult: float) -> void:
	if enemy == null or not is_instance_valid(enemy) or bool(enemy.get("dead")):
		return
	var h: Node2D = hero_ref if is_instance_valid(hero_ref) else self
	var dmg: float = damage * mult
	var is_crit: bool = crit
	if h.has_method("modify_projectile_hit"):
		var mod: Dictionary = h.modify_projectile_hit(enemy, dmg, is_crit, ambush)
		dmg = float(mod["damage"])
		is_crit = bool(mod["crit"])
	Combat.hit_with_weapon(h, enemy, dmg, slot, is_crit, dir * knockback)
	if is_crit:
		AudioManager.play_at("crit", global_position, 0.70, 0.06)
	elif effect in ["chill", "chill_vuln"]:
		AudioManager.play_at("ice_hit", global_position, 0.56, 0.10)
	else:
		AudioManager.play_variant("hit", 3, 0.54, 0.09)
	if is_instance_valid(hero_ref) and hero_ref.has_method("add_shake"):
		hero_ref.add_shake(2.6 if is_crit else 1.3)
	if not is_instance_valid(enemy) or bool(enemy.get("dead")):
		return
	match effect:
		"burn":
			if enemy.has_method("apply_burn"):
				enemy.apply_burn(maxf(3.0, damage * 0.25), 2.5)
		"chill":
			if enemy.has_method("apply_chill"):
				enemy.apply_chill(0.38, 3.0)
		"chill_vuln":
			if enemy.has_method("apply_chill"):
				enemy.apply_chill(0.28, 3.0)
			if enemy.has_method("apply_vulnerable"):
				enemy.apply_vulnerable(3.0)


func _detonate(pos: Vector2, direct_target: Node) -> void:
	if aoe_radius <= 0.0:
		BurstFX.spawn(get_parent(), pos, color, 26.0, 6, false, 0.2)
		return
	BurstFX.spawn(get_parent(), pos, color, aoe_radius, 16, true, 0.36)
	if spell_id == "chromatic_orb" and aoe_radius >= 110.0 and get_parent() != null:
		PixelFX.spawn(get_parent(), "wild-ignition", pos, {
			"scale": Vector2(0.48, 0.48),
			"modulate": Color(color.r * 1.2, color.g * 1.2, color.b * 1.2, 0.95),
			"speed_scale": 1.55,
			"z_index": 7,
		})
	AudioManager.play_at("explosion" if aoe_radius >= 65.0 else "hit", pos, 0.5, 0.15)
	if is_instance_valid(hero_ref) and hero_ref.has_method("add_shake"):
		hero_ref.add_shake(3.8 if aoe_radius >= 110.0 else 2.2)
	if direct_target != null and is_instance_valid(direct_target):
		_apply_direct_hit(direct_target, 1.0)
	var ground_pos: Vector2 = pos + (Vector2(0, 22.0) if spell_id != "" else Vector2.ZERO)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e == direct_target or bool(e.get("dead")):
			continue
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		if ground_pos.distance_to((e as Node2D).global_position) <= aoe_radius + er:
			if Combat.has_line_of_sight(get_tree(), ground_pos, (e as Node2D).global_position):
				_apply_direct_hit(e, 0.78)


# Acerto com assinatura própria por magia (antes todas terminavam no mesmo estouro)
func _spawn_impact(pos: Vector2) -> void:
	var world: Node = get_parent()
	if world == null or not is_instance_valid(world):
		return
	match spell_id:
		"flame_dart":
			BurstFX.spawn(world, pos, color, 40.0, 9, true, 0.26, "hit-spark")
			LightUtil.flash_light(world, pos, color, 0.55, 0.95, 0.12)
		"arcane_missile":
			BurstFX.spawn(world, pos, color, 34.0, 8, true, 0.24)
			LightUtil.flash_light(world, pos, color, 0.48, 0.85, 0.10)
		"chromatic_orb":
			BurstFX.spawn(world, pos, color, 58.0, 14, true, 0.32, "plasma-explosion")
			LightUtil.flash_light(world, pos, color, 0.85, 1.25, 0.16)
		"glacial_ray", "chill_touch":
			BurstFX.spawn(world, pos, color, 42.0, 10, true, 0.28, "frost-bloom")
			LightUtil.flash_light(world, pos, color, 0.55, 1.0, 0.14)
		_:
			BurstFX.spawn(world, pos, color, 28.0, 6, false, 0.22)


# O corpo voador é um AnimatedSprite2D da biblioteca, preso ao projétil e girado
# na direção do voo. Nada de `_draw()`: a silhueta vem pronta, pintada e com cauda.
func _attach_body(opts: Dictionary) -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
		_body = null
	var sheet: String = String(opts.get("sheet", SHEET_BY_SPELL.get(spell_id, SHEET_FALLBACK)))
	var body_scale: float = float(opts.get("body_scale", 0.62))
	# Tinge levemente na cor do elemento sem apagar a rampa própria da folha
	var tint: Color = color.lerp(Color.WHITE, 0.55)
	_body = PixelFX.spawn(self, sheet, Vector2.ZERO, {
		"rotation": dir.angle(),
		"scale": Vector2(body_scale, body_scale),
		"modulate": Color(tint.r * 1.25, tint.g * 1.25, tint.b * 1.25, 1.0),
		"loop": true,
		"z_index": 1,
	})


func _release() -> void:
	set_process(false)
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_body = null
	if get_parent() != null:
		get_parent().remove_child(self)
	if _pool.size() < 80:
		_pool.append(self)
	else:
		queue_free()

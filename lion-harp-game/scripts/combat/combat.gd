# scripts/combat/combat.gd
# Resolução central de acertos do herói: geometria, dano, crítico, infusões e Plasma.
# Cada golpe consulta os alvos UMA vez e aplica o resultado — sem inimigos escutando todos os golpes.
class_name Combat
extends RefCounted

const CHAIN_RANGE: float = 190.0
const PLASMA_RADIUS: float = 130.0


# Alvos dentro de um setor (arco) a partir da origem. arc >= TAU significa círculo completo.
static func enemies_in_arc(tree: SceneTree, origin: Vector2, facing: float, arc: float, reach: float) -> Array:
	var result: Array = []
	for e in tree.get_nodes_in_group("enemy"):
		if e.dead:
			continue
		var to: Vector2 = e.global_position - origin
		var dist: float = to.length()
		if dist > reach + e.radius:
			continue
		if arc < TAU and dist > e.radius:
			var diff: float = absf(wrapf(to.angle() - facing, -PI, PI))
			# tolerância angular pelo tamanho do alvo
			var tol: float = atan2(e.radius, maxf(dist, 1.0))
			if diff > arc * 0.5 + tol:
				continue
		result.append(e)
	return result


# Alvos num retângulo orientado (estocada / Ponteiro de Ferro)
static func enemies_in_line(tree: SceneTree, origin: Vector2, dir: Vector2, length: float, half_width: float) -> Array:
	var result: Array = []
	for e in tree.get_nodes_in_group("enemy"):
		if e.dead:
			continue
		var to: Vector2 = e.global_position - origin
		var along: float = to.dot(dir)
		if along < -e.radius or along > length + e.radius:
			continue
		if absf(to.dot(dir.orthogonal())) > half_width + e.radius:
			continue
		result.append(e)
	return result


static func base_weapon_damage(weapon: WeaponData, multiplier: float) -> float:
	var base: float = weapon.base_damage * multiplier
	base += RunData.get_attribute(weapon.primary_attr) * 1.5
	base += RunData.get_attribute(weapon.secondary_attr) * 0.5
	base *= RunData.get_forge_damage_mult()
	base *= 1.0 + RunData.get_proficiency(weapon.proficiency_id) * 0.15
	return base


# Aplica um golpe de arma a um inimigo, incluindo infusões do slot que golpeou.
static func hit_with_weapon(hero: Node2D, enemy: Node, damage: float, slot: int, crit: bool, knock: Vector2) -> float:
	if enemy == null or enemy.dead:
		return 0.0
	var world: Node = enemy.get_parent()
	var pos: Vector2 = enemy.global_position
	var dealt: float = enemy.take_hit(damage, {"crit": crit, "knockback": knock})
	var inf: Dictionary = RunData.get_infusion(slot)
	if not inf.is_empty():
		var lvl: int = int(inf["level"])
		var element: String = inf["element"]
		var elem_mult: float = RunData.get_elemental_damage_mult()
		if element == "fire":
			if is_instance_valid(enemy) and not enemy.dead:
				enemy.apply_burn((2.0 + lvl * 2.0) * elem_mult, 2.0)
				if RunData.plasma_active:
					enemy.mark_plasma(6.0)
			AudioManager.play("fire", 0.35)
		elif element == "lightning":
			var detonated: bool = false
			if RunData.plasma_active and is_instance_valid(enemy) and enemy.is_plasma_marked():
				enemy.clear_plasma()
				plasma_explosion(hero, world, pos, damage)
				detonated = true
			_chain_lightning(hero, world, enemy, pos, damage * 0.45 * elem_mult, lvl)
			if not detonated:
				AudioManager.play("zap", 0.45)
	return dealt


static func _chain_lightning(hero: Node2D, world: Node, source: Node, from: Vector2, damage: float, jumps: int) -> void:
	var hit: Array = [source]
	var last_pos: Vector2 = from
	for i in range(jumps):
		var best: Node = null
		var best_d: float = CHAIN_RANGE
		for e in hero.get_tree().get_nodes_in_group("enemy"):
			if e.dead or e in hit:
				continue
			var d: float = e.global_position.distance_to(last_pos)
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			return
		hit.append(best)
		var bpos: Vector2 = best.global_position
		LightningFX.spawn(world, last_pos + Vector2(0, -30), bpos + Vector2(0, -30), RunData.ELEMENT_COLORS["lightning"])
		best.take_hit(damage, {"color": Color(0.6, 0.85, 1.0)})
		last_pos = bpos


static func plasma_explosion(hero: Node2D, world: Node, pos: Vector2, weapon_damage: float) -> void:
	var dmg: float = (25.0 + weapon_damage * 0.9) * RunData.get_elemental_damage_mult()
	BurstFX.spawn(world, pos + Vector2(0, -20), RunData.ELEMENT_COLORS["plasma"], PLASMA_RADIUS, 22, true, 0.5, "plasma-explosion")
	AudioManager.play("explosion", 0.8)
	GameManager.hitstop(0.05)
	EventBus.emit_signal("screen_shake_requested", 7.0)
	if hero != null and hero.has_method("punch_zoom"):
		hero.punch_zoom(0.04)
	for e in hero.get_tree().get_nodes_in_group("enemy"):
		if e.dead:
			continue
		var d: Vector2 = e.global_position - pos
		if d.length() <= PLASMA_RADIUS + e.radius:
			var kb: Vector2 = d.normalized() * 220.0 if d.length() > 0.1 else Vector2.ZERO
			e.take_hit(dmg, {"knockback": kb, "color": Color(0.9, 0.5, 1.0)})

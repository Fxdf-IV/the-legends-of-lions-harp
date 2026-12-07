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


# Linha de visão simples por 4 sub-passos ao longo do segmento (evita acerto em área/corrente através de paredes).
static func has_line_of_sight(tree: SceneTree, from_pos: Vector2, to_pos: Vector2) -> bool:
	if tree == null:
		return true
	var dungeon: Node = tree.get_first_node_in_group("dungeon")
	if dungeon == null:
		return true
	var use_solid: bool = dungeon.has_method("is_point_solid")
	if not use_solid and not dungeon.has_method("is_point_blocked"):
		return true
	for i in range(1, 5):
		var t: float = float(i) / 5.0
		var pt: Vector2 = from_pos.lerp(to_pos, t)
		if (dungeon.is_point_solid(pt) if use_solid else dungeon.is_point_blocked(pt)):
			return false
	return true


static func base_weapon_damage(weapon: WeaponData, multiplier: float) -> float:
	var base: float = weapon.base_damage * multiplier
	base += RunData.get_attribute(weapon.primary_attr) * 1.5
	base += RunData.get_attribute(weapon.secondary_attr) * 0.5
	base *= RunData.get_forge_damage_mult()
	base *= RunData.get_attr_damage_mult()
	base *= 1.0 + RunData.get_proficiency(weapon.proficiency_id) * 0.15
	if RunData.has_method("get_shrine_damage_mult"):
		base *= float(RunData.call("get_shrine_damage_mult"))
	return base


# Aplica um golpe de arma a um inimigo, incluindo infusões do slot que golpeou e as 3 Fusões Elite.
static func hit_with_weapon(hero: Node2D, enemy: Node, damage: float, slot: int, crit: bool, knock: Vector2, silent_hit_sfx: bool = false) -> float:
	if enemy == null or enemy.dead:
		return 0.0
	var world: Node = enemy.get_parent()
	var pos: Vector2 = enemy.global_position
	var final_crit: bool = crit or (enemy.has_method("is_stunned") and bool(enemy.is_stunned()))
	if final_crit and RunData.has_attr_infusion("blade_storm"):
		damage *= 1.20
		if hero != null and hero.has_method("reduce_skill_cooldowns"):
			hero.reduce_skill_cooldowns(0.5)
	var dealt: float = enemy.take_hit(damage, {"crit": final_crit, "knockback": knock, "silent_hit_sfx": silent_hit_sfx})
	if dealt > 0.0 and RunData.has_method("record_damage"):
		var w_src: WeaponData = RunData.get_weapon(slot)
		var src_name: String = w_src.weapon_name if w_src != null else "Arma"
		RunData.record_damage(src_name, dealt)
	var inf: Dictionary = RunData.get_infusion(slot)
	if not inf.is_empty():
		var lvl: int = int(inf["level"])
		var element: String = inf["element"]
		var elem_mult: float = RunData.get_elemental_damage_mult()
		match element:
			"fire":
				var detonated_acid: bool = false
				if RunData.has_fusion("acid_venom") and is_instance_valid(enemy) and enemy.has_method("is_acid_marked") and enemy.is_acid_marked():
					enemy.clear_acid()
					acid_explosion(hero, world, pos, damage)
					detonated_acid = true
				if is_instance_valid(enemy) and not enemy.dead:
					enemy.apply_burn((2.0 + lvl * 2.0) * elem_mult, 2.0)
					if RunData.plasma_active:
						enemy.mark_plasma(6.0)
				if not detonated_acid:
					AudioManager.play_at("fire", pos, 0.35)
			"lightning":
				var detonated: bool = false
				if RunData.plasma_active and is_instance_valid(enemy) and enemy.is_plasma_marked():
					enemy.clear_plasma()
					plasma_explosion(hero, world, pos, damage)
					detonated = true
				if RunData.has_fusion("frost_thunder") and is_instance_valid(enemy) and enemy.has_method("is_frost_marked") and enemy.is_frost_marked():
					enemy.clear_frost()
					frost_thunder_detonation(hero, world, enemy, pos, damage)
					detonated = true
				_chain_lightning(hero, world, enemy, pos, damage * 0.45 * elem_mult, lvl)
				if not detonated:
					AudioManager.play_at("zap", pos, 0.45)
			"ice":
				if is_instance_valid(enemy) and not enemy.dead and enemy.has_method("apply_chill"):
					enemy.apply_chill(0.15 + lvl * 0.08, 2.5)
					if RunData.has_fusion("frost_thunder"):
						enemy.mark_frost(6.0)
				AudioManager.play_at("ice_hit", pos, 0.55)
			"poison":
				if is_instance_valid(enemy) and not enemy.dead and enemy.has_method("apply_poison"):
					enemy.apply_poison((2.0 + lvl * 2.0) * elem_mult, 0.06 + lvl * 0.04, 3.0)
					if RunData.has_fusion("acid_venom"):
						enemy.mark_acid(6.0)
				AudioManager.play_at("poison_hit", pos, 0.55)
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
			if not has_line_of_sight(hero.get_tree(), last_pos, e.global_position):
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
		var c_dealt: float = best.take_hit(damage, {"color": Color(0.6, 0.85, 1.0)})
		if c_dealt > 0.0 and RunData.has_method("record_damage"):
			RunData.record_damage("Raio", c_dealt)
		last_pos = bpos


static func plasma_explosion(hero: Node2D, world: Node, pos: Vector2, weapon_damage: float) -> void:
	var dmg: float = (25.0 + weapon_damage * 0.9) * RunData.get_elemental_damage_mult()
	BurstFX.spawn(world, pos + Vector2(0, -20), RunData.ELEMENT_COLORS["plasma"], PLASMA_RADIUS, 22, true, 0.5, "plasma-explosion")
	AudioManager.play_at("explosion", pos, 0.8)
	GameManager.hitstop(0.05)
	EventBus.emit_signal("screen_shake_requested", 7.0)
	if hero != null and hero.has_method("punch_zoom"):
		hero.punch_zoom(0.04)
	for e in hero.get_tree().get_nodes_in_group("enemy"):
		if e.dead:
			continue
		if not has_line_of_sight(hero.get_tree(), pos, e.global_position):
			continue
		var d: Vector2 = e.global_position - pos
		if d.length() <= PLASMA_RADIUS + e.radius:
			var kb: Vector2 = d.normalized() * 220.0 if d.length() > 0.1 else Vector2.ZERO
			var p_dealt: float = e.take_hit(dmg, {"knockback": kb, "color": Color(0.9, 0.5, 1.0)})
			if p_dealt > 0.0 and RunData.has_method("record_damage"):
				RunData.record_damage("Plasma", p_dealt)


static func frost_thunder_detonation(hero: Node2D, world: Node, target: Node, pos: Vector2, weapon_damage: float) -> void:
	var dmg: float = (18.0 + weapon_damage * 0.65) * RunData.get_elemental_damage_mult()
	if is_instance_valid(target) and not target.dead and target.has_method("apply_stun"):
		target.apply_stun(2.5)
	BurstFX.spawn(world, pos + Vector2(0, -24), RunData.ELEMENT_COLORS["frost_thunder"], 105.0, 18, true, 0.42)
	AudioManager.play_at("ice_hit", pos, 0.85)
	GameManager.hitstop(0.04)
	EventBus.emit_signal("screen_shake_requested", 5.5)
	for e in hero.get_tree().get_nodes_in_group("enemy"):
		if e.dead:
			continue
		if not has_line_of_sight(hero.get_tree(), pos, e.global_position):
			continue
		if e.global_position.distance_to(pos) <= 105.0 + e.radius:
			if e.has_method("apply_chill"):
				e.apply_chill(0.35, 2.5)
			var ft_dealt: float = e.take_hit(dmg, {"crit": true, "color": RunData.ELEMENT_COLORS["frost_thunder"]})
			if ft_dealt > 0.0 and RunData.has_method("record_damage"):
				RunData.record_damage("Gelo-Trovão", ft_dealt)


static func acid_explosion(hero: Node2D, world: Node, pos: Vector2, weapon_damage: float) -> void:
	var dmg: float = (22.0 + weapon_damage * 0.8) * RunData.get_elemental_damage_mult()
	BurstFX.spawn(world, pos + Vector2(0, -20), RunData.ELEMENT_COLORS["acid_venom"], 120.0, 20, true, 0.45)
	AudioManager.play_at("poison_hit", pos, 0.85)
	GameManager.hitstop(0.045)
	EventBus.emit_signal("screen_shake_requested", 6.5)
	for e in hero.get_tree().get_nodes_in_group("enemy"):
		if e.dead:
			continue
		if not has_line_of_sight(hero.get_tree(), pos, e.global_position):
			continue
		if e.global_position.distance_to(pos) <= 120.0 + e.radius:
			if e.has_method("apply_poison"):
				e.apply_poison(6.0 * RunData.get_elemental_damage_mult(), 0.25, 3.5)
			var ac_dealt: float = e.take_hit(dmg, {"color": RunData.ELEMENT_COLORS["acid_venom"]})
			if ac_dealt > 0.0 and RunData.has_method("record_damage"):
				RunData.record_damage("Veneno Ácido", ac_dealt)

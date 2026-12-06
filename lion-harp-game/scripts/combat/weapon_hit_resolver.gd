# scripts/combat/weapon_hit_resolver.gd
# Resolução de alvos/FX de golpe e aplicação de dano, extraído de HeroAzlan._on_move_hit
# para manter o god-script do herói mais magro sem alterar o comportamento de combate.
class_name WeaponHitResolver
extends RefCounted


static func resolve_targets_and_fx(tree: SceneTree, fx_parent: Node, origin: Vector2, fx_pos: Vector2, facing: float, shape: String, weapon: WeaponData, move: ComboMove, style_tag: String, atk_index: int, fx_col: Color, fx_elem: String, crit_flag: bool, arc_rad: float) -> Array:
	var targets: Array = []
	match shape:
		"claw_left", "claw_right", "claw_cross":
			var reach_c: float = weapon.reach * (1.12 if shape == "claw_cross" else 1.0)
			targets = Combat.enemies_in_arc(tree, origin, facing, arc_rad, reach_c)
			SlashFX.spawn(fx_parent, fx_pos, shape, facing, arc_rad, reach_c, fx_col, "", atk_index)
		"claw_pounce":
			var pounce_r: float = weapon.reach * 1.25
			targets = Combat.enemies_in_arc(tree, origin, facing, TAU, pounce_r)
			SlashFX.spawn(fx_parent, fx_pos, "claw_pounce", facing, TAU, pounce_r, fx_col, "", atk_index)
			BurstFX.spawn(fx_parent, fx_pos, Color(1.0, 0.35, 0.16), 95.0, 14, true, 0.32, "fire-ring")
		"rapid_thrust":
			var dir_r: Vector2 = Vector2.from_angle(facing)
			var len_r: float = weapon.reach * 1.05
			targets = Combat.enemies_in_line(tree, origin, dir_r, len_r, 30.0)
			SlashFX.spawn(fx_parent, fx_pos, "rapid_thrust", facing, 0.0, len_r, fx_col, style_tag, atk_index, fx_elem, crit_flag)
		"thrust", "thrust_long":
			var dir: Vector2 = Vector2.from_angle(facing)
			var length: float = weapon.reach * (1.24 if shape == "thrust_long" else 1.15)
			var width_t: float = 28.0 if shape == "thrust_long" else 24.0
			targets = Combat.enemies_in_line(tree, origin, dir, length, width_t)
			SlashFX.spawn(fx_parent, fx_pos, shape, facing, 0.0, length, fx_col, style_tag, atk_index, fx_elem, crit_flag)
		"spin":
			targets = Combat.enemies_in_arc(tree, origin, facing, TAU, weapon.reach * 1.05)
			SlashFX.spawn(fx_parent, fx_pos, "spin", facing, TAU, weapon.reach * 1.05, fx_col, style_tag, atk_index, fx_elem, crit_flag)
		_:
			targets = Combat.enemies_in_arc(tree, origin, facing, arc_rad, weapon.reach)
			SlashFX.spawn(fx_parent, fx_pos, shape, facing, arc_rad, weapon.reach, fx_col, style_tag, atk_index, fx_elem, crit_flag)
	return targets


static func apply_hits(hero: Node2D, targets: Array, origin: Vector2, weapon: WeaponData, move: ComboMove, atk_slot: int, is_claws: bool, crit_flag: bool, kb_mult: float, ult_active: bool, heal_per_hit: float, heal_cap: float) -> Dictionary:
	var base: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var passive_lvl: int = int(RunData.kit_levels["passive"])
	var crit_mult: float = [2.0, 2.5, 3.0][clampi(passive_lvl - 1, 0, 2)]
	var healed: float = 0.0
	var any_crit: bool = false
	for e in targets:
		var crit: bool = crit_flag or randf() < RunData.get_crit_chance()
		any_crit = any_crit or crit
		var dmg: float = base * (crit_mult if crit else 1.0) * randf_range(0.92, 1.08)
		var kb_dir: Vector2 = (e.global_position - origin).normalized()
		var kb: Vector2 = kb_dir * weapon.knockback * kb_mult
		if is_claws:
			e.take_hit(dmg, {"crit": crit, "knockback": kb, "color": Color(1.0, 0.35, 0.2), "silent_hit_sfx": true})
		else:
			Combat.hit_with_weapon(hero, e, dmg, atk_slot, crit, kb, true)
		if ult_active and healed < heal_cap:
			healed += heal_per_hit
	return {"any_crit": any_crit, "healed": healed}

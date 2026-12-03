# scripts/autoloads/event_bus.gd
# Hub central de signals para comunicação entre sistemas.
# Padrão: signal em snake_case com verbo no passado.
extends Node

# ─── GameManager ─────────────────────────────────────────────────────────────
signal run_started()
signal run_ended(victory: bool)

# ─── Herói ───────────────────────────────────────────────────────────────────
signal hero_died()
signal hero_damaged(amount: int, source: Node)
signal hero_healed(amount: int)
signal hero_hp_changed(current: int, maximum: int)
signal hero_dodged()
signal ultimate_activated()
signal ultimate_deactivated()
signal ultimate_charge_changed(value: float)

# ─── Arsenal ─────────────────────────────────────────────────────────────────
signal weapon_switched(from_slot: int, to_slot: int)
signal weapon_slot_changed(slot_index: int, weapon_data: Object)
signal weapon_equipped(slot: int, weapon: WeaponData)
signal infusion_changed(slot: int)
signal plasma_activated()

# ─── Combate / Combo ─────────────────────────────────────────────────────────
signal attack_requested()
signal combo_hit(move: ComboMove, combo_index: int)
signal combo_finished()
signal apply_movement_impulse(impulse: Vector2)

# ─── Atributos ────────────────────────────────────────────────────────────────
signal attribute_changed(attr: String, new_value: int)

# ─── Level Up ─────────────────────────────────────────────────────────────────
signal level_up_triggered(options: Array)
signal xp_gained(amount: int)
signal level_changed(level: int)
signal gold_changed(amount: int)

# ─── Inimigos ─────────────────────────────────────────────────────────────────
signal enemy_killed(enemy: Node)
signal enemy_damaged(enemy: Node, amount: int)
signal boss_spawned(boss: Node)
signal boss_defeated(boss_id: String)

# ─── Dungeon / Apresentação ──────────────────────────────────────────────────
signal room_entered(room: Node)
signal hint_requested(text: String, duration: float)
signal screen_shake_requested(strength: float)
signal auto_pause_requested()

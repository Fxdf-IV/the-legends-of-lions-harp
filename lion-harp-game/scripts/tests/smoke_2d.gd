# scripts/tests/smoke_2d.gd
# Teste de fumaça do protótipo 2D, sem janela:
#   godot --headless --path lion-harp-game res://scenes/tests/smoke_2d.tscn -- --qa-save
# Percorre menu, taverna (compra), dungeon (kit, combate, level ups, baú, fonte, infusões,
# Plasma, chefe, vitória) e uma segunda run até a derrota. Save isolado em user://qa/.
# Imprime "SMOKE OK" e sai com código 0; qualquer falha imprime "SMOKE FAIL" e sai com 1.
extends Node

var _fails: Array = []
var _checks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.use_qa_dir()
	SaveManager.reset_progress()
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_fails.append(label)


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _run() -> void:
	print("== Menu")
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await frames(10)
	check(is_instance_valid(menu), "menu instancia")
	menu.queue_free()
	await frames(2)

	print("== Taverna")
	SaveManager.data["gold"] = 200
	SaveManager.data["scrap"] = 200
	SaveManager.data["xp"] = 500
	var tavern: Node = load("res://scenes/tavern/tavern.tscn").instantiate()
	add_child(tavern)
	await frames(20)
	check(tavern.hero != null and tavern.hero is HeroBase, "taverna cria o herói (herda HeroBase)")
	var dummy: Node = get_tree().get_first_node_in_group("enemy")
	check(dummy is TrainingDummy, "taverna cria Boneco de Treino no grupo enemy")
	if dummy is TrainingDummy:
		var dmg_dummy: float = dummy.take_hit(42.0, {"crit": true})
		check(dmg_dummy > 0.0 and dummy._last_dmg > 0, "Boneco de Treino registra dano e DPS")
	tavern._open_station_panel(tavern.hero, "forge")
	await frames(2)
	tavern._on_buy()
	check(SaveManager.get_value("forge_level") == 1, "compra da forja persiste nível 1")
	tavern._close_station_panel()
	tavern._open_station_panel(tavern.hero, "altar")
	tavern._on_buy()
	check(SaveManager.get_value("altar_level") == 1, "compra do altar")
	tavern._close_station_panel()
	SaveManager.load_game()
	check(SaveManager.get_value("forge_level") == 1 and SaveManager.get_value("altar_level") == 1, "save recarregado mantém compras")
	await frames(10)
	tavern.queue_free()
	await frames(3)

	print("== Sistemas Fase 1")
	var v1_raw := {"version": 1, "gold": 50, "settings": {"screen_shake": false}}
	var v2_mig: Dictionary = SaveManager._migrate(v1_raw)
	check(int(v2_mig.get("version", 0)) == SaveManager.SAVE_VERSION and is_equal_approx(float(v2_mig["settings"]["shake_intensity"]), 0.0), "SaveManager migra v1→v2 mantendo screen_shake→shake_intensity")
	SaveManager.set_keybinding("dash", [{"type": "key", "code": KEY_SHIFT}])
	check(SaveManager.get_keybindings().has("dash"), "SaveManager persiste remapeamento de teclas")
	SaveManager.reset_progress()
	SaveManager.reset_keybindings()
	GameManager.reset_input_bindings()
	check(AudioManager.PRIORITY_SFX.has("boss_roar") and AudioManager.has_method("set_boss_music"), "AudioManager tem canais prioritários e set_boss_music")

	print("== Dungeon (vitória)")
	await _victory_run()
	print("== Dungeon (derrota)")
	await _defeat_run()

	Input.action_release("attack")
	Input.action_release("move_right")
	get_tree().paused = false
	_clear_all_caches()
	await frames(2)
	print("")
	print("Verificações: %d  Falhas: %d" % [_checks, _fails.size()])
	if _fails.is_empty():
		print("SMOKE OK")
		get_tree().quit(0)
	else:
		print("SMOKE FAIL: ", _fails)
		get_tree().quit(1)


func _clear_all_caches() -> void:
	MapBuilder.clear_cache()
	Pickup.clear_cache()
	Ambience.clear_cache()
	PixelFX.clear_cache()
	EnvUtil.clear_cache()
	LightUtil.clear_cache()
	Enemy.clear_cache()
	Projectile.clear_cache()
	UIKit.clear_cache()


func _make_dungeon() -> Node:
	var d: Node = load("res://scenes/dungeon/dungeon.tscn").instantiate()
	add_child(d)
	await frames(3)
	return d


func _pick_choice(d: Node, index: int) -> void:
	d._choice._open = false
	d._choice.visible = false
	d._on_choice(index)


func _victory_run() -> void:
	var d: Node = await _make_dungeon()
	check(get_tree().paused, "escolha do kit pausa o jogo")
	check(d._choice_mode == "kit", "abre escolha do kit")
	_pick_choice(d, 2)
	check(not get_tree().paused, "jogo retoma após o kit")
	check(int(RunData.kit_levels["active"]) == 2, "kit ativa nível 2")
	var hero: HeroAzlan = d.hero
	check(RunData.get_active_weapon() != null, "espada equipada")
	check(hero._rig != null and hero._rig.has_anchors(), "herói usa CharacterRig2D com anim_anchors.json")
	check(hero._rig.get_weapon_tip_local("sword_atk_h_side", 1) != Vector2.ZERO, "CharacterRig2D expõe ponta real da lâmina (weapon_tip)")
	check(d.hud != null and d.hud._radar != null, "HUD possui minimapa tático")

	# Valida trava de direção para o mouse e penalidade de >= 30% ao andar de costas
	hero.aim_locked = true
	hero.facing_angle = 0.0
	Input.action_press("move_left")
	for _b in range(4):
		await get_tree().physics_frame
	hero._animate(0.016)
	var max_fwd: float = hero.move_speed * RunData.get_move_speed_mult()
	check(hero.is_backpedaling, "andar contra a mira ativa modo de costas (recuo)")
	check(hero._facing_dir == "side" and not hero._facing_left, "olhar permanece travado na direção do mouse")
	check(hero.velocity.length() <= max_fwd * 0.70 + 2.0, "andar de costas reduz velocidade em >= 30%% (%.1f <= %.1f)" % [hero.velocity.length(), max_fwd * 0.70])
	Input.action_release("move_left")
	Input.action_press("move_right")
	for _f in range(3):
		await get_tree().physics_frame
	check(not hero.is_backpedaling, "andar para a frente desativa recuo")
	Input.action_release("move_right")
	hero.aim_locked = false

	Input.action_press("attack")
	var levels_taken: int = 0
	for step in range(1500):
		hero._iframes = 5.0
		if step % 120 == 0:
			Input.action_release("move_right")
			Input.action_release("move_left")
			Input.action_press("move_right" if (step / 120) % 2 == 0 else "move_left")
		if step == 60:
			hero._try_dash()
		if step == 90:
			hero._try_active()
		if step == 200:
			var chest_missing: Array = LevelUpSystem.generate_chest_offers()
			check(chest_missing.size() == 3, "generate_chest_offers gera 3 cartas")
			d._on_chest(hero)
			check(d._choice_mode == "chest", "baú abre escolha de recompensa")
			_pick_choice(d, 0)
			check(RunData.has_weapon_type(WeaponData.WeaponType.SPEAR), "baú entrega a lança via escolha")
			if not RunData.has_weapon_type(WeaponData.WeaponType.AXE):
				RunData.equip_weapon(load(RunData.WEAPON_AXE), RunData.first_empty_slot())
			var chest_full: Array = LevelUpSystem.generate_chest_offers()
			check(chest_full.size() == 3, "generate_chest_offers gera 3 cartas com 3 armas equipadas")
		if step == 260:
			RunData.hp = 30.0
			d._on_fountain(hero)
			check(RunData.hp > 30.0, "fonte cura")
		if step % 45 == 0:
			hero._try_switch_cycle(1)
		if step == 300:
			RunData.run_time = 130.0
		if step == 600:
			RunData.run_time = 250.0
		if step == 700:
			# Força Plasma para exercitar marca/detonação em combate real
			for i in range(3):
				RunData.apply_infusion(0, "fire")
				RunData.apply_infusion(1, "lightning")
			check(RunData.plasma_active, "Plasma ativa com Fogo III + Raio III")
		if step == 900:
			var pre_anim := String(hero._sprite.animation)
			check(pre_anim.begins_with("sword_") or pre_anim.begins_with("axe_") or pre_anim.begins_with("spear_"), "combate usa sprite integrado da arma")
			check(hero._uses_integrated_weapon(), "herói usa sprite integrado da arma")
			var trail_fx: BladeTrailFX = BladeTrailFX.spawn(d.world, hero.global_position, 0.0, deg_to_rad(130.0), 40.0, 105.0, Color.WHITE, "fire", 1.0, 0.16, false)
			check(trail_fx != null and is_instance_valid(trail_fx), "BladeTrailFX instancia por shader")
			RunData.add_attribute("DEX", 4)
			RunData.add_attribute("CON", 4)
			check(RunData.get_evasion_chance() > 0.0 and RunData.get_tenacity_mult() < 1.0, "DEX gera Esquiva e CON reduz duração de debuffs (Tenacidade)")
			var summary: Dictionary = RunData.get_build_summary()
			check(summary.has("slots") and RunData.rerolls_left >= 1, "RunData expõe build summary e rerolls")
			RunData.ultimate_charge = 100.0
			hero._try_ultimate()
			check(hero.is_ultimate_active() and hero.is_invulnerable() == false or hero.is_ultimate_active(), "ultimate ativa")
		if step == 905:
			check(String(hero._sprite.animation).begins_with("raged_"), "ultimate troca para asset raged")
			var sf: SpriteFrames = hero._sprite.sprite_frames
			var anim_ok := true
			for aname in [
				"sword_atk_h_side", "sword_atk_v_side", "sword_atk_thrust_side",
				"axe_atk_h_side", "axe_atk_v_side", "axe_atk_spin",
				"spear_atk_rapid_side", "spear_atk_lunge_side",
				"raged_atk_claw_side", "raged_atk_cross_side", "raged_atk_pounce_side"
			]:
				if not sf.has_animation(aname) or sf.get_frame_count(aname) < 4:
					anim_ok = false
					break
			check(anim_ok, "todas as animações por golpe têm 4 quadros")
			var pfx_ok := true
			for fx_id in ["sword-slash", "uppercut", "thrust", "heavy-cleave", "spin-slash-axe", "dagger-flurry", "claw-swipe", "double-slash", "hammer-smash", "hit-spark", "crit-hit", "parry", "ground-slam", "dash-dust"]:
				if PixelFX._load_entry(fx_id).is_empty():
					pfx_ok = false
					break
			check(pfx_ok, "todos os 14 PixelFX de combate carregam")
			var spear_res: WeaponData = load(RunData.WEAPON_SPEAR)
			check(spear_res != null and spear_res.combo_moves.size() == 5 and spear_res.combo_moves[1].body_animation == "rapid_thrust" and spear_res.combo_moves[4].body_animation == "thrust_long", "combo da lança tem 3 estocadas rápidas + avanço final")
			check(hero._combo.has_method("can_cancel") and hero._combo.has_method("get_move_progress"), "ComboSystem expõe cancelamento e progresso sincronizado")
			var enemies_now: Array = get_tree().get_nodes_in_group("enemy")
			check(not enemies_now.is_empty() and enemies_now[0]._rig != null and enemies_now[0].has_method("_steer_around_obstacles"), "inimigos usam CharacterRig2D e desvio de obstáculos")
			d._pause.open()
			check(d._pause.visible and d._pause._build_label.text != "", "Menu de Pausa exibe Ficha da Build")
			d._pause.close()
		if step == 1300:
			var post_anim := String(hero._sprite.animation)
			check(not hero.is_ultimate_active() and (post_anim.begins_with("sword_") or post_anim.begins_with("axe_") or post_anim.begins_with("spear_")), "animação integrada da arma retorna após ultimate")
		if step == 1000:
			RunData.run_time = 329.5
		if d._choice_mode == "level":
			_pick_choice(d, levels_taken % 3)
			levels_taken += 1
		if step == 1000 or step == 1200:
			d.on_xp_collected(40)
		await get_tree().physics_frame
	check(levels_taken > 0, "level ups escolhidos (%d)" % levels_taken)
	check(RunData.kills > 0, "inimigos abatidos (%d)" % RunData.kills)
	check(d._boss != null, "chefe apareceu")
	check(d._boss != null and d._boss._rig != null, "chefe usa CharacterRig2D")
	if d._boss != null and is_instance_valid(d._boss):
		for k in range(60):
			hero._iframes = 5.0
			await get_tree().physics_frame
		d._boss.take_hit(999999.0, {})
	for k in range(260):
		if hero != null and is_instance_valid(hero):
			hero._iframes = 5.0
		await get_tree().process_frame
	check(RunData.boss_defeated, "chefe derrotado")
	check(bool(GameManager.last_result.get("victory", false)), "resultado de vitória")
	check(d._result.visible, "tela de resultado visível")
	var wins_before: int = SaveManager.get_value("wins")
	GameManager.end_run(true)
	check(SaveManager.get_value("wins") == wins_before, "resultado aplicado uma única vez")
	Input.action_release("attack")
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _defeat_run() -> void:
	var gold_before: int = SaveManager.get_value("gold")
	var d: Node = await _make_dungeon()
	_pick_choice(d, 0)
	var hero: HeroAzlan = d.hero
	await frames(30)
	RunData.add_gold(50)
	hero._iframes = 0.0
	hero.take_damage(99999, null)
	check(hero.is_dead(), "herói morre")
	for k in range(160):
		await get_tree().process_frame
	check(not bool(GameManager.last_result.get("victory", true)), "resultado de derrota")
	check(int(GameManager.last_result.get("gold", -1)) == 0, "derrota perde o ouro da run")
	check(SaveManager.get_value("gold") == gold_before, "ouro salvo não aumenta na derrota")
	get_tree().paused = false
	d.queue_free()
	await frames(5)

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
	# Heróis em espera de redesign seguem cobertos pela suíte, mas não aparecem na build jogável.
	RunData.dev_all_heroes = true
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
	RunData.dev_all_heroes = false
	SaveManager.data["selected_hero"] = "azlan"
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await frames(10)
	check(is_instance_valid(menu), "menu instancia")
	menu._btn_next_hero.pressed.emit()
	await frames(2)
	var sw_edwin: bool = (
		String(SaveManager.data.get("selected_hero", "")) == "mage"
		and "Edwin" in menu._hero_name_lbl.text
		and "Edwin" in menu._stage_hero_title.text
		and menu._azlan.texture != null and menu._azlan.texture.resource_path.ends_with("edwin.png")
		and menu._profile_portrait.texture != null and menu._profile_portrait.texture.resource_path.ends_with("edwin_portrait.png")
	)
	menu._btn_prev_hero.pressed.emit()
	await frames(2)
	var sw_azlan: bool = (
		String(SaveManager.data.get("selected_hero", "")) == "azlan"
		and "Azlan" in menu._hero_name_lbl.text
		and menu._azlan.texture != null and menu._azlan.texture.resource_path.ends_with("azlan.png")
		and menu._profile_portrait.texture != null and menu._profile_portrait.texture.resource_path.ends_with("azlan_portrait.png")
	)
	check(sw_edwin and sw_azlan, "Menu alterna herói pelas setas entre Azlan e Edwin e atualiza palco, retrato e save")
	menu.queue_free()
	await frames(2)

	SaveManager.data["selected_hero"] = "cleric"
	var gated_ok: bool = RunData.resolve_selected_hero() == "azlan" and not RunData.is_hero_playable("cleric") and RunData.is_hero_playable("azlan") and RunData.is_hero_playable("mage")
	RunData.start_new_run("short")
	check(gated_ok and RunData.hero_type == "azlan", "Build jogável libera Azlan e Edwin; heróis em espera caem para Azlan")
	SaveManager.data["selected_hero"] = "mage"
	var edwin_ok: bool = RunData.resolve_selected_hero() == "mage"
	RunData.reset()
	check(edwin_ok, "Edwin ('mage') desbloqueado na seleção de herói da build jogável")
	SaveManager.data["selected_hero"] = "azlan"
	RunData.dev_all_heroes = true

	print("== Taverna (Nível 1 Pobre -> Nível 5 Elite)")
	SaveManager.data["gold"] = 1200
	SaveManager.data["scrap"] = 600
	SaveManager.data["xp"] = 500
	var tavern_lv1: Node = load("res://scenes/tavern/tavern.tscn").instantiate()
	add_child(tavern_lv1)
	await frames(15)
	check(SaveManager.get_tavern_level() == 1, "Taverna inicia no Nível 1 (Ruína Humilde)")
	check(tavern_lv1._forge != null and tavern_lv1._altar != null and tavern_lv1._renovation != null, "Taverna Nv 1 mantém Forja, Altar e Livro de Obras ativos")
	check(tavern_lv1._kitchen == null and tavern_lv1._board == null and tavern_lv1._chronicle == null and tavern_lv1._hero_room == null and tavern_lv1._caravan == null and tavern_lv1._relic_shrine == null, "Taverna Nv 1 mantém alas avançadas bloqueadas em ruínas")
	check(SaveManager.get_tavern_patron_capacity(1) == 0 and SaveManager.get_tavern_patron_capacity(5) == 9, "SaveManager reserva capacidade progressiva de NPCs frequentadores (0 -> 9)")
	tavern_lv1._open_station_panel(tavern_lv1.hero, "renovation")
	await frames(2)
	check(tavern_lv1._panel_box.get_child_count() >= 5, "Painel de Reforma da Taverna exibe os 5 níveis")
	tavern_lv1._close_station_panel()
	tavern_lv1.queue_free()
	await frames(4)

	while SaveManager.get_tavern_level() < SaveManager.MAX_TAVERN_LEVEL:
		SaveManager.upgrade_tavern()
	check(SaveManager.get_tavern_level() == 5, "Taverna evolui do Nível 1 até o Nível 5 (Salão de Elite)")

	var tavern: Node = load("res://scenes/tavern/tavern.tscn").instantiate()
	add_child(tavern)
	await frames(20)
	check(tavern.hero != null and tavern.hero is HeroBase, "taverna cria o herói (herda HeroBase)")
	var dummy: Node = get_tree().get_first_node_in_group("enemy")
	check(dummy is TrainingDummy, "taverna cria Boneco de Treino no grupo enemy")
	if dummy is TrainingDummy:
		var dmg_dummy: float = dummy.take_hit(42.0, {"crit": true})
		await frames(2)
		check(dmg_dummy > 0.0 and dummy._last_dmg > 0, "Boneco de Treino registra dano e DPS")
		check(dummy.peak_dps > 0.0 and dummy.crit_hits >= 1, "Boneco de Treino rastreia peak_dps e crit_hits")
	tavern._open_station_panel(tavern.hero, "forge")
	await frames(2)
	tavern._on_buy()
	check(SaveManager.get_value("forge_level") == 1, "compra da forja persiste nível 1")
	tavern._close_station_panel()
	tavern._open_station_panel(tavern.hero, "altar")
	tavern._on_buy()
	check(SaveManager.get_value("altar_level") == 1, "compra do altar")
	tavern._close_station_panel()
	check(tavern._borin != null and tavern._garrett != null, "taverna possui NPCs vivos (Borin e Garrett)")
	check(tavern._trophies.size() == 3, "Taverna exibe parede com 3 placas de troféus de chefes")
	tavern._talk_to_borin(tavern.hero)
	check(tavern._hint_label.text.begins_with("Borin:"), "Borin responde com diálogo contextual")
	var npc_uv_ok := true
	for npc_rig: CharacterRig2D in [tavern._borin_rig, tavern._garrett_rig]:
		for nf in range(4):
			npc_rig.sprite.frame = nf
			var uvb: Vector2 = npc_rig.entity_material.get_shader_parameter("frame_uv_bounds")
			if not uvb.is_equal_approx(Vector2(nf * 0.25, (nf + 1) * 0.25)):
				npc_uv_ok = false
	check(npc_uv_ok, "NPCs da Taverna não piscam: recorte do shader acompanha os 4 quadros")
	tavern._talk_to_garrett(tavern.hero)
	check(tavern._hint_label.text.begins_with("Garrett:"), "Garrett responde com diálogo contextual")
	tavern._open_station_panel(tavern.hero, "kitchen")
	await frames(2)
	check(SaveManager.buy_meal("stew", 20) and String(SaveManager.data.get("active_meal", "")) == "stew", "Cozinha vende refeição e salva active_meal")
	tavern._close_station_panel()
	tavern._open_station_panel(tavern.hero, "board")
	await frames(2)
	check(SaveManager.get_contracts().size() == 3, "Mural de Contratos exibe 3 contratos ativos")
	tavern._close_station_panel()
	tavern._chronicle_tab = "history"
	tavern._open_station_panel(tavern.hero, "chronicle")
	await frames(2)
	check(tavern._chronicle != null, "Taverna possui Crônica da Harpa")
	tavern._chronicle_tab = "bestiary"
	tavern._rebuild_station_panel()
	tavern._chronicle_tab = "lore"
	tavern._rebuild_station_panel()
	tavern._chronicle_tab = "achievements"
	tavern._rebuild_station_panel()
	check(SaveManager.ACHIEVEMENTS.size() == 10, "Crônica possui aba de 10 Conquistas permanentes")
	tavern._close_station_panel()
	check(tavern._hero_room != null, "Taverna possui Quarto do Herói")
	tavern._open_station_panel(tavern.hero, "hero_room")
	await frames(2)
	tavern.select_hero("mage")
	await frames(2)
	check(tavern.hero is HeroMage, "Quarto do Herói alterna para Edwin (HeroMage) ao vivo")
	tavern.select_hero("rogue")
	await frames(2)
	check(tavern.hero is HeroRogue, "Quarto do Herói alterna para Konan (HeroRogue) ao vivo")
	tavern.select_hero("paladin")
	await frames(2)
	check(tavern.hero is HeroPaladin, "Quarto do Herói alterna para Aldric (HeroPaladin) ao vivo")
	tavern.select_hero("cleric")
	await frames(2)
	check(tavern.hero is HeroCleric, "Quarto do Herói alterna para Elara (HeroCleric) ao vivo")
	tavern.select_hero("azlan")
	await frames(2)
	check(tavern.hero is HeroAzlan, "Quarto do Herói retorna para Azlan (HeroAzlan)")
	tavern._close_station_panel()
	check(tavern._bard != null and tavern._caravan != null, "Taverna possui Bardo Orfeo e Mercado de Caravana")
	tavern._talk_to_bard(tavern.hero)
	check(tavern._hint_label.text.begins_with("Orfeo:"), "Bardo Orfeo responde ao contexto da Taverna")
	var car_offers: Array = SaveManager.get_caravan_offers()
	check(car_offers.size() == 2 and SaveManager.buy_caravan_item(String(car_offers[0]["id"]), int(car_offers[0]["cost"])), "Mercado de Caravana vende item rotativo da rodada")
	check(tavern._relic_shrine != null, "Taverna possui Relicário da Harpa (Glifos)")
	SaveManager.add_relic(2)
	var u_g1: bool = SaveManager.unlock_glyph("vanguard")
	var eq_g1: bool = SaveManager.equip_glyph("vanguard")
	var u_g2: bool = SaveManager.unlock_glyph("reaper")
	check(u_g1 and eq_g1 and u_g2 and String(SaveManager.data.get("active_glyph", "")) == "vanguard", "Relicário desbloqueia e equipa Glifos consumindo Relíquias")
	SaveManager.data["unlocked_glyphs"] = []
	SaveManager.data["active_glyph"] = ""
	SaveManager.data["relics"] = 0
	SaveManager.data["caravan_buff"] = ""
	SaveManager.save_game()
	SaveManager.load_game()
	check(SaveManager.get_value("forge_level") == 1 and SaveManager.get_value("altar_level") == 1, "save recarregado mantém compras")
	await frames(10)
	tavern.queue_free()
	await frames(3)

	print("== Sistemas Fase 1")
	var v1_raw := {"version": 1, "gold": 50, "settings": {"screen_shake": false}}
	var v2_mig: Dictionary = SaveManager._migrate(v1_raw)
	check(int(v2_mig.get("version", 0)) == SaveManager.SAVE_VERSION and is_equal_approx(float(v2_mig["settings"]["shake_intensity"]), 0.0), "SaveManager migra v1→v4 mantendo screen_shake→shake_intensity")
	var v3_mig: Dictionary = SaveManager._migrate({"version": 3, "gold": 90})
	check(v3_mig.has("run_history") and v3_mig.has("bestiary") and v3_mig.has("lore_fragments"), "SaveManager migra v3→v4 com histórico, bestiário e lore")
	SaveManager.set_keybinding("dash", [{"type": "key", "code": KEY_SHIFT}])
	check(SaveManager.get_keybindings().has("dash"), "SaveManager persiste remapeamento de teclas")
	SaveManager.select_slot(2)
	SaveManager.data["gold"] = 77
	SaveManager.save_game()
	var s1_sum: Dictionary = SaveManager.get_slot_summary(1)
	check(SaveManager.MAX_SLOTS == 1 and SaveManager.active_slot == 1 and int(s1_sum.get("gold", 0)) == 77, "SaveManager opera em slot único fixo (Slot 1)")
	SaveManager.reset_progress()
	SaveManager.reset_keybindings()
	GameManager.reset_input_bindings()
	check(AudioManager.PRIORITY_SFX.has("boss_roar") and AudioManager.has_method("set_boss_music"), "AudioManager tem canais prioritários e set_boss_music")
	check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("UI") >= 0, "default_bus_layout cria buses Music, SFX e UI")
	AudioManager.set_music_muffled(true)
	AudioManager.set_music_muffled(false)
	var audio_ok: bool = AudioManager.PRIORITY_SFX.has("portal_open")
	for an in ["music_boss", "shield_block", "ice_hit", "poison_hit", "dodge", "portal_open"]:
		if AudioManager._get_stream(an) == null:
			audio_ok = false
			break
	check(audio_ok, "music_boss.wav e 5 novos SFX carregam via AudioManager")

	var ost_ok: bool = true
	for track_id in ["music_menu", "music_menu_2", "music_tavern", "music_tavern_2", "music_dungeon", "music_dungeon_2", "music_boss"]:
		if AudioManager._get_stream(track_id) == null:
			ost_ok = false
			break
	check(ost_ok, "Todas as 7 faixas de OST carregam via AudioManager")

	AudioManager.play_music("music_menu", 0.05)
	await frames(4)
	AudioManager.play_music("music_tavern", 0.05)
	await frames(4)
	AudioManager.play_music("music_dungeon", 0.25)
	get_tree().paused = true
	AudioManager.set_music_muffled(true)
	await frames(24)
	AudioManager.set_music_muffled(false)
	get_tree().paused = false
	var inactive_p: AudioStreamPlayer = AudioManager._music_b if AudioManager._music_active == AudioManager._music_a else AudioManager._music_a
	check(
		AudioManager._music_cue == "music_dungeon"
		and AudioManager._music_active != null and AudioManager._music_active.playing
		and (inactive_p == null or not inactive_p.playing),
		"Crossfade para Dungeon encerra trilha anterior mesmo com pausa e abafamento no mesmo frame"
	)

	var first_dungeon_track: String = AudioManager._music_name
	AudioManager.set_boss_music(true, "mini")
	await frames(4)
	var mini_cue_ok: bool = AudioManager._music_cue in ["music_miniboss", "music_boss"]
	AudioManager.set_boss_music(false)
	await frames(4)
	var returned_rotated: bool = AudioManager._music_cue == "music_dungeon" and AudioManager._music_name != first_dungeon_track
	check(mini_cue_ok and returned_rotated, "Chefe ativa trilha dedicada e retorno à Dungeon alterna playlist (%s -> %s)" % [first_dungeon_track, AudioManager._music_name])
	AudioManager.stop_music()

	print("== Dungeon (vitória modo curto)")
	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.data["preferred_mode"] = "short"
	await _victory_run()
	print("== Dungeon (Demo 15 min — Fase 2)")
	SaveManager.data["selected_hero"] = "azlan"
	await _demo_mode_run()
	print("== Dungeon (derrota)")
	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.data["preferred_mode"] = "short"
	await _defeat_run()
	print("== Demo 0.4 (Infusões Nv20, Lore, Extração & Stress)")
	SaveManager.data["selected_hero"] = "azlan"
	await _demo_04_and_stress_run()
	print("== Demo 0.8 (2º Herói Lyra, Inimigos 4-quadros & Telemetria de Balanceamento)")
	await _mage_run()
	print("== Demo 0.9 (3º Herói Konan/Rogue, Stealth, Caravana & AzlanAnimData)")
	await _rogue_run()
	print("== Demo 1.0 (4º Herói Aldric/Paladino, Escudo, 3 Biomas & Portal de Desafio)")
	await _paladin_run()
	print("== Demo 1.1 (Glifos, Reforja/Transferência de Infusão, Necromante & Esporo Explosivo)")
	await _wave11_systems_run()
	print("== Demo 1.2 (5º Herói Elara/Clériga — Elenco 5/5 GDD & 15 Armas)")
	await _cleric_run()
	print("== Demo 1.3 (Modo Infinito, Conquistas & Sprites 4-Quadros Necromante/Bomber)")
	await _wave13_endless_and_achievements_run()
	print("== Demo 1.4 (Santuários de Bioma, Seletor de Bioma, Killstreak & DungeonBiomes)")
	await _wave14_biomes_and_killstreak_run()
	print("== Demo 1.5 (Dificuldades, Alto Contraste, Compêndio, 10 Conquistas & TavernPanels)")
	await _wave15_difficulty_compendium_accessibility()
	print("== Demo 1.6 (AzlanBalance JSON + Overlay F8 + Curva DES + SFX 44.1 kHz + Anchors)")
	await _azlan_polish_checks()
	_balance_telemetry_check()
	print("== Herói #02 Edwin (Sprites 2.5D Humano/Anão + Retratos + Ícones + VFX + Shaders)")
	await _edwin_assets_vfx_checks()

	print("== Identidade Visual Única dos VFX (docs/GUIA_VFX_2D.md)")
	_vfx_identity_checks()
	print("== Mapas & Level Design (Taverna 5 Níveis + Cripta Sombria Gatekeeper)")
	await _map_redesign_checks()

	Input.action_release("attack")
	Input.action_release("move_right")
	get_tree().paused = false
	_clear_all_caches()
	await frames(4)
	await get_tree().create_timer(0.25, true).timeout
	print("")
	print("Verificações: %d  Falhas: %d" % [_checks, _fails.size()])
	if _fails.is_empty():
		print("SMOKE OK")
		get_tree().quit(0)
	else:
		print("SMOKE FAIL: ", _fails)
		get_tree().quit(1)


func _clear_all_caches() -> void:
	AudioManager.stop_all()
	HeroProjectile.clear_pool()
	MapBuilder.clear_cache()
	Pickup.clear_cache()
	Ambience.clear_cache()
	PixelFX.clear_cache()
	EnvUtil.clear_cache()
	LightUtil.clear_cache()
	Enemy.clear_cache()
	Projectile.clear_cache()
	HeroProjectile.clear_pool()
	FloatText.clear_pool()
	BurstFX.clear_pool()
	UIKit.clear_cache()


func _make_dungeon() -> Node:
	var d: Node = load("res://scenes/dungeon/dungeon.tscn").instantiate()
	add_child(d)
	await frames(3)
	return d


# Correr (Shift): mais rápido que andar, gasta estamina, para ao esgotar e recarrega.
func _check_sprint(h: HeroBase, who: String) -> void:
	var from: Vector2 = h.global_position
	h._cancel_attack()
	h._combo.cancel(true)
	h.stamina = HeroBase.STAMINA_MAX
	h.stamina_exhausted = false
	Input.action_press("move_right")
	var speeds: Array[float] = []
	var run_anim: bool = false
	for run_on in [false, true]:
		if run_on:
			Input.action_press("sprint")
		for _i in range(24):
			h._iframes = 5.0
			await get_tree().physics_frame
		speeds.append(h._move_vel.length())
		run_anim = "run_" in String(h._rig.sprite.animation)
	var drained: bool = h.stamina < HeroBase.STAMINA_MAX - 5.0
	h.stamina = 0.1
	for _i in range(6):
		await get_tree().physics_frame
	var stopped: bool = h.stamina_exhausted and not h.is_sprinting and not ("run_" in String(h._rig.sprite.animation))
	Input.action_release("sprint")
	Input.action_release("move_right")
	for _i in range(150):
		h._iframes = 5.0
		await get_tree().physics_frame
	var recovered: bool = not h.stamina_exhausted and h.stamina > HeroBase.STAMINA_MAX * HeroBase.STAMINA_RECOVER_FRAC
	h.global_position = from
	h.stamina = HeroBase.STAMINA_MAX
	check(speeds[1] > speeds[0] * 1.35 and run_anim and drained and stopped and recovered,
		"%s corre no Shift (%.0f → %.0f px/s), gasta estamina, para ao esgotar e recupera" % [who, speeds[0], speeds[1]])


func _check_run_sheets(h: HeroBase, prefixes: Array, who: String) -> void:
	var ok: bool = true
	for pfx in prefixes:
		for dir in ["down", "side", "up"]:
			var sf: SpriteFrames = h._rig.sprite.sprite_frames
			var tex := sf.get_frame_texture(pfx + "run_" + dir, 0) as AtlasTexture
			if sf.get_frame_count(pfx + "run_" + dir) != 6 or tex == null or not tex.atlas.resource_path.ends_with("run_%s.png" % dir):
				ok = false
	check(ok, "%s: corrida com folha própria de 6 quadros nas 3 direções" % who)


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

	await _check_sprint(hero, "Azlan")
	_check_run_sheets(hero, ["", "sword_", "axe_", "spear_", "raged_"], "Azlan (4 empunhaduras e Bestial)")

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
			var anim_multi_ok: bool = not enemies_now.is_empty()
			if anim_multi_ok and enemies_now[0]._sprite != null and enemies_now[0]._sprite.sprite_frames != null:
				var esf: SpriteFrames = enemies_now[0]._sprite.sprite_frames
				anim_multi_ok = esf.has_animation("walk") and esf.get_frame_count("walk") >= 4 and esf.has_animation("attack") and esf.get_frame_count("attack") >= 4
			check(anim_multi_ok, "Inimigos carregam spritesheets multi-frame (walk + attack 4 quadros)")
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


func _demo_mode_run() -> void:
	SaveManager.data["gold"] = 120
	SaveManager.buy_meal("stew", 20)
	SaveManager.data["preferred_mode"] = "demo"
	var d_scene: PackedScene = load("res://scenes/dungeon/dungeon.tscn")
	var d: Node = d_scene.instantiate()
	d.arena_preset = 1
	add_child(d)
	await frames(4)
	check(RunData.run_mode == "demo" and d.boss_schedule.size() == 3, "modo Demo configura 3 chefes em sequência")
	check(RunData.meal_hp_bonus == 25 and RunData.active_meal == "stew", "refeição da Cozinha é consumida ao entrar na dungeon")
	_pick_choice(d, 0) # Dash II
	var hero: HeroAzlan = d.hero
	hero._iframes = 20.0

	# Testa Gelo + Raio -> Gelo-Trovão e Veneno + Fogo -> Veneno Ácido + Guarda Couraçado + Bruto Investidor
	RunData.equip_weapon(load(RunData.WEAPON_AXE), 1)
	RunData.equip_weapon(load(RunData.WEAPON_SPEAR), 2)
	for _i in range(3):
		RunData.apply_infusion(0, "ice")
		RunData.apply_infusion(1, "lightning")
		RunData.apply_infusion(2, "fire")
	check(RunData.has_fusion("frost_thunder") and RunData.has_fusion("plasma"), "Gelo-Trovão e Plasma ativam com infusões III")
	RunData.infusions[1] = {}
	for _i in range(3):
		RunData.apply_infusion(1, "poison")
	check(RunData.has_fusion("acid_venom"), "Veneno Ácido ativa com Veneno III + Fogo III")

	var sh: Enemy = d.spawn_enemy("shielded", hero.global_position + Vector2(120, 0))
	var ch: Enemy = d.spawn_enemy("charger", hero.global_position + Vector2(160, 0))
	await frames(3)
	sh._facing_vec = Vector2.LEFT
	var dmg_front: float = sh.take_hit(100.0, {"knockback": Vector2(100, 0)})
	var dmg_back: float = sh.take_hit(100.0, {"knockback": Vector2(-100, 0)})
	check(dmg_front < dmg_back, "Guarda Couraçado bloqueia dano frontal (%.1f < %.1f)" % [dmg_front, dmg_back])
	check(ch.is_charger and ch.has_method("apply_stun"), "Bruto Investidor e novos status ativos")

	# Testa Eventos Aleatórios: Mercador Errante + Invasão de Elite
	RunData.add_gold(80)
	d.spawn_merchant_event()
	check(d._merchant != null and is_instance_valid(d._merchant), "Mercador Errante aparece na dungeon")
	d._on_merchant(hero)
	check(d._choice_mode == "merchant", "Mercador abre loja em Ouro da run")
	_pick_choice(d, 0)
	var inv: Enemy = d.spawn_elite_invasion()
	check(inv != null and inv.display_name == "Invasor de Elite", "Invasão de Elite spawna corretamente")

	# Testa progressão dos 3 chefes + Evolução de Kit até Nível 3
	for b_step in range(3):
		d._spawn_boss(String(d.boss_schedule[d.boss_index]["type"]))
		await frames(4)
		check(d._boss != null and is_instance_valid(d._boss), "chefe %d/3 spawnou (%s)" % [b_step + 1, d._boss.display_name])
		d._boss.take_hit(999999.0, {})
		await frames(3)
		if b_step < 2:
			check(d._choice_mode == "boss_kit", "chefe intermediário abre Evolução de Kit")
			_pick_choice(d, 0)

	# Evolui Dash, Passiva e Ativa para testar efeitos Nível 3
	RunData.kit_levels["dash"] = 3
	RunData.kit_levels["passive"] = 3
	RunData.kit_levels["active"] = 3
	hero.dash_cd = 0.0
	hero._try_dash()
	hero.active_cd = 0.0
	hero.state = HeroBase.HeroState.IDLE
	hero._try_active()
	hero._switch_cd = 0.0
	hero._try_switch_cycle(1)
	check(RunData.kit_levels["dash"] == 3 and RunData.kit_levels["passive"] == 3 and RunData.kit_levels["active"] == 3, "habilidades do kit alcançam Nível 3")

	for _k in range(200):
		await get_tree().process_frame
	check(RunData.boss_defeated and bool(GameManager.last_result.get("victory", false)), "3º chefe encerra Demo 15 min com vitória")
	var contracts_now: Array = SaveManager.get_contracts()
	var any_prog: bool = false
	for c in contracts_now:
		if int(c.get("progress", 0)) > 0:
			any_prog = true
			if int(c.get("progress", 0)) >= int(c.get("target", 1)):
				SaveManager.claim_contract(String(c["id"]))
	check(any_prog, "Contratos da Taverna progridem ao concluir a run")

	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _demo_04_and_stress_run() -> void:
	SaveManager.data["preferred_mode"] = "demo"
	var d_scene: PackedScene = load("res://scenes/dungeon/dungeon.tscn")
	var d: Node = d_scene.instantiate()
	d.arena_preset = 2
	add_child(d)
	await frames(4)
	_pick_choice(d, 0)
	var hero: HeroAzlan = d.hero
	hero._iframes = 30.0

	# Infusões de Atributo Nv 20 + oferta +1/+1
	LevelUpSystem.apply_offer({"kind": "attribute_split", "attr_a": "FOR", "attr_b": "DEX"})
	check(RunData.get_attribute("FOR") == 1 and RunData.get_attribute("DEX") == 1, "oferta +1/+1 distribui pontos em dois atributos")
	RunData.add_attribute("FOR", 19)
	RunData.add_attribute("DEX", 19)
	RunData.add_attribute("CON", 20)
	check(RunData.has_attr_infusion("apex_for") and RunData.has_attr_infusion("apex_dex") and RunData.has_attr_infusion("apex_con"), "Infusões individuais Nv 20 ativam")
	check(RunData.has_attr_infusion("blade_storm") and RunData.has_attr_infusion("juggernaut") and RunData.has_attr_infusion("phantom_guard"), "Combinações Nv 20 (Fúria da Lâmina, Colosso e Guarda Fantasma) ativam")

	# Fragmento de Lore
	check(d._lore_stone != null and is_instance_valid(d._lore_stone), "Dungeon possui Altar de Fragmento de Lore")
	d._on_lore_stone(hero)
	check(d._choice_mode == "lore" and d._current_offers.size() == 2, "Fragmento de Lore abre escolha com 2 caminhos")
	_pick_choice(d, 0)
	check(not (SaveManager.data.get("lore_fragments", []) as Array).is_empty(), "Preservar Lore salva fragmento na Crônica")

	# Demo 0.5: Altar de Maldição, Armadilhas Rúnicas, HazardZone, Chefes distintos, Mira & Gamepad Focus
	check(d.hud != null and d.hud._reticle != null, "HUD instancia mira customizada AimReticle")
	check(d._cursed_altar != null and is_instance_valid(d._cursed_altar), "Dungeon possui Altar de Maldição")
	var dmg_mult_before: float = RunData.get_damage_reduction_mult()
	d._on_cursed_altar(hero)
	check(RunData.is_cursed() and is_equal_approx(RunData.get_xp_mult(), 2.0) and RunData.get_damage_reduction_mult() > dmg_mult_before, "Maldição dobra XP/Ouro e eleva dano recebido")
	check(d._traps.size() == 3, "Dungeon cria 3 Armadilhas Rúnicas em áreas livres")

	var hz: HazardZone = HazardZone.spawn(d.world, hero.global_position, 60.0, 1.5, 10.0, 0.2, Color(0.5, 0.95, 0.3), true)
	check(hz != null and is_instance_valid(hz), "HazardZone instancia corretamente")
	var hp_invuln: float = RunData.hp
	hero._iframes = 2.0
	hz._apply_tick()
	check(is_equal_approx(RunData.hp, hp_invuln), "HazardZone respeita i-frames do herói")
	hero._iframes = 0.0
	RunData.attributes["DEX"] = 0
	var hp_vuln: float = RunData.hp
	hz._apply_tick()
	check(RunData.hp < hp_vuln, "HazardZone aplica dano quando herói vulnerável")
	hero._iframes = 30.0
	hz.queue_free()

	var k_boss := BossZombieElite.new()
	k_boss.setup("armored_knight", 1.0, hero)
	d.world.add_child(k_boss)
	var p_boss := BossZombieElite.new()
	p_boss.setup("plague_lord", 1.0, hero)
	d.world.add_child(p_boss)
	await frames(2)
	k_boss._seismic_shockwave()
	p_boss._slam(hero.global_position + Vector2(180, 0))
	check(k_boss._front_shield_mult() < 1.0 and p_boss.boss_id == "plague_lord", "Cavaleiro Couraçado e Lorde da Peste têm mecânicas distintas")
	k_boss.queue_free()
	p_boss.queue_free()
	await frames(2)

	d._open_chest_choice()
	await frames(2)
	check(d._choice.visible and d._choice._cards_box.get_child_count() == 3 and d._choice._cards_box.get_child(0).get_meta("choose_btn").has_focus(), "ChoiceScreen exibe 3 cartas com ícones e foco para Gamepad")
	_pick_choice(d, 0)

	# Wave 6 / Demo 0.6: AStarGrid2D, LOS em área, Áudio 2D, Boss IA por distância, Tilt-Shift & WeaponHitResolver
	check(d.nav_grid != null, "Dungeon constrói grade de pathfinding AStarGrid2D (ArenaGridNav)")
	var l_from := Vector2(580, 500)
	var l_to := Vector2(780, 500)
	if not d._block_rects.is_empty():
		var br: Rect2 = d._block_rects[0]
		l_from = br.get_center() + Vector2(-90, 0)
		l_to = br.get_center() + Vector2(90, 0)
	var nav_d: Vector2 = d.get_nav_direction(hero.global_position, hero.global_position + Vector2(360, 0))
	check(nav_d.length() > 0.5, "ArenaGridNav calcula vetor de desvio válido")
	check(not Combat.has_line_of_sight(get_tree(), l_from, l_to), "Combat.has_line_of_sight bloqueia através de paredes da arena")
	check(Combat.has_line_of_sight(get_tree(), hero.global_position, hero.global_position + Vector2(90, 0)), "Combat.has_line_of_sight libera em espaço aberto")
	AudioManager.play_at("hit", hero.global_position + Vector2(120, 0), 0.7)
	check(AudioManager._pool_2d.size() == AudioManager.SPATIAL_POOL_SIZE, "AudioManager inicializa pool espacial AudioStreamPlayer2D")
	var dof_layer: CanvasLayer = EnvUtil.add_hd2d_tilt_shift(d, 0.75)
	check(dof_layer != null and is_instance_valid(dof_layer), "Shader tilt-shift HD-2D compila e instancia CanvasLayer")
	SaveManager.set_setting("hd2d_dof", false)
	EnvUtil.refresh_hd2d_dof(get_tree())
	var dof_off_ok: bool = not dof_layer.visible
	SaveManager.set_setting("hd2d_dof", true)
	EnvUtil.refresh_hd2d_dof(get_tree())
	check(dof_off_ok and dof_layer.visible, "Toggle de DoF HD-2D atualiza grupos em tempo real")
	check(hero.get("_cam_lookahead") is Vector2, "HeroBase mantém offset dinâmico de look-ahead da câmera")
	var b_near := BossZombieElite.new()
	b_near.setup("boss", 1.0, hero)
	b_near.position = hero.global_position + Vector2(90, 0)
	d.world.add_child(b_near)
	var p_close: int = b_near._next_pattern()
	b_near.position = hero.global_position + Vector2(540, 0)
	b_near._pattern_order = [1, 0, 2]
	var p_far: int = b_near._next_pattern()
	check(p_close != 0 and p_far == 0, "Boss IA evita carga à queima-roupa e prioriza carga de longe")
	b_near.queue_free()
	var w_test: WeaponData = RunData.get_active_weapon()
	var res_arr: Array = WeaponHitResolver.resolve_targets_and_fx(get_tree(), d.world, hero.global_position, hero.global_position, 0.0, "swing_horizontal", w_test, w_test.combo_moves[0], "", 0, Color.WHITE, "", false, deg_to_rad(130.0))
	check(res_arr is Array, "WeaponHitResolver desacoplado executa resolução de alvos e FX")

	# Benchmark de Estresse (60 inimigos variados + 120 pickups + Plasma)
	var etypes := ["common", "runner", "ranged", "shielded", "charger"]
	for i in range(60):
		var ang: float = TAU * float(i) / 60.0
		var pos: Vector2 = hero.global_position + Vector2.from_angle(ang) * randf_range(160.0, 420.0)
		d.spawn_enemy(etypes[i % etypes.size()], pos)
	for j in range(120):
		Pickup.spawn(d.world, hero.global_position + Vector2.from_angle(j * 0.25) * randf_range(80.0, 360.0), "xp" if j % 4 != 0 else "gold", 1)
	Combat.plasma_explosion(hero, d.world, hero.global_position + Vector2(180, 0), 30.0)
	var t0: int = Time.get_ticks_usec()
	for _s in range(20):
		hero._iframes = 10.0
		await get_tree().physics_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / 20.0
	print("  info Stress 60 inimigos + 120 pickups: %.2f ms/frame" % avg_ms)
	check(avg_ms < 250.0, "stress test headless conclui sem travamentos (%.2f ms/frame)" % avg_ms)

	# Demo 0.7: Pooling FloatText/BurstFX + Evento Contrato de Caçador
	BurstFX.spawn(d.world, hero.global_position, Color.GOLD, 50.0, 8, false, 0.08)
	FloatText.spawn(d.world, hero.global_position, "POOL", Color.WHITE, 18)
	await get_tree().create_timer(0.8, true).timeout
	check(BurstFX._pool.size() > 0 and FloatText._pool.size() > 0, "Object Pooling recicla nós de BurstFX e FloatText")
	var gold_pre_bounty: int = RunData.gold
	var rr_pre_bounty: int = RunData.rerolls_left
	d.start_bounty_event(2, 25.0)
	check(d.bounty_active and d.bounty_target == 2, "Evento Contrato de Caçador ativa objetivo cronometrado no dungeon")
	var kill_cnt: int = 0
	for be in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(be) and not bool(be.get("dead")):
			be.take_hit(99999.0, {})
			kill_cnt += 1
			if kill_cnt >= 2:
				break
	await frames(2)
	check(not d.bounty_active and RunData.gold >= gold_pre_bounty + 35 and RunData.rerolls_left == rr_pre_bounty + 1, "Cumprir Contrato de Caçador concede +35 Ouro, +1 Reroll e fecha objetivo")

	# Cristal de Fuga & Portal de Extração
	RunData.add_gold(90)
	d.spawn_merchant_event()
	d._on_merchant(hero)
	var crystal_idx: int = -1
	for oi in range(d._current_offers.size()):
		if String(d._current_offers[oi].get("kind", "")) == "merchant_crystal":
			crystal_idx = oi
			break
	check(crystal_idx >= 0, "Mercador oferece Cristal de Fuga quando herói tem ouro")
	_pick_choice(d, crystal_idx)
	var gold_run: int = RunData.gold
	check(gold_run > 0 and RunData.has_escape_crystal and d._extraction_portal != null and is_instance_valid(d._extraction_portal), "Comprar Cristal de Fuga abre Portal de Extração")
	d._on_extract(hero)
	check(bool(GameManager.last_result.get("extracted", false)) and int(GameManager.last_result.get("gold", 0)) == gold_run, "Extração preserva 100%% do ouro (%d) e marca extracted" % gold_run)
	check(not (SaveManager.data.get("run_history", []) as Array).is_empty(), "Crônica registra histórico de runs")

	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _mage_run() -> void:
	SaveManager.data["selected_hero"] = "mage"
	SaveManager.data["preferred_mode"] = "short"
	var d: Node = await _make_dungeon()
	check(d.hero is HeroMage, "Dungeon instancia Herói #02 Edwin (HeroMage)")
	var edwin: HeroMage = d.hero as HeroMage
	var start_w: WeaponData = RunData.get_active_weapon()
	check(start_w != null and start_w.weapon_name == "Dardo de Chamas", "Edwin inicia equipado com Dardo de Chamas")
	_pick_choice(d, 1) # Fluxo Arcano II
	check(int(RunData.kit_levels.get("passive", 1)) == 2 and edwin.get_mana_stack_cap() == 4, "Fluxo Arcano II reduz teto para 4 acúmulos")

	# Cria 2 inimigos na linha de tiro de Edwin e dispara conjuração + skills
	var e1: Enemy = d.spawn_enemy("common", edwin.global_position + Vector2(140, 0))
	var e2: Enemy = d.spawn_enemy("runner", edwin.global_position + Vector2(110, 20))
	edwin.aim_locked = true
	edwin.facing_angle = 0.0
	edwin._try_attack()
	for _i in range(25):
		edwin._iframes = 5.0
		await get_tree().physics_frame
	check(edwin.mana_stacks > 0, "Conjuração de Edwin gera Acúmulos de Mana (%d)" % edwin.mana_stacks)
	var live_aura: Dictionary = edwin.get_wild_aura()
	check(not live_aura.is_empty() and float(live_aura.get("intensity", -1.0)) >= 0.0,
		"HeroMage acopla a aura arcana ao body_pivot do rig e a atualiza em combate")
	# ── Coerência de entrega: contato × projétil × feixe × zona ──────────────
	var delivery_ok: bool = true
	for sid in ["flame_dart", "arcane_missile", "chromatic_orb", "glacial_ray", "ember_cone", "arcane_bonfire", "galvanic_touch", "chill_touch"]:
		if not HeroMage.SPELL_DELIVERY.has(sid):
			delivery_ok = false
	var contact_ok: bool = (HeroMage.SPELL_DELIVERY["chill_touch"] == "contact"
		and HeroMage.SPELL_DELIVERY["galvanic_touch"] == "contact"
		and HeroMage.SPELL_DELIVERY["ember_cone"] == "contact"
		and HeroMage.SPELL_DELIVERY["glacial_ray"] == "beam")
	var touch_w: WeaponData = load("res://resources/weapons/weapon_spell_chill_touch.tres")
	var touch_reach_ok: bool = touch_w != null and touch_w.reach <= 160.0
	check(delivery_ok and contact_ok and touch_reach_ok,
		"As 8 magias declaram entrega explícita: Toques são contato (alcance %.0f) e Raio Glacial é feixe" % touch_w.reach)

	# "Toque Gelado" não pode mais acertar como tiro: longe não encosta, perto sim
	RunData.equip_weapon(touch_w, 0)
	RunData.switch_weapon(0)
	var far_e: Enemy = d.spawn_enemy("common", edwin.global_position + Vector2(360, 0))
	var far_hp0: float = far_e.hp
	edwin.facing_angle = 0.0
	edwin._try_attack()
	for _i in range(30):
		edwin._iframes = 5.0
		await get_tree().physics_frame
	var far_untouched: bool = is_instance_valid(far_e) and is_equal_approx(far_e.hp, far_hp0)
	var near_e: Enemy = d.spawn_enemy("common", edwin.global_position + Vector2(74, 0))
	var near_hp0: float = near_e.hp
	edwin._try_attack()
	for _i in range(30):
		edwin._iframes = 5.0
		await get_tree().physics_frame
	var near_hit: bool = not is_instance_valid(near_e) or near_e.hp < near_hp0
	check(far_untouched and near_hit, "Toque Gelado só conecta em contato (360 px intacto, 74 px atingido)")

	await _check_sprint(edwin, "Edwin")
	_check_run_sheets(edwin, ["", "dwarf_"], "Edwin e Anão")

	# Cone de Brasas: uma única labareda, presa ao corpo e nascendo fora da silhueta
	var ember_ok := true
	for ea in [0.0, PI * 0.25, PI * 0.5, PI, -PI * 0.5]:
		for ci in range(3):
			EdwinVFX.spawn_spell_fx(edwin.get_parent(), "ember_cone", edwin.global_position + Vector2.from_angle(ea) * 48.0 + Vector2(0, -44), ea, Vector2.ZERO, false, ci, edwin)
		var live_n: int = 0
		for ch_e in edwin.get_children():
			if ch_e is AnimatedSprite2D and not ch_e.is_queued_for_deletion():
				live_n += 1
		var breath: Node2D = edwin.get_meta(EdwinVFX.EMBER_META) as Node2D
		var clear_body: bool = absf(breath.position.x) >= 26.0 or breath.position.y >= -16.0 or breath.z_index < 0
		if live_n != 1 or not clear_body:
			ember_ok = false
	EdwinVFX.stop_ember_breath(edwin)
	check(ember_ok and not edwin.has_meta(EdwinVFX.EMBER_META), "Cone de Brasas: labareda única, presa a Edwin e sem atravessar o corpo")

	# Raio Glacial é hitscan: acerta no mesmo quadro, sem tempo de viagem
	var ray_w: WeaponData = load("res://resources/weapons/weapon_spell_glacial_ray.tres")
	RunData.equip_weapon(ray_w, 0)
	RunData.switch_weapon(0)
	var beam_e: Enemy = d.spawn_enemy("common", edwin.global_position + Vector2(300, 0))
	var beam_hp0: float = beam_e.hp
	edwin.facing_angle = 0.0
	edwin._try_attack()
	for _i in range(30):
		edwin._iframes = 5.0
		edwin.facing_angle = 0.0
		await get_tree().physics_frame
	check(not is_instance_valid(beam_e) or beam_e.hp < beam_hp0, "Raio Glacial atinge por feixe instantâneo a 300 px")

	# Conjuração mirando para a ESQUERDA não pode inverter sprite.flip_h para false
	edwin.facing_angle = PI
	edwin._try_attack()
	var left_flip_ok := true
	for _i in range(20):
		edwin._iframes = 5.0
		edwin.facing_angle = PI
		await get_tree().physics_frame
		if edwin._atk_move != null and not edwin._rig.sprite.flip_h:
			left_flip_ok = false
	check(left_flip_ok, "Conjuração mirando à esquerda mantém sprite.flip_h = true (bug flip_override=2 corrigido)")

	# Míssil Arcano evolui a salva nos 3 compassos (2 -> 3 -> 5 projéteis) e Fogueira/Raio limpam sem vazar
	var mis_w: WeaponData = load("res://resources/weapons/weapon_spell_arcane_missile.tres")
	RunData.equip_weapon(mis_w, 0)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	edwin.facing_angle = PI * 0.5
	var mis_world: Node = edwin.get_parent()
	for ch in mis_world.get_children():
		if ch is HeroProjectile and ch.is_processing():
			ch.life = 0.001
	await frames(2)
	var mis_counts: Array[int] = []
	for step_i in range(3):
		edwin._try_attack()
		var spawned_n: int = 0
		for _f in range(30):
			edwin._iframes = 5.0
			await get_tree().physics_frame
			var cur_n: int = 0
			for ch in mis_world.get_children():
				if ch is HeroProjectile and ch.is_processing() and ch.spell_id == "arcane_missile":
					cur_n += 1
			if cur_n > 0:
				spawned_n = cur_n
				for ch in mis_world.get_children():
					if ch is HeroProjectile and ch.is_processing() and ch.spell_id == "arcane_missile":
						ch.life = 0.001
				break
		for _w in range(30):
			edwin._iframes = 5.0
			if edwin._atk_move == null:
				break
			await get_tree().physics_frame
		mis_counts.append(spawned_n)
		await frames(2)
	check(mis_counts.size() == 3 and mis_counts[0] == 2 and mis_counts[1] == 3 and mis_counts[2] == 5,
		"Míssil Arcano evolui salva 2 -> 3 -> 5 ao longo do combo (%s)" % [str(mis_counts)])

	var bon_w: WeaponData = load("res://resources/weapons/weapon_spell_arcane_bonfire.tres")
	RunData.equip_weapon(bon_w, 0)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	for existing_e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(existing_e) and existing_e is Node2D:
			var dv_e: Vector2 = (existing_e as Node2D).global_position - edwin.global_position
			if dv_e.length() < 260.0 and dv_e.normalized().dot(Vector2.UP) > 0.4:
				(existing_e as Node2D).global_position += Vector2(0, 420)
	var bon_e: Enemy = d.spawn_enemy("common", edwin.global_position + Vector2(0, -135))
	var bon_hp0: float = bon_e.hp
	var fx_check_host := Node2D.new()
	d.add_child(fx_check_host)
	EdwinVFX.spawn_spell_fx(fx_check_host, "glacial_ray", Vector2.ZERO, 0.0, Vector2(200, 0), false)
	var ray_no_loop := true
	for ch in fx_check_host.get_children():
		if ch is AnimatedSprite2D and (ch as AnimatedSprite2D).sprite_frames != null:
			if (ch as AnimatedSprite2D).sprite_frames.get_animation_loop("default"):
				ray_no_loop = false
	fx_check_host.queue_free()
	edwin.facing_angle = -PI * 0.5
	edwin._try_attack()
	for _i in range(32):
		edwin._iframes = 5.0
		edwin.facing_angle = -PI * 0.5
		await get_tree().physics_frame
	var bon_erupt_hit: bool = not is_instance_valid(bon_e) or bon_e.hp < bon_hp0
	check(ray_no_loop and bon_erupt_hit, "Raio Glacial termina loop=false sem vazar e Fogueira Arcana causa dano imediato de erupção")

	# O corpo do projétil tem de ser SPRITE da biblioteca, nunca polígono em código
	var sheets_ok: bool = true
	for sid in ["flame_dart", "arcane_missile", "chromatic_orb"]:
		var sheet: String = String(HeroProjectile.SHEET_BY_SPELL.get(sid, ""))
		if sheet == "" or not FileAccess.file_exists("res://assets/vfx/pixelfx/" + sheet + ".json"):
			sheets_ok = false
	var live_body: HeroProjectile = HeroProjectile.spawn(d, edwin.global_position, Vector2.RIGHT, 300.0, 1.0, 0, edwin, {"spell_id": "flame_dart", "life": 0.4})
	await get_tree().process_frame
	var has_sprite: bool = false
	if is_instance_valid(live_body):
		for ch in live_body.get_children():
			if ch is AnimatedSprite2D:
				has_sprite = true
	check(sheets_ok and has_sprite, "Projéteis usam sprite pixelfx por magia (sem polígono desenhado em GDScript)")

	# ── TETO de movimento do sprite na conjuração (decisão do autor, 09/12/2026) ──
	# A versão anterior deslocava/girava o PNG inteiro e virou "asset parado balançando",
	# desconfortável de ver. Agora o teste garante o OPOSTO: o corpo acompanha de leve e
	# nada mais. Fluidez tem de vir de quadro desenhado, não de transformação.
	RunData.equip_weapon(start_w, 0)
	RunData.switch_weapon(0)
	edwin.facing_angle = 0.0
	var max_off := 0.0
	var max_twist := 0.0
	var max_skew := 0.0
	edwin._try_attack()
	for _i in range(26):
		edwin._iframes = 5.0
		await get_tree().physics_frame
		var bp: Node2D = edwin._rig.body_pivot
		max_off = maxf(max_off, bp.position.length())
		max_twist = maxf(max_twist, absf(bp.rotation))
		max_skew = maxf(max_skew, absf(bp.skew))
	check(max_off <= 6.0 and max_twist <= 0.01 and max_skew <= 0.12,
		"Conjuração não balança o sprite: deslocamento %.1f px (teto 6), torção %.3f, inclinação %.3f" % [max_off, max_twist, max_skew])

	# ── Animações dedicadas por tipo/compasso, zero hitstop no vazio e Spell-Weaving ──
	var anim_fams_ok := true
	var sf_ed: SpriteFrames = edwin._rig.sprite.sprite_frames
	for fam in ["attack_", "cast_jab_", "cast_sweep_", "cast_slam_", "cast_palm_", "cast_claw_", "cast_throw_", "cast_channel_"]:
		for dkey in ["down", "side", "up"]:
			var aname: String = fam + dkey
			if not sf_ed.has_animation(aname) or sf_ed.get_frame_count(aname) < 4:
				anim_fams_ok = false
	# O antigo soco no chão (cast_slam) saiu de todas as magias e da habilidade ativa.
	var slam_users: Array[String] = []
	for wf in DirAccess.get_files_at("res://resources/weapons/"):
		if wf.begins_with("weapon_spell_") and wf.ends_with(".tres"):
			for cm in (load("res://resources/weapons/" + wf) as WeaponData).combo_moves:
				if cm.body_animation == "cast_slam":
					slam_users.append(wf)
	check(slam_users.is_empty() and not EdwinAnimData.skill_anim_for_active(false, "side").begins_with("cast_slam"),
		"Nenhuma magia de Edwin usa o antigo soco no chão %s" % [slam_users])
	var combo_anims: Array[String] = []
	var empty_hit_ts_ok := true
	RunData.equip_weapon(start_w, 0)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	for ex_e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(ex_e) and ex_e is Node2D:
			(ex_e as Node2D).global_position = edwin.global_position + Vector2(-600, -600)
	edwin.facing_angle = 0.0
	for _ci in range(3):
		edwin._try_attack()
		for _f in range(32):
			edwin._iframes = 5.0
			await get_tree().physics_frame
			if edwin._atk_anim_key != "" and (combo_anims.is_empty() or combo_anims[-1] != edwin._atk_anim_key):
				combo_anims.append(edwin._atk_anim_key)
			if edwin._atk_move != null and not is_equal_approx(Engine.time_scale, 1.0):
				empty_hit_ts_ok = false
			if edwin._atk_move == null:
				break
	var varied_combo: bool = combo_anims.size() >= 3 and combo_anims[0] != combo_anims[1] and combo_anims[1] != combo_anims[2]
	check(anim_fams_ok and varied_combo and empty_hit_ts_ok,
		"Edwin alterna gestos dedicados (%s) e mantém time_scale=1.0 ao conjurar no vazio" % [str(combo_anims)])

	# Spell-Weaving: trocar de magia logo após o hit cancela a recuperação e ativa _weave_boost_t
	RunData.equip_weapon(start_w, 0)
	RunData.equip_weapon(mis_w, 1)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	edwin._try_attack()
	for _f in range(20):
		edwin._iframes = 5.0
		await get_tree().physics_frame
		if edwin._combo.is_attacking() and edwin._combo._hit_emitted:
			break
	RunData.switch_weapon(1)
	check(edwin._weave_boost_t > 0.0, "Spell-Weaving ativa bônus de cadência (%.2fs) ao trocar após o hit" % edwin._weave_boost_t)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	RunData.switch_weapon(0)

	# Alternância Esquerda/Direita na vertical (down/up), Dash-Weaving pós-Blink e deslize na Onda de Choque
	# (executado antes de polymorph_dwarf, pois a forma Anão usa família própria sem flip alternado)
	RunData.equip_weapon(start_w, 0)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	edwin.facing_angle = PI * 0.5
	var v_flips: Array[bool] = []
	for _vi in range(2):
		edwin._try_attack()
		for _vf in range(24):
			edwin._iframes = 5.0
			await get_tree().physics_frame
			if edwin._atk_move != null and edwin._atk_index == _vi:
				v_flips.append(edwin._rig.sprite.flip_h)
				break
		for _vw in range(28):
			edwin._iframes = 5.0
			if edwin._atk_move == null:
				break
			await get_tree().physics_frame
	var flip_alt_ok: bool = v_flips.size() == 2 and v_flips[0] != v_flips[1]
	edwin.dash_cd = 0.0
	edwin._weave_boost_t = 0.0
	edwin._try_dash()
	var blink_weave_ok: bool = edwin._weave_boost_t > 0.0
	edwin.active_cd = 0.0
	edwin._move_vel = Vector2(200.0, 0.0)
	edwin._try_active()
	await get_tree().physics_frame
	var active_slide_ok: bool = edwin.velocity.length() > 10.0
	edwin._skill_time = 0.0
	edwin.state = HeroBase.HeroState.IDLE
	edwin.dash_cd = 0.0
	edwin.active_cd = 0.0
	check(flip_alt_ok and blink_weave_ok and active_slide_ok,
		"Edwin alterna mãos na vertical (%s), ativa Dash-Weaving pós-Blink e desliza na Onda de Choque" % [str(v_flips)])

	var pre_blink: Vector2 = edwin.global_position
	edwin._try_dash()
	check(edwin.global_position.distance_to(pre_blink) > 80.0, "Blink Arcano teleporta Edwin com segurança")
	if is_instance_valid(e1):
		e1.position = edwin.global_position + Vector2(70, 0)
	if is_instance_valid(e2):
		e2.position = edwin.global_position + Vector2(-70, 0)
	edwin._try_active()
	await frames(3)
	check(edwin.active_cd > 0.0, "Onda de Choque dispara e aplica vulnerabilidade/dano")

	# Testa todos os 5 resultados do Surto de Magia Selvagem + Polimorfia Anão
	var r0: float = edwin.get_hurtbox_radius()
	edwin.trigger_wild_surge_outcome("prismatic_spray")
	edwin.trigger_wild_surge_outcome("spontaneous_ignition")
	var mirrors_ok: bool = edwin.get_mirror_charges() == 3
	edwin.trigger_wild_surge_outcome("grease_and_missiles")
	edwin.trigger_wild_surge_outcome("polymorph_dwarf")
	var poly_ok: bool = edwin.is_dwarf and edwin.dwarf_polymorph_used and edwin.get_hurtbox_radius() < r0 * 0.75
	var pool_removed := true
	for _r in range(80):
		if edwin.roll_wild_surge_id() == "polymorph_dwarf":
			pool_removed = false
			break
	edwin.trigger_wild_surge_outcome("meteor_swarm")
	check(edwin.is_ultimate_active() and mirrors_ok and poly_ok and pool_removed, "Surto de Magia Selvagem valida 5 resultados (Reflexos=3, Anão -28%% hurtbox e remoção da roleta)")
	for _u in range(32):
		edwin._iframes = 5.0
		await get_tree().physics_frame

	# Regressão: Edwin deve responder ao botão "interact" (E) na Taverna (combat_enabled=false) e na Dungeon (true)
	var mock_scr := GDScript.new()
	mock_scr.source_code = "extends Node2D\nvar interact_radius: float = 90.0\nvar calls: int = 0\nfunc can_interact() -> bool:\n\treturn true\nfunc interact(_h: Node) -> void:\n\tcalls += 1\n"
	mock_scr.reload()
	var mock_int: Node2D = mock_scr.new()
	mock_int.add_to_group("interactable")
	d.add_child(mock_int)
	mock_int.global_position = edwin.global_position
	var ev_e := InputEventAction.new()
	ev_e.action = "interact"
	ev_e.pressed = true
	var prev_ce: bool = edwin.combat_enabled
	edwin.combat_enabled = false
	edwin._update_interactable()
	edwin._unhandled_input(ev_e)
	var ok_tavern: bool = int(mock_int.get("calls")) == 1
	edwin.combat_enabled = true
	edwin._update_interactable()
	edwin._unhandled_input(ev_e)
	var ok_dungeon: bool = int(mock_int.get("calls")) == 2
	edwin.combat_enabled = prev_ce
	edwin.current_interactable = null
	mock_int.queue_free()
	check(ok_tavern and ok_dungeon, "Edwin aciona interação ('E') na Taverna (combat_enabled=false) e na Dungeon (combat_enabled=true)")

	# Regressão: Dardo de Chamas dispara exatamente 1 projétil por golpe (sem tiro duplo acidental)
	RunData.equip_weapon(start_w, 0)
	RunData.switch_weapon(0)
	edwin._cancel_attack()
	edwin._combo.cancel(true)
	edwin.facing_angle = PI * 0.5
	var fd_world: Node = edwin.get_parent()
	for ch in fd_world.get_children():
		if ch is HeroProjectile and ch.is_processing():
			ch.life = 0.001
	await frames(2)
	var fd_counts: Array[int] = []
	for _fi in range(3):
		edwin._try_attack()
		var spawned_fd: int = 0
		for _f in range(36):
			edwin._iframes = 5.0
			await get_tree().physics_frame
			var cur_fd: int = 0
			for ch in fd_world.get_children():
				if ch is HeroProjectile and ch.is_processing() and ch.spell_id == "flame_dart":
					cur_fd += 1
			if cur_fd > 0:
				spawned_fd = cur_fd
				for ch in fd_world.get_children():
					if ch is HeroProjectile and ch.is_processing() and ch.spell_id == "flame_dart":
						ch.life = 0.001
				break
		for _w in range(42):
			edwin._iframes = 5.0
			if edwin._atk_move == null:
				break
			await get_tree().physics_frame
		fd_counts.append(spawned_fd)
		await frames(2)
	check(fd_counts.size() == 3 and fd_counts[0] == 1 and fd_counts[1] == 1 and fd_counts[2] == 1,
		"Dardo de Chamas dispara exatamente 1 projétil por golpe (%s)" % [str(fd_counts)])

	# Regressão: Separação Edwin x Azlan (sem Sangue Leonino) + Infusões Arcanas Nv 20+20 + Marcos GDD
	var sep_ok: bool = (
		not RunData.is_proficiency_eligible("regen")
		and not RunData.is_proficiency_eligible("magnet")
		and RunData.is_proficiency_eligible("arcane_ward")
		and RunData.is_proficiency_eligible("astral_pull")
		and RunData.is_proficiency_eligible("wild_focus")
	)
	check(sep_ok, "Edwin bloqueia Sangue Leonino/Instinto de Caçador e libera proficiências arcanas exclusivas")

	var prev_lv: int = RunData.current_level
	RunData.current_level = 5
	var ms5: Dictionary = RunData.get_level_milestone_info(5)
	var offers_m: Array = LevelUpSystem.generate_offers(3)
	var has_arcane_attr := false
	var has_spell := false
	var meta_ok: bool = not offers_m.is_empty()
	for off in offers_m:
		var k: String = String(off.get("kind", ""))
		if k == "attribute" and String(off.get("attr", "")) in ["INT", "WIS", "CHA", "CON"]:
			has_arcane_attr = true
		elif k == "attribute_split":
			has_arcane_attr = true
		elif k == "weapon":
			has_spell = true
		if not off.has("before_after") or not off.has("milestone_tag"):
			meta_ok = false
	check(not ms5.is_empty() and bool(ms5.get("major", false)) and has_arcane_attr and meta_ok,
		"Marco GDD Nv 5 expõe título/prioridade e metadados before_after/milestone_tag (magia=%s)" % str(has_spell))

	# ChoiceScreen renderiza ícone real spell_flame_dart.png (nunca weapon_sword.png) e atributos de Edwin
	d._choice.open("Nível 5", "Marco Maior", [
		{"kind": "weapon", "path": RunData.SPELL_FLAME_DART, "title": "Dardo de Chamas", "desc": "Teste", "tag": "MAGIA", "color": Color(1.0, 0.55, 0.25), "before_after": "Slot [2/3] livre → Dardo de Chamas", "milestone_tag": "★ MARCO NV 5 · MAGIA", "is_milestone_card": true},
	], 0, "level")
	await frames(2)
	var found_spell_tex := false
	var found_sword_tex := false
	var stack: Array = [d._choice._cards_box.get_child(0)]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is TextureRect and (n as TextureRect).texture != null:
			var rpath: String = (n as TextureRect).texture.resource_path
			if rpath.ends_with("spell_flame_dart.png"):
				found_spell_tex = true
			if rpath.ends_with("weapon_sword.png"):
				found_sword_tex = true
		for ch in n.get_children():
			stack.append(ch)
	var strip_ok: bool = "INT" in d._choice._build_strip.text and not ("FOR" in d._choice._build_strip.text)
	var ms_banner_ok: bool = d._choice._milestone_slot.visible and d._choice._milestone_slot.get_child_count() > 0
	d._choice._open = false
	d._choice.visible = false
	RunData.current_level = prev_lv
	check(found_spell_tex and not found_sword_tex and strip_ok and ms_banner_ok,
		"ChoiceScreen exibe spell_flame_dart.png real (sem espada), strip INT/WIS/CHA/CON e banner de Marco Nv 5")

	RunData.add_attribute("INT", 20)
	RunData.add_attribute("WIS", 20)
	RunData.add_attribute("CHA", 20)
	RunData.add_attribute("CON", 20)
	check(
		RunData.has_attr_infusion("astral_archmage")
		and RunData.has_attr_infusion("chaos_sovereign")
		and RunData.has_attr_infusion("arcane_vessel"),
		"Infusões duplas Nv 20+20 arcanas (Arquimago Astral, Soberano do Caos, Vaso Imortal) ativam em Edwin"
	)

	d._finish(true, "Edwin validou as 8 magias e o Surto Selvagem.")
	check(not RunData.damage_by_source.is_empty(), "Combat/Skills registram breakdown de dano por fonte (%d fontes)" % RunData.damage_by_source.size())
	check(d._result.visible, "ResultScreen exibe resumo de Edwin e Breakdown de Dano")

	SaveManager.data["selected_hero"] = "azlan"
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _rogue_run() -> void:
	SaveManager.data["selected_hero"] = "rogue"
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.data["caravan_buff"] = "extra_reroll"
	SaveManager.save_game()
	var d: Node = await _make_dungeon()
	check(d.hero is HeroRogue, "Dungeon instancia 3º herói Konan (HeroRogue)")
	var rogue: HeroRogue = d.hero as HeroRogue
	var start_w: WeaponData = RunData.get_active_weapon()
	check(start_w != null and start_w.weapon_name == "Adagas Duplas" and RunData.rerolls_left >= 3, "Konan inicia com Adagas Duplas e consome buff da Caravana (+2 Rerolls)")
	_pick_choice(d, 0) # Passo de Sombra II
	check(rogue.dash_charges == 2 and rogue.get_max_dash_charges() == 2, "Passo de Sombra inicia com 2 cargas")

	rogue._try_dash()
	await frames(14)
	rogue._try_dash()
	check(rogue.dash_charges == 0, "Passo de Sombra consome 2 cargas sequenciais")

	var e1: Enemy = d.spawn_enemy("common", rogue.global_position + Vector2(65, 0))
	await frames(14)
	rogue._try_active()
	check(rogue.is_stealthed(), "Bomba de Fumaça deixa a Konan furtiva")
	await frames(4)
	rogue.aim_locked = true
	rogue.facing_angle = 0.0
	if is_instance_valid(e1) and not e1.dead:
		e1.position = rogue.global_position + Vector2(45, 0)
	rogue._try_attack()
	for _i in range(20):
		rogue._iframes = 5.0
		await get_tree().physics_frame

	check(not rogue.is_stealthed(), "Atacar encerra a furtividade da Konan")
	await _konan_checks(d, rogue)

	RunData.ultimate_charge = 100.0
	rogue._try_ultimate()
	check(rogue.is_ultimate_active() and rogue.is_invulnerable(), "X-Strike torna Konan inalvejável durante a ultimate")
	for _u in range(30):
		await get_tree().physics_frame

	var offers_r: Array = LevelUpSystem.generate_offers()
	var has_rogue_w := false
	for off in offers_r:
		if String(off.get("kind", "")) == "weapon" and "Facas" in String(off.get("title", "")):
			has_rogue_w = true
	check(has_rogue_w, "LevelUpSystem oferece Facas de Arremesso para Konan")
	check(AzlanAnimData.IMPACT_FRAME.has("sword_atk_h"), "AzlanAnimData centraliza perfis de animação extraídos de HeroAzlan")

	SaveManager.data["selected_hero"] = "azlan"
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _konan_checks(d: Node, k: HeroRogue) -> void:
	# Toda animação tem folha própria de 6 quadros nas 3 direções (nada de cair no idle)
	var missing: Array[String] = []
	var fams: Array = KonanAnimData.LOCO_FPS.keys() + KonanAnimData.ACTIONS
	for fam in fams:
		for dir in KonanAnimData.DIRS:
			var n: String = "%s_%s" % [fam, dir]
			if not ResourceLoader.exists(KonanAnimData.SHEET_DIR + n + ".png") or k._sprite.sprite_frames.get_frame_count(n) != 6:
				missing.append(n)
	check(missing.is_empty(), "Konan tem as %d folhas próprias de 6 quadros%s" % [fams.size() * 3, "" if missing.is_empty() else " — faltam " + str(missing)])

	# Cada passo do combo das 3 armas aponta para uma folha existente
	var combo_ok := true
	for wp in [RunData.WEAPON_DAGGER, RunData.WEAPON_KNIVES, RunData.WEAPON_CROSSBOW]:
		var w: WeaponData = load(wp)
		for mv in w.combo_moves:
			combo_ok = combo_ok and KonanAnimData.ACTIONS.has(mv.body_animation) and KonanAnimData.attack_anim(mv, w, false) == mv.body_animation
	check(combo_ok, "Todos os golpes de adaga, faca e besta usam folha própria da Konan")
	check(
		KonanAnimData.loco_prefix(load(RunData.WEAPON_DAGGER), false, false) == "dagger_"
		and KonanAnimData.loco_prefix(load(RunData.WEAPON_CROSSBOW), false, false) == "xbow_"
		and KonanAnimData.loco_prefix(load(RunData.WEAPON_KNIVES), false, false) == ""
		and KonanAnimData.loco_prefix(load(RunData.WEAPON_DAGGER), true, false) == "stealth_",
		"A pose de andar segue a arma na mão e a furtividade"
	)

	# Oportunista: pelas costas crita, de frente com HP parcial não
	var e: Enemy = d.spawn_enemy("common", k.global_position + Vector2(50, 0))
	await frames(3)
	e.hp = e.max_hp * 0.5
	e._facing_vec = Vector2.RIGHT
	var back: bool = k._is_opportunist_crit(e, false)
	e._facing_vec = Vector2.LEFT
	var front: bool = k._is_opportunist_crit(e, false)
	check(back and not front, "Oportunista garante crítico só pelas costas (HP parcial)")
	e._facing_vec = Vector2.RIGHT
	var mod: Dictionary = k.modify_projectile_hit(e, 10.0, false, false)
	check(bool(mod["crit"]) and float(mod["damage"]) >= 20.0, "Faca e virote também acertam pelas costas")

	# O disparo sai da mão mas segue a linha da mira: acerta quem está exatamente na direção apontada
	var missed: Array[String] = []
	var old_slot: int = RunData.active_slot
	for wp in [RunData.WEAPON_KNIVES, RunData.WEAPON_CROSSBOW]:
		for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var w: WeaponData = load(wp)
			e.position = k.global_position + dv * 110.0
			e.hp = e.max_hp * 0.5
			var hp0: float = e.hp
			k._cancel_attack()
			k._update_direction_25d(dv, true, true)
			k._atk_anim = "throw" if wp == RunData.WEAPON_KNIVES else "shoot"
			k._launch_projectiles(k.get_parent(), w, 0, 1.0, false, false, dv, Color.WHITE)
			for _i in range(16):
				e.position = k.global_position + dv * 110.0
				await get_tree().physics_frame
			if is_instance_valid(e) and e.hp >= hp0:
				missed.append("%s %s" % [w.display_name if "display_name" in w else wp, dv])
	RunData.active_slot = old_slot
	check(missed.is_empty(), "Faca e virote acertam o alvo na linha da mira nas 4 direções%s" % ("" if missed.is_empty() else " — erraram " + str(missed)))

	# Porta, forja, altar e baús: a tecla de interagir tem de responder com e sem combate liberado
	var mock_scr := GDScript.new()
	mock_scr.source_code = "extends Node2D\nvar interact_radius: float = 90.0\nvar calls: int = 0\nfunc can_interact() -> bool:\n\treturn true\nfunc interact(_h: Node) -> void:\n\tcalls += 1\n"
	mock_scr.reload()
	var mock: Node2D = mock_scr.new()
	mock.add_to_group("interactable")
	d.add_child(mock)
	mock.global_position = k.global_position
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	for ce in [false, true]:
		k.combat_enabled = ce
		k._update_interactable()
		k._unhandled_input(ev)
	check(int(mock.get("calls")) == 2, "Konan aciona interação ('E') com e sem combate (porta da dungeon, forja, baús)")
	k.current_interactable = null
	mock.remove_from_group("interactable")
	mock.queue_free()

	# Saindo da fumaça, a adaga vira execução
	k._cancel_attack()
	k.state = HeroBase.HeroState.IDLE
	k.stealth_time = 1.0
	k._try_attack()
	check(k._atk_anim == "backstab", "Primeiro golpe saindo da fumaça é a execução pelas costas")
	k._cancel_attack()
	k.state = HeroBase.HeroState.IDLE
	k.stealth_time = 0.0

	# Bomba: o estouro vem no quadro em que a esfera toca o chão, uma vez só
	e.position = k.global_position + Vector2(60, 0)
	e.hp = e.max_hp
	var hp0: float = e.hp
	k.active_cd = 0.0
	k._try_active()
	var held: bool = e.hp == hp0
	for _i in range(24):
		k._iframes = 5.0
		await get_tree().physics_frame
	check(held and (not is_instance_valid(e) or e.dead or e.hp < hp0) and k._skill_popped, "Bomba de Fumaça estoura junto com o arremesso, não antes")
	k.stealth_time = 0.0
	if is_instance_valid(e) and not e.dead:
		e.take_hit(99999.0, {})
	await frames(2)


func _paladin_run() -> void:
	SaveManager.data["selected_hero"] = "paladin"
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.save_game()
	var d: Node = await _make_dungeon()
	check(d.hero is HeroPaladin, "Dungeon instancia 4º herói Aldric (HeroPaladin)")
	var pal: HeroPaladin = d.hero as HeroPaladin
	var start_w: WeaponData = RunData.get_active_weapon()
	check(start_w != null and start_w.weapon_name == "Maça Sagrada" and RunData.max_hp >= 130, "Aldric inicia com Maça Sagrada e bônus de HP de Paladino")
	_pick_choice(d, 0) # Investida de Escudo II

	var e1: Enemy = d.spawn_enemy("common", pal.global_position + Vector2(68, 0))
	await frames(6)
	pal._try_active() # Julgamento
	check(pal.get_shield_hp() > 0.0, "Julgamento concede Escudo de Absorção em HeroPaladin")
	var hp_before: float = RunData.hp
	var sh_before: float = pal.get_shield_hp()
	var ult_before: float = RunData.ultimate_charge
	pal._iframes = 0.0
	pal.state = HeroBase.HeroState.IDLE
	pal.take_damage(10, e1)
	check(pal.get_shield_hp() < sh_before and RunData.hp >= hp_before - 0.1, "Escudo de Absorção retém golpe integralmente sem perder HP")
	check(RunData.ultimate_charge > ult_before, "Aura Retributiva carrega Ultimate ao receber impacto")

	pal._try_dash()
	check(pal.dash_cd > 0.0, "Investida de Escudo executa e entra em recarga")
	await frames(14)

	RunData.ultimate_charge = 100.0
	pal._try_ultimate()
	check(pal.is_ultimate_active() and pal.is_invulnerable(), "Santuário Inviolável deixa Aldric invulnerável durante a ultimate")
	for _u in range(18):
		await get_tree().physics_frame

	var relics_before: int = SaveManager.get_value("relics")
	d.start_challenge_event(5, 30.0)
	check(d.challenge_active, "Portal de Desafio inicia onda elite na dungeon")
	var killed_ch: int = 0
	for en in get_tree().get_nodes_in_group("enemy"):
		if killed_ch >= 5:
			break
		if is_instance_valid(en) and en is Enemy and not en.dead:
			en.take_hit(9999.0, {"crit": true})
			killed_ch += 1
	await frames(4)
	check(not d.challenge_active and SaveManager.get_value("relics") >= relics_before + 1, "Portal de Desafio recompensa +1 Relíquia ao vencer onda elite")
	if d._choice_mode != "":
		_pick_choice(d, 0)

	var offers_p: Array = LevelUpSystem.generate_offers()
	var has_hammer := false
	for off in offers_p:
		if String(off.get("kind", "")) == "weapon" and "Martelo" in String(off.get("title", "")):
			has_hammer = true
	check(has_hammer, "LevelUpSystem oferece Martelo da Aurora para Aldric")
	check(AudioManager.has_method("set_boss_enraged"), "AudioManager possui set_boss_enraged para fase de fúria do chefe")

	get_tree().paused = false
	d.queue_free()
	await frames(5)

	var expected_biomes := ["Cripta Sombria", "Salão das Colunas Gélidas", "Catacumbas da Peste"]
	var biomes_ok := true
	for bp in range(3):
		var db: Node = load("res://scenes/dungeon/dungeon.tscn").instantiate()
		db.arena_preset = bp
		add_child(db)
		await frames(2)
		if String(db.biome_name) != expected_biomes[bp]:
			biomes_ok = false
		get_tree().paused = false
		db.queue_free()
		await frames(3)
	check(biomes_ok, "Dungeon constrói 3 biomas visuais distintos por preset")
	SaveManager.data["selected_hero"] = "azlan"


func _wave11_systems_run() -> void:
	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.add_relic(1)
	SaveManager.unlock_glyph("vanguard")
	SaveManager.equip_glyph("vanguard")
	var d: Node = await _make_dungeon()
	_pick_choice(d, 0)
	check(RunData.active_glyph == "vanguard" and RunData.biome_name == d.biome_name, "Dungeon sincroniza Glifo ativo e Bioma em RunData")
	check(d.hero.get_shield_hp() >= 18.0, "Glifo da Vanguarda concede Escudo de Absorção inicial")

	# 3 slots cheios: Reforja e Transferência de Infusão
	RunData.equip_weapon(load(RunData.WEAPON_AXE), 1)
	RunData.equip_weapon(load(RunData.WEAPON_SPEAR), 2)
	RunData.apply_infusion(0, "fire")
	var chest_full: Array = LevelUpSystem.generate_chest_offers()
	var has_reforge := false
	for off in chest_full:
		if String(off.get("kind", "")) == "weapon_reforge":
			has_reforge = true
	check(RunData.first_empty_slot() < 0 and has_reforge, "Baú com 3 slots cheios oferece Reforja (+12% dano)")
	var dmg_mult_before: float = RunData.get_attr_damage_mult()
	RunData.reforge_weapon_slot(0)
	check(RunData.get_attr_damage_mult() > dmg_mult_before, "Reforja de slot eleva multiplicador de dano")
	var swapped: bool = RunData.transfer_infusion(0, 1)
	check(swapped and RunData.get_infusion(0).is_empty() and String(RunData.get_infusion(1).get("element", "")) == "fire", "Transferência move infusão elemental entre slots equipados")

	# Novos arquétipos GDD §3.1 + Glifo do Ceifador
	var nec: Enemy = d.spawn_enemy("summoner", d.hero.global_position + Vector2(240, 0))
	var bom: Enemy = d.spawn_enemy("bomber", d.hero.global_position + Vector2(180, 120))
	var vic: Enemy = d.spawn_enemy("common", d.hero.global_position + Vector2(205, 120))
	await frames(2)
	check(nec.is_summoner and bom.is_bomber, "Necromante (summoner) e Esporo Explosivo (bomber) instanciam corretamente")

	RunData.active_glyph = "reaper"
	RunData.hp = maxf(1.0, float(RunData.max_hp) - 12.0)
	var hp_low: float = RunData.hp
	var ult_low: float = RunData.ultimate_charge
	var vic_hp0: float = vic.hp
	bom.take_hit(9999.0, {"crit": true})
	await frames(2)
	check(vic.hp < vic_hp0, "Detonação do Esporo Explosivo fere inimigos próximos sem recursão")
	check(RunData.hp > hp_low and RunData.ultimate_charge > ult_low, "Glifo do Ceifador cura HP e recarrega Ultimate ao abater")

	SaveManager.data["unlocked_glyphs"] = []
	SaveManager.data["active_glyph"] = ""
	SaveManager.data["relics"] = 0
	SaveManager.save_game()
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _cleric_run() -> void:
	SaveManager.data["selected_hero"] = "cleric"
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.save_game()
	var d: Node = await _make_dungeon()
	check(d.hero is HeroCleric, "Dungeon instancia 5º herói Elara (HeroCleric)")
	var cl: HeroCleric = d.hero as HeroCleric
	var start_w: WeaponData = RunData.get_active_weapon()
	check(start_w != null and start_w.weapon_name == "Chama Sagrada", "Elara inicia equipada com Chama Sagrada")
	_pick_choice(d, 0) # Passo Etéreo II

	d.spawn_enemy("common", cl.global_position + Vector2(110, 0))
	await frames(4)
	cl.aim_locked = true
	cl.facing_angle = 0.0
	RunData.hp = maxf(1.0, float(RunData.max_hp) - 20.0)
	var hp0: float = RunData.hp
	cl._try_active() # Chama Guia
	check(cl.is_conduit_charged() and RunData.hp > hp0 and RunData.ultimate_charge > 0.0, "Chama Guia cura Elara, carrega Conduíte Divino e gera carga da Ultimate")

	for _s in range(18):
		await get_tree().physics_frame
	cl._try_dash()
	check(cl.dash_cd > 0.0, "Passo Etéreo executa e entra em recarga")
	await frames(14)

	RunData.ultimate_charge = 100.0
	cl._try_ultimate()
	check(cl.is_ultimate_active(), "Intervenção Divina (Ultimate de Elara) ativa")
	for _u in range(12):
		await get_tree().physics_frame

	var offers_c: Array = LevelUpSystem.generate_offers()
	var has_bolt := false
	for off in offers_c:
		if String(off.get("kind", "")) == "weapon" and "Raio Guiado" in String(off.get("title", "")):
			has_bolt = true
	check(has_bolt, "LevelUpSystem oferece Raio Guiado para Elara")

	SaveManager.data["selected_hero"] = "azlan"
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _wave13_endless_and_achievements_run() -> void:
	check(RunData.HERO_META.size() == 5 and String(RunData.get_hero_meta("cleric").get("name", "")) == "Elara", "RunData.HERO_META centraliza metadados dos 5 heróis")
	check(ResourceLoader.exists("res://assets/sprites/game2d/enemies/zombie_summoner_walk.png") and ResourceLoader.exists("res://assets/sprites/game2d/enemies/zombie_bomber_attack.png"), "Spritesheets 4-quadros de Necromante e Esporo Explosivo existem")

	SaveManager.data["selected_hero"] = "paladin"
	SaveManager.data["preferred_mode"] = "endless"
	SaveManager.data["achievements"] = []
	SaveManager.save_game()
	var d: Node = await _make_dungeon()
	_pick_choice(d, 0)

	var en: Enemy = d.spawn_enemy("common", d.hero.global_position + Vector2(68, 0))
	await frames(4)
	d.hero.aim_locked = true
	d.hero.facing_angle = 0.0
	var hits_before: int = RunData.active_skill_hits
	d.hero._try_active()
	check(RunData.active_skill_hits > hits_before, "Habilidade Ativa de HeroPaladin contabiliza active_skill_hits para contratos")

	d._spawn_boss("boss")
	await frames(2)
	check(is_instance_valid(d._boss), "Modo Infinito invoca primeiro chefe normalmente")
	d._boss.take_hit(99999.0, {"crit": true})
	await frames(4)
	check(not d._ending and d.boss_index == 1 and d.boss_time > RunData.run_time, "Modo Infinito não encerra ao derrotar chefe e agenda próximo ciclo")
	if d._choice_mode != "":
		_pick_choice(d, 0)

	var new_a: Array = SaveManager.evaluate_achievements({
		"kills": 15, "bosses_killed": 1, "fusions_count": 0, "victory": true, "mode": "endless", "time": 320.0,
	})
	check(("Primeira Vitória" in new_a) and ("Sobrevivente do Abismo" in new_a), "SaveManager avalia e desbloqueia Conquistas permanentes")

	SaveManager.data["achievements"] = []
	SaveManager.data["heroes_played"] = []
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.save_game()
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _wave14_biomes_and_killstreak_run() -> void:
	var b0: Dictionary = DungeonBiomes.get_def(0)
	var b1: Dictionary = DungeonBiomes.get_def(1)
	var b2: Dictionary = DungeonBiomes.get_def(2)
	check(String(b0["shrine_id"]) == "flame" and String(b1["shrine_id"]) == "frost" and String(b2["shrine_id"]) == "plague", "DungeonBiomes define 3 santuários e identidades distintas")

	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.data["preferred_mode"] = "short"
	SaveManager.data["preferred_biome"] = 1
	SaveManager.save_game()
	var d_base: Node = await _make_dungeon()
	_pick_choice(d_base, 0)
	check(d_base.arena_preset == 0 and d_base.biome_name == "Cripta Sombria" and d_base._biome_shrine != null, "Entrada padrão consolida no bioma base Cripta Sombria com Santuário")
	get_tree().paused = false
	d_base.queue_free()
	await frames(5)

	var d: Node = load("res://scenes/dungeon/dungeon.tscn").instantiate()
	d.arena_preset = 1
	add_child(d)
	await frames(3)
	_pick_choice(d, 0)
	check(d.arena_preset == 1 and d.biome_name == "Salão das Colunas Gélidas" and d._biome_shrine != null, "DungeonBiomes preset 1 constrói Salão das Colunas Gélidas e Santuário Glacial")

	d._on_biome_shrine(d.hero)
	check(RunData.shrine_buff_id == "frost" and RunData.shrine_buff_time > 0.0 and RunData.get_attack_speed_mult() > 1.2, "Santuário Glacial concede +25% velocidade de ataque")

	var hz1: bool = DungeonBiomes.spawn_biome_hazard(1, d.world, d.hero, d._inner, d)
	var hz2: bool = DungeonBiomes.spawn_biome_hazard(2, d.world, d.hero, d._inner, d)
	check(hz1 and hz2, "DungeonBiomes dispara perigos ambientais específicos de Gelo e Peste")

	var hit_mile := 0
	for _k in range(10):
		hit_mile = RunData.register_killstreak_kill()
	check(RunData.killstreak == 10 and RunData.best_killstreak == 10 and hit_mile == 10, "Sequência de Abates alcança marco ×10 e atualiza best_killstreak")
	check(RunData.get_move_speed_mult() > 1.05, "Sequência de Abates concede bônus de velocidade sem quebrar recuo -35%")

	RunData.activate_shrine_buff("flame", 30.0)
	check(RunData.get_shrine_damage_mult() > 1.15, "Bênção da Chama amplia multiplicador de dano em Combat")

	SaveManager.data["preferred_biome"] = -1
	SaveManager.save_game()
	get_tree().paused = false
	d.queue_free()
	await frames(5)


func _wave15_difficulty_compendium_accessibility() -> void:
	var dn: Dictionary = RunData.DIFFICULTY_DEFS["normal"]
	var dv: Dictionary = RunData.DIFFICULTY_DEFS["veteran"]
	var dnm: Dictionary = RunData.DIFFICULTY_DEFS["nightmare"]
	check(
		float(dn["hp_mult"]) < float(dv["hp_mult"]) and float(dv["hp_mult"]) < float(dnm["hp_mult"]) and float(dnm["reward_mult"]) >= 1.5,
		"RunData.DIFFICULTY_DEFS define escalonamento Padrão < Veterano < Pesadelo"
	)

	RunData.reset()
	RunData.gold = 100
	RunData.kills = 20
	RunData.difficulty = "normal"
	var res_norm: Dictionary = RunData.build_result(true, false)
	RunData.difficulty = "nightmare"
	var res_nm: Dictionary = RunData.build_result(true, false)
	check(int(res_norm["gold"]) == 100 and int(res_nm["gold"]) == 150, "Dificuldade Pesadelo aplica +50% em build_result")

	SaveManager.set_setting("high_contrast", true)
	check(bool(SaveManager.get_setting("high_contrast")), "SaveManager persiste Modo Alto Contraste")
	var tele: Telegraph = Telegraph.spawn_circle(self, Vector2(120, 120), 60.0, 0.15)
	var hz: HazardZone = HazardZone.spawn(self, Vector2(120, 120), 50.0, 0.15, 4.0, 0.5, Color(1.0, 0.2, 0.2), true)
	await frames(2)
	check(is_instance_valid(tele) and is_instance_valid(hz), "Telegraph e HazardZone renderizam sem erro no Modo Alto Contraste")
	if is_instance_valid(tele):
		tele.queue_free()
	if is_instance_valid(hz):
		hz.queue_free()
	SaveManager.set_setting("high_contrast", false)

	SaveManager.data["achievements"] = []
	var ach_titles: Array = SaveManager.evaluate_achievements({
		"kills": 30, "bosses_killed": 1, "fusions_count": 0,
		"victory": true, "mode": "short", "difficulty": "nightmare", "best_killstreak": 25, "time": 210.0,
	})
	check(("Frenesi Imparável" in ach_titles) and ("Lenda da Harpa" in ach_titles), "Conquistas #9 (Frenesi Imparável) e #10 (Lenda da Harpa) desbloqueiam")

	SaveManager.data["tavern_level"] = 5
	var tav: Node = load("res://scenes/tavern/tavern.tscn").instantiate()
	add_child(tav)
	await frames(10)
	tav._chronicle_tab = "compendium"
	tav._open_station_panel(tav.hero, "chronicle")
	await frames(2)
	check(tav._panel_box.get_child_count() >= 3, "TavernPanels renderiza 5ª aba Compêndio na Crônica da Harpa")
	tav._open_station_panel(tav.hero, "door")
	await frames(2)
	var has_diff_btn := false
	for ch in tav._panel_box.get_children():
		if ch is Button and String((ch as Button).text).begins_with("Dificuldade:"):
			has_diff_btn = true
			break
	check(has_diff_btn, "TavernPanels exibe seletor cíclico de Dificuldade na porta da Dungeon")
	tav._close_station_panel()
	tav.queue_free()
	await frames(4)
	SaveManager.data["tavern_level"] = 1

	SaveManager.data["achievements"] = []
	SaveManager.data["difficulty"] = "normal"
	SaveManager.data["best_killstreak"] = 0
	SaveManager.save_game()


func _azlan_polish_checks() -> void:
	SaveManager.data["selected_hero"] = "azlan"
	RunData.setup_tavern_practice()
	var bal: Dictionary = AzlanBalance.reload()
	var spd: float = AzlanBalance.get_f("movement", "move_speed", 0.0)
	check(not bal.is_empty() and spd > 100.0 and spd < 200.0, "AzlanBalance carrega data/azlan_balance.json com ritmo cadenciado (spd=%.1f)" % [spd])

	var prev_dex: int = int(RunData.attributes.get("DEX", 0))
	RunData.attributes["DEX"] = 0
	var atk_lv1: float = RunData.get_attack_speed_mult()
	RunData.attributes["DEX"] = 16
	var atk_hi: float = RunData.get_attack_speed_mult()
	RunData.attributes["DEX"] = prev_dex
	check(atk_hi >= atk_lv1 * 1.45, "Escala DES acelera o ritmo ate nivel Hades (lv1=%.2fx -> DES16=%.2fx)" % [atk_lv1, atk_hi])

	var overlay := BalanceOverlay.new()
	add_child(overlay)
	await frames(2)
	var v0: bool = overlay.visible
	overlay.toggle_overlay()
	var v1: bool = overlay.visible
	overlay.queue_free()
	await frames(2)
	check(not v0 and v1, "BalanceOverlay [F8] instancia e alterna visibilidade sem erros")

	var sfx_names: Array[String] = [
		"sword_swing_1", "axe_swing_1", "spear_thrust_1", "claw_swipe_1",
		"hit_1", "hit_heavy_1", "ground_slam", "step_1",
	]
	var sfx_ok: bool = true
	for sn in sfx_names:
		if AudioManager._get_stream(sn) == null:
			sfx_ok = false
	AudioManager.play_variant("sword_swing", 3, 0.5)
	check(sfx_ok, "SFX 44.1 kHz em camadas (swings, hits, ground_slam, steps) carregam no AudioManager")

	var anc_ok: bool = false
	var f_anc := FileAccess.open("res://assets/sprites/game2d/azlan/anim_anchors.json", FileAccess.READ)
	if f_anc != null:
		var parsed: Variant = JSON.parse_string(f_anc.get_as_text())
		f_anc.close()
		if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("spear/attack_side.png"):
			var entry: Dictionary = (parsed as Dictionary)["spear/attack_side.png"]
			var frs: Array = entry.get("frames", [])
			anc_ok = int(entry.get("cols", 0)) == 4 and frs.size() == 4 and (frs[2] as Dictionary).has("tip")
	check(anc_ok, "anim_anchors.json atualizado para spear/attack_side.png com 4 colunas e ponta registrada")

	var lance: BladeTrailFX = BladeTrailFX.spawn_lance(self, Vector2.ZERO, 0.0, 160.0, 20.0, Color.WHITE, "fire", 0.16, true)
	var lance_ok: bool = lance != null and lance.get_child_count() == 2
	if lance != null:
		lance.queue_free()
	await frames(1)
	check(lance_ok, "BladeTrailFX.spawn_lance cria feixe simetrico 2D com shader elemental")

	var portrait_raged: Texture2D = load("res://assets/ui/azlan_portrait_raged.png")
	var aura_shader: Shader = load("res://assets/shaders/beast_rage_aura.gdshader")
	var az: HeroAzlan = HeroAzlan.new()
	az.combat_enabled = false
	add_child(az)
	await frames(2)
	RunData.ultimate_charge = 100.0
	az._try_ultimate()
	await frames(8)
	var aura_ctx: Dictionary = az.get_beast_aura()
	var back_aura: Sprite2D = aura_ctx.get("back_aura")
	var back_mat: ShaderMaterial = aura_ctx.get("back_mat")
	var out_w: float = float(az._rig.entity_material.get_shader_parameter("outline_width"))
	var aura_ok: bool = (
		portrait_raged != null
		and aura_shader != null
		and az.is_ultimate_active()
		and back_aura != null
		and back_aura.visible
		and back_mat != null
		and float(back_mat.get_shader_parameter("intensity")) > 0.2
		and is_zero_approx(out_w)
	)
	az._end_ultimate()
	az.queue_free()
	RunData.ultimate_charge = 0.0
	await frames(2)
	check(aura_ok, "Forma Bestial do Azlan usa fumaça quente AzlanVFX sem contorno vermelho sólido (outline_width=0)")


func _balance_telemetry_check() -> void:
	SaveManager.data["selected_hero"] = "azlan"
	RunData.setup_tavern_practice()
	var paths: Array = [
		RunData.WEAPON_SWORD, RunData.WEAPON_AXE, RunData.WEAPON_SPEAR,
		RunData.WEAPON_STAFF, RunData.WEAPON_TOME, RunData.WEAPON_ORB,
		RunData.WEAPON_DAGGER, RunData.WEAPON_KNIVES, RunData.WEAPON_CROSSBOW,
		RunData.WEAPON_MACE, RunData.WEAPON_HAMMER, RunData.WEAPON_BASTION_SPEAR,
		RunData.WEAPON_SACRED_FLAME, RunData.WEAPON_GUIDING_BOLT, RunData.WEAPON_RADIANT_MACE,
		RunData.SPELL_FLAME_DART, RunData.SPELL_ARCANE_MISSILE, RunData.SPELL_CHROMATIC_ORB,
		RunData.SPELL_GLACIAL_RAY, RunData.SPELL_EMBER_CONE, RunData.SPELL_ARCANE_BONFIRE,
		RunData.SPELL_GALVANIC_TOUCH, RunData.SPELL_CHILL_TOUCH,
	]
	var dps_ok := true
	for wp in paths:
		var w: WeaponData = load(wp)
		if w == null or w.combo_moves.is_empty():
			dps_ok = false
			continue
		var total_dmg: float = 0.0
		var total_dur: float = 0.0
		for mv in w.combo_moves:
			total_dmg += w.base_damage * float(mv.damage_multiplier)
			total_dur += maxf(0.05, float(mv.duration))
		var dps: float = total_dmg / maxf(0.1, total_dur)
		var ttk_common: float = 24.0 / maxf(1.0, dps)
		var ttk_boss: float = 2200.0 / maxf(1.0, dps * 2.1)
		print("  info Balance %-14s | DPS base: %5.1f | TTK Zumbi: %.2fs | TTK Boss(mid): %4.1fs" % [w.weapon_name, dps, ttk_common, ttk_boss])
		if dps < 18.0 or dps > 120.0:
			dps_ok = false
	check(dps_ok, "Telemetria de balanceamento confirma DPS e TTK saudáveis nas 15 armas (5/5 Heróis GDD)")


# Linguagem visual única dos VFX (docs/GUIA_VFX_2D.md §2.2). Varre TODA a pasta, não
# só os efeitos de Edwin: é a catraca que impede o "recorte / colagem de revista" de voltar.
func _vfx_identity_checks() -> void:
	const MIN_SEMI_PCT: float = 50.0
	const MIN_COLORS: int = 300
	const MIN_FRAMES: int = 16
	const HARD_VRAM_MB: float = 28.0

	var dir: DirAccess = DirAccess.open("res://assets/vfx/pixelfx")
	var offenders: Array[String] = []
	var checked: int = 0
	if dir == null:
		check(false, "Pasta de VFX acessível para auditoria de identidade visual")
		return

	for file in dir.get_files():
		if not file.ends_with(".png"):
			continue
		var fx_name: String = file.get_basename()
		var tex: Texture2D = load("res://assets/vfx/pixelfx/" + file)
		if tex == null:
			continue
		var img: Image = tex.get_image()
		if img == null:
			continue
		checked += 1

		var cols: Dictionary = {}
		var semi: int = 0
		var opaque: int = 0
		# Passo adaptativo: as folhas da biblioteca chegam a 1800x1440, e varrer tudo
		# em GDScript levaria minutos. ~16 mil amostras por folha já estabilizam as
		# três métricas (medido contra a varredura completa do audit_vfx_identity.py).
		var step: int = maxi(1, int(sqrt(float(img.get_width() * img.get_height()) / 16000.0)))
		for y in range(0, img.get_height(), step):
			for x in range(0, img.get_width(), step):
				var c: Color = img.get_pixel(x, y)
				if c.a <= 0.0:
					continue
				opaque += 1
				if c.a < 1.0:
					semi += 1
				cols[(int(c.r * 255) << 16) | (int(c.g * 255) << 8) | int(c.b * 255)] = true

		var semi_pct: float = (float(semi) / float(maxi(opaque, 1))) * 100.0
		var vram_mb: float = float(img.get_width()) * float(img.get_height()) * 4.0 / 1048576.0
		var frames: int = 0
		var jpath: String = "res://assets/vfx/pixelfx/" + fx_name + ".json"
		if FileAccess.file_exists(jpath):
			var jf: FileAccess = FileAccess.open(jpath, FileAccess.READ)
			if jf != null:
				var parsed: Variant = JSON.parse_string(jf.get_as_text())
				jf.close()
				if typeof(parsed) == TYPE_DICTIONARY:
					frames = int((parsed as Dictionary).get("meta", {}).get("pixelfx", {}).get("frames", 0))

		var problems: Array[String] = []
		if semi_pct < MIN_SEMI_PCT:
			problems.append("borda dura %.0f%%" % semi_pct)
		if cols.size() < MIN_COLORS:
			problems.append("paleta chapada %d cores" % cols.size())
		if frames > 0 and frames < MIN_FRAMES:
			problems.append("%d quadros" % frames)
		if vram_mb > HARD_VRAM_MB:
			problems.append("%.1f MB" % vram_mb)
		if not problems.is_empty():
			offenders.append("%s (%s)" % [fx_name, ", ".join(problems)])

	check(offenders.is_empty(),
		"Todos os %d VFX seguem a linguagem visual única (GUIA_VFX_2D §2.2)%s"
		% [checked, "" if offenders.is_empty() else " — FORA: " + ", ".join(offenders)])


func _edwin_assets_vfx_checks() -> void:
	var tex_h: Texture2D = load("res://assets/sprites/game2d/edwin.png")
	var tex_d: Texture2D = load("res://assets/sprites/game2d/edwin_dwarf.png")
	check(tex_h != null and tex_d != null, "Sprites base de Edwin (Humano e Anão) carregam")

	var rig := CharacterRig2D.new()
	add_child(rig)
	rig.setup(EdwinAnimData.build_anim_profile(false))
	EdwinAnimData.populate_rig(rig, tex_h, tex_d)
	var anims_ok: bool = rig.has_anchors()
	for dir in ["down", "up", "side"]:
		if not rig.sprite.sprite_frames.has_animation("idle_" + dir) or rig.sprite.sprite_frames.get_frame_count("idle_" + dir) != 4:
			anims_ok = false
		if not rig.sprite.sprite_frames.has_animation("walk_" + dir) or rig.sprite.sprite_frames.get_frame_count("walk_" + dir) != (4 if dir == "up" else 6):
			anims_ok = false
		if not rig.sprite.sprite_frames.has_animation("dwarf_walk_" + dir) or rig.sprite.sprite_frames.get_frame_count("dwarf_walk_" + dir) != 4:
			anims_ok = false
		for atk_fam in ["attack_", "cast_jab_", "cast_sweep_", "cast_slam_", "cast_palm_", "cast_claw_", "cast_throw_", "cast_channel_"]:
			if not rig.sprite.sprite_frames.has_animation(atk_fam + dir) or rig.sprite.sprite_frames.get_frame_count(atk_fam + dir) != 6:
				anims_ok = false
		var exp_dwarf_atk: int = 4 if dir == "up" else 5
		if not rig.sprite.sprite_frames.has_animation("dwarf_attack_" + dir) or rig.sprite.sprite_frames.get_frame_count("dwarf_attack_" + dir) != exp_dwarf_atk:
			anims_ok = false
	var tip_ok: bool = rig.get_weapon_tip_local("attack_side", EdwinAnimData.get_impact_frame("attack_side")) != Vector2.ZERO
	rig.queue_free()
	check(anims_ok and tip_ok, "EdwinAnimData registra 48 animações (idle 4q, walk 4-6q, 8 famílias humanas 6q / Anão 4-5q) e anim_anchors.json")

	var tav_paths: Array[String] = [
		"res://assets/sprites/game2d/tavern/npc_borin.png",
		"res://assets/sprites/game2d/tavern/npc_garrett.png",
		"res://assets/sprites/game2d/tavern/npc_orfeo.png",
		"res://assets/sprites/game2d/tavern/prop_contract_board.png",
		"res://assets/sprites/game2d/tavern/prop_renovation_desk.png",
		"res://assets/sprites/game2d/tavern/prop_trophy_boss.png",
	]
	var tav_tex_ok := true
	for tp in tav_paths:
		if load(tp) == null:
			tav_tex_ok = false
	check(tav_tex_ok, "Sprites pixel art HD-2D da Taverna (NPCs, mural, bancada e troféus) carregam")

	var ui_paths: Array[String] = [
		"res://assets/ui/edwin_portrait.png",
		"res://assets/ui/edwin_portrait_dwarf.png",
		"res://assets/ui/icons/icon_blink.png",
		"res://assets/ui/icons/icon_mana_flow.png",
		"res://assets/ui/icons/icon_shockwave.png",
		"res://assets/ui/icons/icon_wild_surge.png",
		"res://assets/sprites/game2d/spell_flame_dart.png",
		"res://assets/sprites/game2d/spell_arcane_missile.png",
		"res://assets/sprites/game2d/spell_galvanic_touch.png",
		"res://assets/sprites/game2d/spell_glacial_ray.png",
		"res://assets/sprites/game2d/spell_chromatic_orb.png",
		"res://assets/sprites/game2d/spell_ember_cone.png",
		"res://assets/sprites/game2d/spell_arcane_bonfire.png",
		"res://assets/sprites/game2d/spell_chill_touch.png",
	]
	var ui_ok := true
	for p in ui_paths:
		if load(p) == null:
			ui_ok = false
	check(ui_ok, "Retratos (Normal/Anão), 4 ícones de kit e 8 ícones de magias de Edwin carregam")

	var fx_host := Node2D.new()
	add_child(fx_host)
	var pfx_names: Array[String] = [
		"wild-cast-orb", "arcane-shockwave", "arcane-grease", "wild-arcane-circle",
		"arcane-bonfire", "glacial-spike-ray", "polymorph-poof", "arcane-blink-burst",
		"prismatic-spray-beam", "galvanic-chain", "wild-ignition", "chill-touch-impact",
		"chromatic-orb", "arcane-missile-bolt",
	]
	var pfx_ok := true
	for fn in pfx_names:
		var spr: AnimatedSprite2D = PixelFX.spawn(fx_host, fn, Vector2.ZERO)
		if spr == null:
			pfx_ok = false
	EdwinVFX.spawn_blink(fx_host, Vector2.ZERO, Vector2(96, 0), true)
	EdwinVFX.spawn_shockwave(fx_host, Vector2.ZERO, 165.0, true)
	for sp in ["flame_dart", "arcane_missile", "chromatic_orb", "glacial_ray", "ember_cone", "arcane_bonfire", "galvanic_touch", "chill_touch"]:
		EdwinVFX.spawn_spell_fx(fx_host, sp, Vector2.ZERO, 0.0, Vector2(110, 0), true)
	for out_id in ["meteor_swarm", "prismatic_spray", "spontaneous_ignition", "grease_and_missiles", "polymorph_dwarf"]:
		EdwinVFX.spawn_wild_surge(fx_host, out_id, Vector2.ZERO, 0.0, {"duration": 0.2})
	var mat_ok: bool = EdwinVFX.make_mirror_material() != null
	var cast_sh_mat: ShaderMaterial = EnvUtil.make_cast_shadow_material()
	# Regressão: Toque Galvânico (Choking/Shocking Grasp) não pode usar VFX de corte (slash/strike)
	var galv_no_slash := true
	var galv_all_spawned := true
	for gi in range(3):
		var ghost := Node2D.new()
		add_child(ghost)
		EdwinVFX.spawn_spell_fx(ghost, "galvanic_touch", Vector2.ZERO, 0.0, Vector2(96, 0), false, gi)
		var anim_cnt: int = 0
		for gch in ghost.get_children():
			if gch is AnimatedSprite2D:
				anim_cnt += 1
				var gsf: SpriteFrames = (gch as AnimatedSprite2D).sprite_frames
				if gsf != null and gsf.has_animation("default") and gsf.get_frame_count("default") > 0:
					var ftex: Texture2D = gsf.get_frame_texture("default", 0)
					var rpath: String = ""
					if ftex is AtlasTexture and (ftex as AtlasTexture).atlas != null:
						rpath = (ftex as AtlasTexture).atlas.resource_path
					elif ftex != null:
						rpath = ftex.resource_path
					if "galvanic-slash" in rpath or "galvanic-strike" in rpath:
						galv_no_slash = false
		if anim_cnt == 0:
			galv_all_spawned = false
		ghost.queue_free()
	var sweep_torso_sq: float = HeroProjectile._seg_to_seg_dist_sq(Vector2(0, -24), Vector2(100, -24), Vector2(50, -4), Vector2(50, -48))
	var sweep_foot_sq: float = HeroProjectile._seg_to_seg_dist_sq(Vector2(0, 0), Vector2(100, 0), Vector2(50, -4), Vector2(50, -48))
	var sweep_ok: bool = is_zero_approx(sweep_torso_sq) and sweep_foot_sq <= 16.5
	check(galv_no_slash and galv_all_spawned and sweep_ok and cast_sh_mat != null,
		"Toque Galvânico sem slash/strike, varredura anti-tunneling 2.5D OK e shader hd2d_cast_shadow ativo")
	EdwinVFX.spawn_mana_mote(fx_host, Vector2.ZERO, 3, 4)
	EdwinVFX.spawn_flow_ready(fx_host, Vector2.ZERO)
	EdwinVFX.spawn_hand_focus(fx_host, Vector2(20, -40), EdwinVFX.COL_WILD_VIOLET, 1.0)
	EdwinVFX.spawn_dwarf_step(fx_host, Vector2.ZERO, Vector2.RIGHT)
	await frames(2)
	fx_host.queue_free()
	await frames(2)
	check(pfx_ok and mat_ok, "14 PixelFX de Edwin, EdwinVFX (8 magias + 5 surtos) e shaders carregam sem erro")

	# Aura de Magia Selvagem (arcane_wild_aura.gdshader) atada aos Acúmulos de Mana
	var aura_host := Node2D.new()
	add_child(aura_host)
	var aura_rig := CharacterRig2D.new()
	aura_host.add_child(aura_rig)
	aura_rig.setup(EdwinAnimData.build_anim_profile(false))
	EdwinAnimData.populate_rig(aura_rig, tex_h, tex_d)
	var aura: Dictionary = EdwinVFX.create_wild_aura(aura_rig.body_pivot, false)
	var aura_built: bool = not aura.is_empty() and aura.has("back_mat") and aura.has("motes")
	EdwinVFX.update_wild_aura(aura, 0.5, 0.0, false, 0.0, Vector2.ZERO)
	var aura_off: bool = float(aura.get("intensity", 1.0)) <= 0.01
	for _i in range(12):
		EdwinVFX.update_wild_aura(aura, 0.1, 1.0, true, 0.0, Vector2(120, 0))
	var aura_on: bool = float(aura.get("intensity", 0.0)) > 0.6 and (aura["motes"] as CPUParticles2D).emitting
	EdwinVFX.pulse_wild_aura(aura, 1.5)
	var pulse_ok: bool = float(aura.get("surge_boost", 0.0)) > 1.0
	for _i in range(12):
		EdwinVFX.update_wild_aura(aura, 0.1, 1.0, true, 1.0, Vector2.ZERO)
	var chaos_ok: bool = float(aura.get("chaos", 0.0)) > 0.6
	var trail_n: int = EdwinVFX.spawn_blink_trail(aura_rig, aura_host, Vector2.ZERO, Vector2(220, 0), true)
	aura_host.queue_free()
	await frames(2)
	check(aura_built and aura_off and aura_on and pulse_ok and chaos_ok and trail_n >= 2,
		"Aura de Magia Selvagem reage a Acúmulos/Surto e Blink deixa rastro de %d ghosts" % trail_n)


func _map_redesign_checks() -> void:
	SaveManager.data["selected_hero"] = "azlan"
	SaveManager.data["preferred_mode"] = "short"
	var d: Node = await _make_dungeon()
	_pick_choice(d, 0)
	check(d.arena_preset == 0 and d._use_abyss and d.ARENA.size.x >= 4000.0 and d._walkable_rects.size() >= 10, "Cripta Sombria usa layout amplo não-retangular com setores e pontes sobre abismo")
	var has_dir_light := false
	for ch in d.get_children():
		if ch is DirectionalLight2D:
			has_dir_light = true
			break
	check(has_dir_light, "Dungeon ativa DirectionalLight2D HD-2D para iluminação e relevo de normal maps")
	check(d.is_point_blocked(Vector2(100.0, 100.0)) and not d.is_point_solid(Vector2(1472.0, 1180.0)), "Abismo bloqueia caminhada mas permite linha de visão/projéteis entre plataformas")
	var bridge_nav: Vector2 = d.get_nav_direction(Vector2(2304.0, 1536.0), Vector2(576.0, 1440.0))
	check(bridge_nav.length() > 0.5, "ArenaGridNav navega através das pontes entre Átrio Central e Platô Oeste")
	check(d._resonance_pillars.size() == 3, "Cripta Sombria cria 3 Pilares de Ressonância da Harpa")
	var rp0: Node2D = d._resonance_pillars[0]
	var gold0: int = RunData.gold
	rp0.state = "active"
	rp0.add_kill_boost()
	var boosted: bool = float(rp0.progress) >= 0.09
	rp0._complete()
	await frames(2)
	check(boosted and String(rp0.state) == "done" and RunData.gold >= gold0 + 25 and d._resonance_done == 1, "Pilar de Ressonância acelera com abate e concede Ouro/XP/Ult ao concluir")
	get_tree().paused = false
	d.queue_free()
	await frames(5)

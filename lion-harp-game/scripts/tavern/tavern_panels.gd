# scripts/tavern/tavern_panels.gd
# Painéis modais das estações da Taverna, Compêndio da Harpa e seletor de entrada.
class_name TavernPanels
extends RefCounted


static func build_station(tavern: Node, box: VBoxContainer, station: String) -> void:
	match station:
		"kitchen":
			_build_kitchen_panel(tavern, box)
		"board":
			_build_board_panel(tavern, box)
		"chronicle":
			_build_chronicle_panel(tavern, box)
		"hero_room":
			_build_hero_room_panel(tavern, box)
		"caravan":
			_build_caravan_panel(tavern, box)
		"relics":
			_build_relic_shrine_panel(tavern, box)
		"renovation":
			_build_renovation_panel(tavern, box)
		"door":
			_build_door_panel(tavern, box)
		_:
			_build_upgrade_panel(tavern, box, station)


static func _add_close_button(tavern: Node, box: VBoxContainer, label_text: String = "Fechar [Esc]", width: int = 200) -> void:
	var close := UIKit.button(label_text, 18 if width >= 200 else 17, width)
	close.pressed.connect(func(): tavern.call("_close_station_panel"))
	box.add_child(close)


static func _build_upgrade_panel(tavern: Node, box: VBoxContainer, station: String) -> void:
	var stations: Dictionary = tavern.STATIONS
	if not stations.has(station):
		_add_close_button(tavern, box)
		return
	var def: Dictionary = stations[station]
	var level: int = SaveManager.get_value(station + "_level")
	box.add_child(UIKit.label(def["title"], 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var d := UIKit.label(def["desc"], 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(480, 0)
	box.add_child(d)
	box.add_child(UIKit.label("Nível atual: %d / %d" % [level, SaveManager.MAX_UPGRADE_LEVEL], 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var total: int = level * (10 if station == "forge" else 15)
	box.add_child(UIKit.label(String(def["effect"]) % total, 17, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var cost: Dictionary = SaveManager.get_upgrade_cost(station)
	var bal_row := HBoxContainer.new()
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.add_theme_constant_override("separation", 8)
	bal_row.add_child(UIKit.stat_chip("gold", "Ouro: %d" % SaveManager.get_value("gold"), UIKit.C_GOLD, 14))
	bal_row.add_child(UIKit.stat_chip("shield", "Sucata: %d" % SaveManager.get_value("scrap"), UIKit.C_TEXT, 14))
	bal_row.add_child(UIKit.stat_chip("star", "XP: %d" % SaveManager.get_value("xp"), Color(0.55, 0.88, 1.0), 14))
	box.add_child(bal_row)
	var buy := UIKit.button("", 20, 320)
	if cost.is_empty():
		buy.text = "Nível máximo alcançado"
		buy.disabled = true
	else:
		var parts := PackedStringArray()
		var names: Dictionary = {"gold": "Ouro", "scrap": "Sucata", "xp": "XP"}
		for k in cost.keys():
			parts.append("%d %s" % [int(cost[k]), names.get(k, k)])
		buy.text = "Melhorar (%s)" % ", ".join(parts)
		buy.disabled = not SaveManager.can_afford(cost)
		if buy.disabled:
			box.add_child(UIKit.label("Recursos insuficientes — volte da dungeon com mais espólio.", 15, UIKit.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	buy.pressed.connect(func(): tavern.call("_on_buy"))
	box.add_child(buy)
	_add_close_button(tavern, box)
	if not buy.disabled:
		UIKit.safe_focus(buy)


static func _build_kitchen_panel(tavern: Node, box: VBoxContainer) -> void:
	var meals: Dictionary = tavern.MEALS
	box.add_child(UIKit.label("Cozinha do Taverneiro", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var gold_now: int = SaveManager.get_value("gold")
	var k_head := HBoxContainer.new()
	k_head.alignment = BoxContainer.ALIGNMENT_CENTER
	k_head.add_theme_constant_override("separation", 10)
	k_head.add_child(UIKit.label("Compre uma refeição para a próxima run.", 15, UIKit.C_MUTED))
	k_head.add_child(UIKit.stat_chip("gold", "%d Ouro" % gold_now, UIKit.C_GOLD, 14))
	box.add_child(k_head)
	var active_meal: String = String(SaveManager.data.get("active_meal", ""))
	if active_meal != "" and meals.has(active_meal):
		box.add_child(UIKit.label("Refeição ativa: %s" % String(meals[active_meal]["title"]), 17, Color(0.55, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 3))
	for meal_id in ["stew", "mead", "bread"]:
		var m: Dictionary = meals[meal_id]
		var cost: int = int(m["cost"])
		var is_active: bool = meal_id == active_meal
		var b := UIKit.button("%s (%d Ouro)" % [m["title"], cost], 17, 420)
		b.disabled = is_active or gold_now < cost
		b.pressed.connect(func():
			if SaveManager.buy_meal(meal_id, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(tavern.world, tavern._kitchen.global_position + Vector2(0, -48), Color(1.0, 0.72, 0.3), 85.0, 18, true, 0.5)
				tavern.call("_rebuild_station_panel")
		)
		box.add_child(b)
		box.add_child(UIKit.label(String(m["desc"]), 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	_add_close_button(tavern, box)


static func _build_board_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Mural de Contratos", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Cumpra objetivos opcionais na dungeon e resgate recompensas.", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var contracts: Array = SaveManager.get_contracts()
	for c in contracts:
		var cid: String = String(c.get("id", ""))
		var prog: int = int(c.get("progress", 0))
		var target: int = int(c.get("target", 1))
		var claimed: bool = bool(c.get("claimed", false))
		var done: bool = prog >= target and not claimed
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var info := UIKit.label("%s\nProgresso: %d/%d  ·  +%d Ouro · +%d Sucata" % [String(c.get("title", "")), prog, target, int(c.get("reward_gold", 0)), int(c.get("reward_scrap", 0))], 14, Color(0.55, 1.0, 0.65) if done else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var btn := UIKit.button("Resgatar" if done else ("Pago" if claimed else "Em aberto"), 15, 120)
		btn.disabled = not done
		btn.pressed.connect(func():
			if SaveManager.claim_contract(cid):
				AudioManager.play("purchase", 0.9, 0.0)
				tavern.call("_rebuild_station_panel")
		)
		row.add_child(btn)
	_add_close_button(tavern, box)


static func _build_chronicle_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Crônica da Harpa", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	var cur_tab: String = String(tavern.get("_chronicle_tab"))
	for pair in [["history", "Histórico"], ["bestiary", "Bestiário"], ["lore", "Lore"], ["achievements", "Conquistas"], ["compendium", "Compêndio"]]:
		var tid: String = String(pair[0])
		var tb := UIKit.button(String(pair[1]), 14, 112)
		tb.disabled = (cur_tab == tid)
		tb.pressed.connect(func():
			tavern.set("_chronicle_tab", tid)
			tavern.call("_rebuild_station_panel")
		)
		tabs.add_child(tb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 270)
	box.add_child(scroll)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vb)

	match cur_tab:
		"history":
			_populate_history_tab(list_vb)
		"bestiary":
			_populate_bestiary_tab(list_vb)
		"lore":
			_populate_lore_tab(list_vb)
		"achievements":
			_populate_achievements_tab(list_vb)
		"compendium":
			_populate_compendium_tab(list_vb)

	_add_close_button(tavern, box)


static func _populate_history_tab(list_vb: VBoxContainer) -> void:
	var hist: Array = SaveManager.data.get("run_history", [])
	if hist.is_empty():
		list_vb.add_child(UIKit.label("Nenhuma incursão registrada ainda. Entre pela porta norte!", 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
		return
	for item in hist:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var tag: String = "EXTRAÇÃO" if bool(item.get("extracted", false)) else ("VITÓRIA" if bool(item.get("victory", false)) else "DERROTA")
		var col: Color = Color(0.45, 0.95, 1.0) if bool(item.get("extracted", false)) else (UIKit.C_GOLD if bool(item.get("victory", false)) else UIKit.C_RED)
		var mode_s: String = String(item.get("mode", "short"))
		var mode_label: String = "Modo Infinito" if mode_s == "endless" else ("Demo 15m" if mode_s == "demo" else "Curta 5:30")
		var diff_s: String = String(item.get("difficulty", "normal"))
		var diff_tag: String = " [%s]" % String(RunData.DIFFICULTY_DEFS.get(diff_s, {}).get("name", diff_s)) if diff_s != "normal" else ""
		var row_txt: String = "%s · %s%s · Tempo %s · Nv %d · %d abates · %d chefes" % [
			tag, mode_label, diff_tag, UIKit.format_time(float(item.get("time", 0.0))),
			int(item.get("level", 1)), int(item.get("kills", 0)), int(item.get("bosses", 0)),
		]
		list_vb.add_child(UIKit.label(row_txt, 14, col, HORIZONTAL_ALIGNMENT_LEFT, 1))


static func _populate_bestiary_tab(list_vb: VBoxContainer) -> void:
	var bst: Dictionary = SaveManager.data.get("bestiary", {})
	var notes: Dictionary = {
		"common": "Horda lenta com windup curto.",
		"runner": "Flanqueador rápido; puna no dash.",
		"ranged": "Mantém distância e dispara orbes.",
		"shielded": "Escudo frontal bloqueia 60%: flanqueie!",
		"charger": "Telegrafa investida em linha reta.",
		"summoner": "Mantém distância e invoca lacaios.",
		"bomber": "Corre e detona ao colidir ou morrer.",
		"elite": "Resiste a empurrão e derruba ouro.",
		"boss": "1º Chefe: slam circular + evocação.",
		"armored_knight": "2º Chefe: armadura pesada e saltos.",
		"plague_lord": "3º Chefe: orbes venenosos e fúria.",
	}
	for tid in Enemy.TYPES.keys():
		var def: Dictionary = Enemy.TYPES[tid]
		var count: int = int(bst.get(tid, 0))
		var col: Color = UIKit.C_TEXT if count > 0 else UIKit.C_MUTED
		var txt: String = "%s — %d abates\n   %s" % [String(def.get("name", tid)), count, String(notes.get(tid, ""))]
		var lbl := UIKit.label(txt, 14, col, HORIZONTAL_ALIGNMENT_LEFT, 1)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(lbl)


static func _populate_lore_tab(list_vb: VBoxContainer) -> void:
	var unlocked: Array = SaveManager.data.get("lore_fragments", [])
	for entry in SaveManager.LORE_CODEX:
		var lid: String = String(entry["id"])
		var has_it: bool = lid in unlocked
		var title_s: String = "%s (%s)" % [String(entry["title"]), String(entry["subtitle"])] if has_it else "??? — Fragmento ainda oculto na Dungeon"
		var body_s: String = String(entry["body"]) if has_it else "Examine o altar de Lore ao sul da arena durante uma run."
		list_vb.add_child(UIKit.label(title_s, 15, UIKit.C_GOLD if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var b_lbl := UIKit.label(body_s, 13, UIKit.C_TEXT if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(b_lbl)


static func _populate_achievements_tab(list_vb: VBoxContainer) -> void:
	var achs: Array = SaveManager.data.get("achievements", [])
	for aentry in SaveManager.ACHIEVEMENTS:
		var aid: String = String(aentry["id"])
		# Conquista de elenco completo fica oculta enquanto houver heróis em redesign
		if aid == "five_heroes" and not RunData.dev_all_heroes and RunData.PLAYABLE_HEROES.size() < 5:
			continue
		var done: bool = aid in achs
		var prefix: String = "✓ " if done else "○ "
		var acol: Color = UIKit.C_GOLD if done else UIKit.C_MUTED
		var albl := UIKit.label("%s%s — %s" % [prefix, String(aentry["title"]), String(aentry["desc"])], 14, acol, HORIZONTAL_ALIGNMENT_LEFT, 1)
		albl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(albl)


static func _populate_compendium_tab(list_vb: VBoxContainer) -> void:
	list_vb.add_child(UIKit.label("Elenco & Kits (5 Heróis · 15 Armas)", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	var arsenal_notes: Dictionary = {
		"azlan": "FOR/DEX · Espada Longa, Machado Pesado, Lança",
		"mage": "INT/WIS · 8 Magias Arcanas (Dardo, Míssil, Orbe, Raio, Cone, Fogueira, Toques)",
		"rogue": "DEX/FOR · Adagas Duplas, Arco Curto, Besta Pesada",
		"paladin": "FOR/CON · Maça Sagrada, Martelo da Aurora, Lança do Bastião",
		"cleric": "WIS/CHA · Chama Sagrada, Raio Guiado, Maça do Oráculo",
	}
	for hid in ["azlan", "mage", "rogue", "paladin", "cleric"]:
		if not RunData.is_hero_playable(hid):
			continue
		var hm: Dictionary = RunData.get_hero_meta(hid)
		var txt: String = "%s (%s): %s · [%s / %s / %s / %s]" % [
			String(hm.get("name", hid)), String(hm.get("title", "")),
			String(arsenal_notes.get(hid, "")),
			String(hm.get("dash", "")), String(hm.get("passive", "")),
			String(hm.get("active", "")), String(hm.get("ult", "")),
		]
		var hl := UIKit.label(txt, 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(hl)

	list_vb.add_child(UIKit.label("Infusões & Fusões Elite (Nv III + Nv III)", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for fline in [
		"• Infusões: Fogo (queimadura) · Raio (encadeia) · Gelo (lentidão) · Veneno (corrosão/DoT)",
		"• Plasma = Fogo III + Raio III → explosão elétrica em área nos alvos marcados",
		"• Gelo-Trovão = Gelo III + Raio III → congela/paralisa e garante críticos",
		"• Veneno Ácido = Veneno III + Fogo III → detona ácido sobre corrosão acumulada",
	]:
		var fl := UIKit.label(fline, 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(fl)

	list_vb.add_child(UIKit.label("Biomas & Santuários da Dungeon", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for bid in [0, 1, 2]:
		var bdef: Dictionary = DungeonBiomes.get_def(bid)
		var bl := UIKit.label("• %s: %s (%s)" % [String(bdef["name"]), String(bdef["subtitle"]), String(bdef["shrine_prompt"])], 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(bl)

	list_vb.add_child(UIKit.label("Dificuldades Escaláveis", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for did in ["normal", "veteran", "nightmare"]:
		var ddef: Dictionary = RunData.DIFFICULTY_DEFS[did]
		var relic_s: String = " · +✦1 Relíquia na vitória" if int(ddef["bonus_relic"]) > 0 else ""
		var dl := UIKit.label("• %s: HP ×%.2f · Dano ×%.2f · Espólio ×%.2f%s" % [
			String(ddef["name"]), float(ddef["hp_mult"]), float(ddef["dmg_mult"]), float(ddef["reward_mult"]), relic_s
		], 13, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(dl)


static func _build_hero_room_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Quarto do Herói", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Escolha qual herói entrará na Dungeon:", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var cur: String = RunData.resolve_selected_hero()
	var heroes: Array = [
		["azlan", "Azlan — Leonino Fighter", "FOR / DEX · Espada, Machado, Lança · Passo do Predador · Forma Bestial"],
		["mage", "Edwin — Mago de Magia Selvagem", "INT / WIS · 8 Magias Arcanas · Blink Arcano · Surto de Magia Selvagem"],
		["rogue", "Kael — Assassino de Sombras", "DEX / FOR · Adagas, Arco, Besta · Passo de Sombra (2×) · X-Strike"],
		["paladin", "Aldric — Bastião Sagrado", "FOR / CON · Maça, Martelo, Lança · Investida de Escudo · Santuário Inviolável"],
		["cleric", "Elara — Oráculo de Luz", "WIS / CHA · Chama Sagrada, Raio Guiado, Maça · Passo Etéreo · Intervenção Divina"],
	]
	var hidden_count: int = 0
	for hdef in heroes:
		var hid: String = String(hdef[0])
		if not RunData.is_hero_playable(hid):
			hidden_count += 1
			continue
		var active: bool = cur == hid
		var b := UIKit.button(("%s  [ATIVO]" % String(hdef[1])) if active else String(hdef[1]), 18, 460)
		b.disabled = active
		b.pressed.connect(func():
			tavern.call("select_hero", hid)
			AudioManager.play("purchase", 0.85, 0.0)
			tavern.call("_rebuild_station_panel")
		)
		box.add_child(b)
		var dl := UIKit.label(String(hdef[2]), 13, UIKit.C_TEXT if active else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(460, 0)
		box.add_child(dl)
	if hidden_count > 0:
		var note := UIKit.label("Outros heróis do elenco estão em fase de design e voltam em breve.", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 4)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(460, 0)
		box.add_child(note)
	_add_close_button(tavern, box)


static func _build_relic_shrine_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Relicário da Harpa", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var relics_n: int = SaveManager.get_value("relics")
	var active_g: String = String(SaveManager.data.get("active_glyph", ""))
	box.add_child(UIKit.label("Relíquias disponíveis: ✦ %d (obtidas no Portal de Desafio ou Pesadelo)." % relics_n, 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	for gid in SaveManager.RELIC_GLYPHS.keys():
		var gdef: Dictionary = SaveManager.RELIC_GLYPHS[gid]
		var unlocked: bool = SaveManager.is_glyph_unlocked(gid)
		var equipped: bool = unlocked and active_g == gid
		var cost: int = int(gdef.get("cost", 1))
		var title_s: String = "%s — [ATIVO]" % String(gdef["title"]) if equipped else ("%s — Equipar" % String(gdef["title"]) if unlocked else "%s (Desbloquear: ✦ %d)" % [String(gdef["title"]), cost])
		var b := UIKit.button(title_s, 16, 460)
		b.disabled = equipped or (not unlocked and relics_n < cost)
		b.pressed.connect(func():
			if unlocked:
				SaveManager.equip_glyph(gid)
			else:
				SaveManager.unlock_glyph(gid)
			AudioManager.play("purchase", 0.85, 0.0)
			tavern.call("_rebuild_station_panel")
		)
		box.add_child(b)
		var dl := UIKit.label(String(gdef["desc"]), 13, UIKit.C_TEXT if equipped else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(460, 0)
		box.add_child(dl)
	_add_close_button(tavern, box)


static func _build_caravan_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Mercado de Caravana", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var runs_done: int = SaveManager.get_value("runs")
	var next_rot: int = 3 - (runs_done % 3)
	var gold_now: int = SaveManager.get_value("gold")
	var c_head := HBoxContainer.new()
	c_head.alignment = BoxContainer.ALIGNMENT_CENTER
	c_head.add_theme_constant_override("separation", 10)
	c_head.add_child(UIKit.label("Estoque rotativo (muda em %d run(s))." % next_rot, 15, UIKit.C_MUTED))
	c_head.add_child(UIKit.stat_chip("gold", "%d Ouro" % gold_now, UIKit.C_GOLD, 14))
	box.add_child(c_head)
	var active_c: String = String(SaveManager.data.get("caravan_buff", ""))
	var offers: Array = SaveManager.get_caravan_offers()
	if active_c != "":
		var active_title: String = active_c
		for entry in SaveManager.CARAVAN_POOL:
			if String(entry.get("id", "")) == active_c:
				active_title = String(entry.get("title", active_c))
				break
		box.add_child(UIKit.label("Item preparado para a próxima run: %s" % active_title, 15, Color(0.55, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 2))
	for item in offers:
		var iid: String = String(item["id"])
		var cost: int = int(item["cost"])
		var b := UIKit.button("%s (%d Ouro)" % [String(item["title"]), cost], 16, 440)
		b.disabled = (iid == active_c) or gold_now < cost
		b.pressed.connect(func():
			if SaveManager.buy_caravan_item(iid, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(tavern.world, tavern._caravan.global_position + Vector2(0, -32), Color(0.55, 0.95, 0.72), 80.0, 16, true, 0.45)
				tavern.call("_rebuild_station_panel")
		)
		box.add_child(b)
		box.add_child(UIKit.label(String(item["desc"]), 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	_add_close_button(tavern, box)


static func _build_renovation_panel(tavern: Node, box: VBoxContainer) -> void:
	var cur_lvl: int = SaveManager.get_tavern_level()
	var tdef: Dictionary = SaveManager.get_tavern_tier_def(cur_lvl)
	box.add_child(UIKit.label("Reforma da Taverna", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Nível atual: %d / %d — %s" % [cur_lvl, SaveManager.MAX_TAVERN_LEVEL, String(tdef.get("name", ""))], 18, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	for lv in range(1, SaveManager.MAX_TAVERN_LEVEL + 1):
		var d: Dictionary = SaveManager.get_tavern_tier_def(lv)
		var state_tag: String = "[ATIVO]" if lv == cur_lvl else ("[CONCLUÍDO]" if lv < cur_lvl else "[BLOQUEADO]")
		var col: Color = Color(0.55, 1.0, 0.65) if lv <= cur_lvl else UIKit.C_MUTED
		var line := UIKit.label("Nv %d · %s %s — %s" % [lv, String(d.get("name", "")), state_tag, String(d.get("desc", ""))], 13, col, HORIZONTAL_ALIGNMENT_LEFT, 0)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(480, 0)
		box.add_child(line)
	var cost: Dictionary = SaveManager.get_tavern_upgrade_cost()
	var btn := UIKit.button("", 18, 360)
	if cost.is_empty():
		btn.text = "Taverna no Nível Máximo (Elite)"
		btn.disabled = true
	else:
		btn.text = "Reformar para Nv %d (%d Ouro · %d Sucata)" % [cur_lvl + 1, int(cost.get("gold", 0)), int(cost.get("scrap", 0))]
		btn.disabled = not SaveManager.can_afford(cost)
		if btn.disabled:
			box.add_child(UIKit.label("Faltam recursos — conquiste Ouro e Sucata na Dungeon.", 14, UIKit.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	btn.pressed.connect(func(): tavern.call("_on_renovate_tavern"))
	box.add_child(btn)
	_add_close_button(tavern, box)
	if not btn.disabled:
		UIKit.safe_focus(btn)


static func _build_door_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Partir para a Dungeon", 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Mapa atual: Cripta Sombria (Dungeon Base) · Escolha dificuldade e formato:", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))

	var diff_order := ["normal", "veteran", "nightmare"]
	var cur_d: String = String(SaveManager.data.get("difficulty", "normal"))
	if not (cur_d in diff_order):
		cur_d = "normal"
	var diff_labels := {
		"normal": "Padrão (1.0×)",
		"veteran": "Veterano (+25% espólio)",
		"nightmare": "Pesadelo (+50% + ✦1 Relíquia)",
	}
	var b_diff := UIKit.button("Dificuldade: %s" % String(diff_labels.get(cur_d, "Padrão (1.0×)")), 16, 430)
	b_diff.pressed.connect(func():
		var idx: int = diff_order.find(cur_d)
		var next_d: String = diff_order[(idx + 1) % diff_order.size()]
		SaveManager.data["difficulty"] = next_d
		SaveManager.save_game()
		AudioManager.play("ui_click", 0.75, 0.0)
		tavern.call("_rebuild_station_panel")
	)
	box.add_child(b_diff)
	box.add_child(UIKit.divider())

	var b_demo := UIKit.primary_button("Demo 15 min (3 Chefes · Kit Nv 3)", 18, 430)
	b_demo.pressed.connect(func(): tavern.call("enter_dungeon_now", "demo"))
	box.add_child(b_demo)
	var b_short := UIKit.button("Run Curta 5:30 (1 Chefe · Treino rápido)", 18, 430)
	b_short.pressed.connect(func(): tavern.call("enter_dungeon_now", "short"))
	box.add_child(b_short)
	var b_endless := UIKit.button("Modo Infinito (Chefes sem fim · Escalando)", 18, 430)
	b_endless.pressed.connect(func(): tavern.call("enter_dungeon_now", "endless"))
	box.add_child(b_endless)
	_add_close_button(tavern, box, "Cancelar [Esc]")
	UIKit.safe_focus(b_demo)

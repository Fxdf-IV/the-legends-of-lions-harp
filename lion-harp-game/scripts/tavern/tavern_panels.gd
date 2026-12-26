# scripts/tavern/tavern_panels.gd
# Painéis modais estilo Moonlighter das estações da Taverna, Compêndio da Harpa e seletor de entrada.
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


static func _card(border_col: Color = UIKit.C_BRASS, bg_col: Color = Color(0.145, 0.098, 0.065, 0.95)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = Color(border_col.r, border_col.g, border_col.b, 0.78)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(7)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p


static func _cost_chip(icon_name: String, label_s: String, affordable: bool) -> PanelContainer:
	var col: Color = UIKit.C_GOOD if affordable else UIKit.C_RED
	var bg: Color = Color(0.095, 0.145, 0.080, 0.94) if affordable else Color(0.20, 0.078, 0.065, 0.94)
	return UIKit.stat_chip(icon_name, label_s, col, 14, bg)


static func _add_close_button(tavern: Node, box: VBoxContainer, label_text: String = "Fechar [Esc]", width: int = 200) -> void:
	var close := UIKit.button(label_text, 17, width)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): tavern.call("_close_station_panel"))
	box.add_child(close)


static func _build_upgrade_panel(tavern: Node, box: VBoxContainer, station: String) -> void:
	var stations: Dictionary = tavern.STATIONS
	if not stations.has(station):
		_add_close_button(tavern, box)
		return
	var def: Dictionary = stations[station]
	var level: int = SaveManager.get_value(station + "_level")
	var max_lv: int = SaveManager.MAX_UPGRADE_LEVEL
	var is_forge: bool = station == "forge"
	var accent: Color = UIKit.C_FIRE if is_forge else UIKit.C_LIGHTNING
	var step_val: int = 10 if is_forge else 15

	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 12)
	var station_tex: Texture2D = load(UIKit.SPRITE_DIR + ("%s_%d.png" % [station, mini(level, 3)])) if ResourceLoader.exists(UIKit.SPRITE_DIR + ("%s_%d.png" % [station, mini(level, 3)])) else UIKit.ui_tex("icons/icon_%s.png" % ("fire" if is_forge else "shrine"))
	head.add_child(UIKit.icon_medallion(station_tex, 42, accent, 5))
	var head_vb := VBoxContainer.new()
	head_vb.add_theme_constant_override("separation", 2)
	head_vb.add_child(UIKit.label(def["title"], 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 6))
	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 8)
	pip_row.add_child(UIKit.progress_pips(level, max_lv, accent))
	pip_row.add_child(UIKit.label("Nv %d / %d" % [level, max_lv], 14, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
	head_vb.add_child(pip_row)
	head.add_child(head_vb)
	box.add_child(head)

	var d := UIKit.label(def["desc"], 15, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(480, 0)
	box.add_child(d)

	# Cartão Atual -> Próximo estilo Moonlighter
	var cur_total: int = level * step_val
	var nxt_total: int = (level + 1) * step_val
	var preview_card := _card(accent)
	var pv_vb := VBoxContainer.new()
	pv_vb.add_theme_constant_override("separation", 4)
	preview_card.add_child(pv_vb)
	var unit_txt: String = "%d%% dano" if is_forge else "+%d HP máx."
	var pv_str: String = ("+%s" % unit_txt) % cur_total if is_forge else (unit_txt % cur_total)
	if level < max_lv:
		var nxt_str: String = ("+%s" % unit_txt) % nxt_total if is_forge else (unit_txt % nxt_total)
		var ba_pill := PanelContainer.new()
		ba_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.105, 0.070, 0.046, 0.96), Color(accent.r, accent.g, accent.b, 0.72), 12, 4))
		ba_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ba_pill.add_child(UIKit.label("Atual: %s   →   Próximo: %s" % [pv_str, nxt_str], 16, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
		pv_vb.add_child(ba_pill)
	else:
		pv_vb.add_child(UIKit.label("Máximo alcançado: %s" % pv_str, 16, UIKit.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER, 2))
	box.add_child(preview_card)

	var cost: Dictionary = SaveManager.get_upgrade_cost(station)
	var bal_row := HBoxContainer.new()
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.add_theme_constant_override("separation", 8)
	var icons_map: Dictionary = {"gold": "gold", "scrap": "shield", "xp": "star"}
	var names_map: Dictionary = {"gold": "Ouro", "scrap": "Sucata", "xp": "XP"}
	for k in ["gold", "scrap", "xp"]:
		var have: int = SaveManager.get_value(k)
		var need: int = int(cost.get(k, 0))
		if need > 0:
			bal_row.add_child(_cost_chip(icons_map[k], "%s: %d / %d" % [names_map[k], have, need], have >= need))
		else:
			bal_row.add_child(UIKit.stat_chip(icons_map[k], "%s: %d" % [names_map[k], have], UIKit.C_MUTED, 14))
	box.add_child(bal_row)

	var buy := UIKit.button("", 19, 320)
	buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if cost.is_empty():
		buy.text = "Nível máximo alcançado"
		buy.disabled = true
	else:
		var parts := PackedStringArray()
		for k in cost.keys():
			parts.append("%d %s" % [int(cost[k]), names_map.get(k, k)])
		buy.text = "Melhorar (%s)" % ", ".join(parts)
		buy.disabled = not SaveManager.can_afford(cost)
		if buy.disabled:
			box.add_child(UIKit.label("Recursos insuficientes — volte da dungeon com mais espólio.", 14, UIKit.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	buy.pressed.connect(func(): tavern.call("_on_buy"))
	box.add_child(buy)
	_add_close_button(tavern, box)
	if not buy.disabled:
		UIKit.safe_focus(buy)


static func _build_kitchen_panel(tavern: Node, box: VBoxContainer) -> void:
	var meals: Dictionary = tavern.MEALS
	box.add_child(UIKit.label("Cozinha do Taverneiro", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var gold_now: int = SaveManager.get_value("gold")
	var k_head := HBoxContainer.new()
	k_head.alignment = BoxContainer.ALIGNMENT_CENTER
	k_head.add_theme_constant_override("separation", 10)
	k_head.add_child(UIKit.label("Refeição válida para a próxima run.", 14, UIKit.C_MUTED))
	k_head.add_child(UIKit.stat_chip("gold", "%d Ouro" % gold_now, UIKit.C_GOLD, 14))
	box.add_child(k_head)
	var active_meal: String = String(SaveManager.data.get("active_meal", ""))
	if active_meal != "" and meals.has(active_meal):
		var ap := _card(UIKit.C_GOOD, Color(0.095, 0.145, 0.080, 0.95))
		ap.add_child(UIKit.label("✓ Refeição ativa: %s" % String(meals[active_meal]["title"]), 15, UIKit.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER, 2))
		box.add_child(ap)
	var meal_icons := {"stew": "shrine", "mead": "fire", "bread": "dash"}
	for meal_id in ["stew", "mead", "bread"]:
		var m: Dictionary = meals[meal_id]
		var cost: int = int(m["cost"])
		var is_active: bool = meal_id == active_meal
		var can_buy: bool = not is_active and gold_now >= cost
		var mc := _card(UIKit.C_GOOD if is_active else (UIKit.C_BRASS if can_buy else UIKit.C_BORDER))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		mc.add_child(row)
		row.add_child(UIKit.icon_medallion(UIKit.ui_tex("icons/icon_%s.png" % meal_icons.get(meal_id, "star")), 30, UIKit.C_GOLD if can_buy else UIKit.C_BORDER, 5))
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 1)
		info_vb.add_child(UIKit.label(String(m["title"]), 15, UIKit.C_GOOD if is_active else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
		info_vb.add_child(UIKit.label(String(m["desc"]), 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0))
		row.add_child(info_vb)
		var b := UIKit.button("Ativa" if is_active else "%d Ouro" % cost, 14, 118)
		b.disabled = not can_buy
		b.pressed.connect(func():
			if SaveManager.buy_meal(meal_id, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(tavern.world, tavern._kitchen.global_position + Vector2(0, -48), Color(1.0, 0.72, 0.3), 85.0, 18, true, 0.5)
				tavern.call("_rebuild_station_panel")
		)
		row.add_child(b)
		box.add_child(mc)
	_add_close_button(tavern, box)


static func _build_board_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Mural de Contratos", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Cumpra objetivos opcionais na dungeon e resgate recompensas.", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var contracts: Array = SaveManager.get_contracts()
	for c in contracts:
		var cid: String = String(c.get("id", ""))
		var prog: int = int(c.get("progress", 0))
		var target: int = maxi(1, int(c.get("target", 1)))
		var claimed: bool = bool(c.get("claimed", false))
		var done: bool = prog >= target and not claimed
		var cc := _card(UIKit.C_GOOD if done else UIKit.C_BRASS)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		cc.add_child(row)
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 3)
		info_vb.add_child(UIKit.label(String(c.get("title", "")), 14, UIKit.C_GOOD if done else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var bar := UIKit.bar(UIKit.C_GOOD if done else UIKit.C_GOLD, Vector2(220, 8))
		bar.value = clampf(float(prog) / float(target), 0.0, 1.0)
		info_vb.add_child(bar)
		info_vb.add_child(UIKit.label("%d/%d  ·  +%d Ouro · +%d Sucata" % [prog, target, int(c.get("reward_gold", 0)), int(c.get("reward_scrap", 0))], 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0))
		row.add_child(info_vb)
		var btn := UIKit.button("Resgatar" if done else ("Pago" if claimed else "Em aberto"), 14, 118)
		btn.disabled = not done
		btn.pressed.connect(func():
			if SaveManager.claim_contract(cid):
				AudioManager.play("purchase", 0.9, 0.0)
				tavern.call("_rebuild_station_panel")
		)
		row.add_child(btn)
		box.add_child(cc)
	_add_close_button(tavern, box)


static func _build_chronicle_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Crônica da Harpa", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	var cur_tab: String = String(tavern.get("_chronicle_tab"))
	for pair in [["history", "Histórico"], ["bestiary", "Bestiário"], ["lore", "Lore"], ["achievements", "Conquistas"], ["compendium", "Compêndio"]]:
		var tid: String = String(pair[0])
		var tb := UIKit.button(String(pair[1]), 13, 106)
		tb.disabled = (cur_tab == tid)
		tb.pressed.connect(func():
			tavern.set("_chronicle_tab", tid)
			tavern.call("_rebuild_station_panel")
		)
		tabs.add_child(tb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 290)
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
		var hc := _card(col)
		hc.add_child(UIKit.label(row_txt, 13, col, HORIZONTAL_ALIGNMENT_LEFT, 1))
		list_vb.add_child(hc)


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
		var bc := _card(UIKit.C_BRASS if count > 0 else UIKit.C_BORDER)
		var lbl := UIKit.label("%s — %d abates\n%s" % [String(def.get("name", tid)), count, String(notes.get(tid, ""))], 13, col, HORIZONTAL_ALIGNMENT_LEFT, 1)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bc.add_child(lbl)
		list_vb.add_child(bc)


static func _populate_lore_tab(list_vb: VBoxContainer) -> void:
	var unlocked: Array = SaveManager.data.get("lore_fragments", [])
	for entry in SaveManager.LORE_CODEX:
		var lid: String = String(entry["id"])
		var has_it: bool = lid in unlocked
		var lc := _card(UIKit.C_GOLD if has_it else UIKit.C_BORDER)
		var lvb := VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 2)
		lc.add_child(lvb)
		var title_s: String = "%s (%s)" % [String(entry["title"]), String(entry["subtitle"])] if has_it else "??? — Fragmento ainda oculto na Dungeon"
		var body_s: String = String(entry["body"]) if has_it else "Examine o altar de Lore ao sul da arena durante uma run."
		lvb.add_child(UIKit.label(title_s, 14, UIKit.C_GOLD if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var b_lbl := UIKit.label(body_s, 12, UIKit.C_TEXT if has_it else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lvb.add_child(b_lbl)
		list_vb.add_child(lc)


static func _populate_achievements_tab(list_vb: VBoxContainer) -> void:
	var achs: Array = SaveManager.data.get("achievements", [])
	for aentry in SaveManager.ACHIEVEMENTS:
		var aid: String = String(aentry["id"])
		if aid == "five_heroes" and not RunData.dev_all_heroes and RunData.PLAYABLE_HEROES.size() < 5:
			continue
		var done: bool = aid in achs
		var ac := _card(UIKit.C_GOLD if done else UIKit.C_BORDER)
		var albl := UIKit.label("%s%s — %s" % ["✓ " if done else "○ ", String(aentry["title"]), String(aentry["desc"])], 13, UIKit.C_GOLD if done else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 1)
		albl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ac.add_child(albl)
		list_vb.add_child(ac)


static func _populate_compendium_tab(list_vb: VBoxContainer) -> void:
	list_vb.add_child(UIKit.label("Elenco & Kits", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	var arsenal_notes: Dictionary = {
		"azlan": "FOR/DEX · Espada Longa, Machado Pesado, Lança",
		"mage": "INT/WIS · 8 Magias Arcanas",
		"rogue": "DEX/FOR · Adagas Duplas, Facas de Arremesso, Besta Leve",
		"paladin": "FOR/CON · Maça Sagrada, Martelo da Aurora, Lança do Bastião",
		"cleric": "WIS/CHA · Chama Sagrada, Raio Guiado, Maça do Oráculo",
	}
	for hid in ["azlan", "mage", "rogue", "paladin", "cleric"]:
		if not RunData.is_hero_playable(hid):
			continue
		var hm: Dictionary = RunData.get_hero_meta(hid)
		var hc := _card(UIKit.C_ARCANE if hid == "mage" else UIKit.C_GOLD)
		var txt: String = "%s (%s): %s · [%s / %s / %s / %s]" % [
			String(hm.get("name", hid)), String(hm.get("title", "")),
			String(arsenal_notes.get(hid, "")),
			String(hm.get("dash", "")), String(hm.get("passive", "")),
			String(hm.get("active", "")), String(hm.get("ult", "")),
		]
		var hl := UIKit.label(txt, 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hc.add_child(hl)
		list_vb.add_child(hc)

	# 8 Magias Arcanas de Edwin com ícones reais spell_*.png (36x36 NEAREST)
	if RunData.is_hero_playable("mage"):
		list_vb.add_child(UIKit.label("Grimório de Edwin (8 Magias Arcanas)", 15, UIKit.C_ARCANE, HORIZONTAL_ALIGNMENT_LEFT, 2))
		for sp in RunData.EDWIN_SPELLS:
			var sp_path: String = String(sp.get("path", ""))
			var sp_col: Color = sp.get("color", UIKit.C_ARCANE)
			var sp_tex: Texture2D = null
			if sp_path != "" and ResourceLoader.exists(sp_path):
				var wd: Resource = load(sp_path)
				if wd is WeaponData:
					sp_tex = UIKit.weapon_icon_tex(wd as WeaponData)
			if sp_tex == null:
				var sid: String = String(sp.get("id", ""))
				var direct_p: String = UIKit.SPRITE_DIR + "spell_%s.png" % sid
				if ResourceLoader.exists(direct_p):
					sp_tex = load(direct_p)
			var sc := _card(sp_col)
			var srow := HBoxContainer.new()
			srow.add_theme_constant_override("separation", 10)
			sc.add_child(srow)
			srow.add_child(UIKit.icon_medallion(sp_tex, 36, sp_col, 4))
			var svb := VBoxContainer.new()
			svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			svb.add_theme_constant_override("separation", 1)
			svb.add_child(UIKit.label(String(sp.get("title", "")), 14, sp_col.lightened(0.18), HORIZONTAL_ALIGNMENT_LEFT, 2))
			var sd := UIKit.label(String(sp.get("desc", "")), 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
			sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			svb.add_child(sd)
			srow.add_child(svb)
			list_vb.add_child(sc)

	list_vb.add_child(UIKit.label("Infusões & Fusões Elite (Nv III + Nv III)", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for fline in [
		"• Infusões: Fogo (queimadura) · Raio (encadeia) · Gelo (lentidão) · Veneno (corrosão/DoT)",
		"• Plasma = Fogo III + Raio III → explosão elétrica em área nos alvos marcados",
		"• Gelo-Trovão = Gelo III + Raio III → congela/paralisa e garante críticos",
		"• Veneno Ácido = Veneno III + Fogo III → detona ácido sobre corrosão acumulada",
	]:
		var fl := UIKit.label(fline, 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(fl)

	list_vb.add_child(UIKit.label("Biomas & Santuários da Dungeon", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for bid in [0, 1, 2]:
		var bdef: Dictionary = DungeonBiomes.get_def(bid)
		var bl := UIKit.label("• %s: %s (%s)" % [String(bdef["name"]), String(bdef["subtitle"]), String(bdef["shrine_prompt"])], 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(bl)

	list_vb.add_child(UIKit.label("Dificuldades Escaláveis", 15, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2))
	for did in ["normal", "veteran", "nightmare"]:
		var ddef: Dictionary = RunData.DIFFICULTY_DEFS[did]
		var relic_s: String = " · +✦1 Relíquia na vitória" if int(ddef["bonus_relic"]) > 0 else ""
		var dl := UIKit.label("• %s: HP ×%.2f · Dano ×%.2f · Espólio ×%.2f%s" % [
			String(ddef["name"]), float(ddef["hp_mult"]), float(ddef["dmg_mult"]), float(ddef["reward_mult"]), relic_s
		], 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list_vb.add_child(dl)


static func _build_hero_room_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Quarto do Herói", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Escolha qual herói entrará na Dungeon:", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var cur: String = RunData.resolve_selected_hero()
	var heroes: Array = [
		["azlan", "Azlan — Leonino Fighter", "FOR / DEX · Espada, Machado, Lança · Passo do Predador · Forma Bestial", "azlan_portrait.png"],
		["mage", "Edwin — Mago de Magia Selvagem", "INT / WIS · 8 Magias Arcanas · Blink Arcano · Surto de Magia Selvagem", "edwin_portrait.png"],
		["rogue", "Konan — Elfa Assassina de Sombras", "DEX / FOR · Adagas, Facas, Besta Leve · Passo de Sombra (2×) · X-Strike", "konan_portrait.png"],
		["paladin", "Aldric — Bastião Sagrado", "FOR / CON · Maça, Martelo, Lança · Investida de Escudo · Santuário Inviolável", "paladin.png"],
		["cleric", "Elara — Oráculo de Luz", "WIS / CHA · Chama Sagrada, Raio Guiado, Maça · Passo Etéreo · Intervenção Divina", "cleric.png"],
	]
	var hidden_count: int = 0
	for hdef in heroes:
		var hid: String = String(hdef[0])
		if not RunData.is_hero_playable(hid):
			hidden_count += 1
			continue
		var active: bool = cur == hid
		var ptex: Texture2D = UIKit.ui_tex(String(hdef[3]))
		if ptex == null and ResourceLoader.exists(UIKit.SPRITE_DIR + String(hdef[3])):
			ptex = load(UIKit.SPRITE_DIR + String(hdef[3]))
		var hc := _card(UIKit.C_GOLD if active else UIKit.C_BRASS)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		hc.add_child(row)
		row.add_child(UIKit.icon_medallion(ptex, 40, UIKit.C_GOLD if active else UIKit.C_BRASS, 3))
		var hvb := VBoxContainer.new()
		hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hvb.add_theme_constant_override("separation", 2)
		hvb.add_child(UIKit.label(String(hdef[1]), 15, UIKit.C_GOLD if active else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var dl := UIKit.label(String(hdef[2]), 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hvb.add_child(dl)
		row.add_child(hvb)
		var b := UIKit.button("ATIVO" if active else "Escolher", 14, 108)
		b.disabled = active
		b.pressed.connect(func():
			tavern.call("select_hero", hid)
			AudioManager.play("purchase", 0.85, 0.0)
			tavern.call("_rebuild_station_panel")
		)
		row.add_child(b)
		box.add_child(hc)
	if hidden_count > 0:
		var note := UIKit.label("Outros heróis do elenco estão em fase de design e voltam em breve.", 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 2)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
	_add_close_button(tavern, box)


static func _build_relic_shrine_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Relicário da Harpa", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var relics_n: int = SaveManager.get_value("relics")
	var active_g: String = String(SaveManager.data.get("active_glyph", ""))
	var r_head := HBoxContainer.new()
	r_head.alignment = BoxContainer.ALIGNMENT_CENTER
	r_head.add_theme_constant_override("separation", 8)
	r_head.add_child(UIKit.stat_chip("trophy", "Relíquias: %d" % relics_n, UIKit.C_ARCANE, 14))
	r_head.add_child(UIKit.label("Obtidas no Portal de Desafio ou Pesadelo.", 13, UIKit.C_MUTED))
	box.add_child(r_head)
	for gid in SaveManager.RELIC_GLYPHS.keys():
		var gdef: Dictionary = SaveManager.RELIC_GLYPHS[gid]
		var unlocked: bool = SaveManager.is_glyph_unlocked(gid)
		var equipped: bool = unlocked and active_g == gid
		var cost: int = int(gdef.get("cost", 1))
		var gc := _card(UIKit.C_ARCANE if equipped else (UIKit.C_GOLD if unlocked else UIKit.C_BORDER))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		gc.add_child(row)
		row.add_child(UIKit.icon_medallion(UIKit.ui_tex("icons/icon_shield.png"), 30, UIKit.C_ARCANE if equipped else UIKit.C_BRASS, 5))
		var gvb := VBoxContainer.new()
		gvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gvb.add_theme_constant_override("separation", 1)
		gvb.add_child(UIKit.label(String(gdef["title"]), 15, UIKit.C_ARCANE.lightened(0.2) if equipped else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
		var dl := UIKit.label(String(gdef["desc"]), 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gvb.add_child(dl)
		row.add_child(gvb)
		var btn_s: String = "ATIVO" if equipped else ("Equipar" if unlocked else "✦ %d" % cost)
		var b := UIKit.button(btn_s, 14, 112)
		b.disabled = equipped or (not unlocked and relics_n < cost)
		b.pressed.connect(func():
			if unlocked:
				SaveManager.equip_glyph(gid)
			else:
				SaveManager.unlock_glyph(gid)
			AudioManager.play("purchase", 0.85, 0.0)
			tavern.call("_rebuild_station_panel")
		)
		row.add_child(b)
		box.add_child(gc)
	_add_close_button(tavern, box)


static func _build_caravan_panel(tavern: Node, box: VBoxContainer) -> void:
	box.add_child(UIKit.label("Mercado de Caravana", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var runs_done: int = SaveManager.get_value("runs")
	var next_rot: int = 3 - (runs_done % 3)
	var gold_now: int = SaveManager.get_value("gold")
	var c_head := HBoxContainer.new()
	c_head.alignment = BoxContainer.ALIGNMENT_CENTER
	c_head.add_theme_constant_override("separation", 10)
	c_head.add_child(UIKit.label("Estoque rotativo (muda em %d run(s))." % next_rot, 14, UIKit.C_MUTED))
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
		var ap := _card(UIKit.C_GOOD, Color(0.095, 0.145, 0.080, 0.95))
		ap.add_child(UIKit.label("✓ Preparado para a próxima run: %s" % active_title, 14, UIKit.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER, 2))
		box.add_child(ap)
	for item in offers:
		var iid: String = String(item["id"])
		var cost: int = int(item["cost"])
		var is_act: bool = (iid == active_c)
		var can_buy: bool = (not is_act) and gold_now >= cost
		var ic := _card(UIKit.C_GOOD if is_act else (UIKit.C_BRASS if can_buy else UIKit.C_BORDER))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		ic.add_child(row)
		row.add_child(UIKit.icon_medallion(UIKit.ui_tex("icons/icon_gold.png"), 30, UIKit.C_GOLD if can_buy else UIKit.C_BORDER, 5))
		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_theme_constant_override("separation", 1)
		ivb.add_child(UIKit.label(String(item["title"]), 14, UIKit.C_GOOD if is_act else UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2))
		ivb.add_child(UIKit.label(String(item["desc"]), 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 0))
		row.add_child(ivb)
		var b := UIKit.button("Ativo" if is_act else "%d Ouro" % cost, 14, 114)
		b.disabled = not can_buy
		b.pressed.connect(func():
			if SaveManager.buy_caravan_item(iid, cost):
				AudioManager.play("purchase", 0.9, 0.0)
				BurstFX.spawn(tavern.world, tavern._caravan.global_position + Vector2(0, -32), Color(0.55, 0.95, 0.72), 80.0, 16, true, 0.45)
				tavern.call("_rebuild_station_panel")
		)
		row.add_child(b)
		box.add_child(ic)
	_add_close_button(tavern, box)


static func _build_renovation_panel(tavern: Node, box: VBoxContainer) -> void:
	# Smoke invariant: box DEVE conter >= 5 filhos diretos!
	var cur_lvl: int = SaveManager.get_tavern_level()
	var tdef: Dictionary = SaveManager.get_tavern_tier_def(cur_lvl)
	box.add_child(UIKit.label("Reforma da Taverna", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 10)
	sub_row.add_child(UIKit.progress_pips(cur_lvl, SaveManager.MAX_TAVERN_LEVEL, UIKit.C_GOLD))
	sub_row.add_child(UIKit.label("Nível %d / %d — %s" % [cur_lvl, SaveManager.MAX_TAVERN_LEVEL, String(tdef.get("name", ""))], 16, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 2))
	box.add_child(sub_row)

	for lv in range(1, SaveManager.MAX_TAVERN_LEVEL + 1):
		var d: Dictionary = SaveManager.get_tavern_tier_def(lv)
		var is_cur: bool = lv == cur_lvl
		var is_done: bool = lv < cur_lvl
		var state_tag: String = "ATIVO" if is_cur else ("CONCLUÍDO" if is_done else "BLOQUEADO")
		var col: Color = UIKit.C_GOLD if is_cur else (UIKit.C_GOOD if is_done else UIKit.C_MUTED)
		var tc := _card(UIKit.C_GOLD if is_cur else (UIKit.C_GOOD if is_done else UIKit.C_BORDER))
		var line := UIKit.label("Nv %d · %s  [%s] — %s" % [lv, String(d.get("name", "")), state_tag, String(d.get("desc", ""))], 13, col, HORIZONTAL_ALIGNMENT_LEFT, 1)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(468, 0)
		tc.add_child(line)
		box.add_child(tc)

	var cost: Dictionary = SaveManager.get_tavern_upgrade_cost()
	if not cost.is_empty():
		var bal := HBoxContainer.new()
		bal.alignment = BoxContainer.ALIGNMENT_CENTER
		bal.add_theme_constant_override("separation", 8)
		var g_have: int = SaveManager.get_value("gold")
		var s_have: int = SaveManager.get_value("scrap")
		bal.add_child(_cost_chip("gold", "Ouro: %d / %d" % [g_have, int(cost.get("gold", 0))], g_have >= int(cost.get("gold", 0))))
		bal.add_child(_cost_chip("shield", "Sucata: %d / %d" % [s_have, int(cost.get("scrap", 0))], s_have >= int(cost.get("scrap", 0))))
		box.add_child(bal)

	var btn := UIKit.button("", 17, 360)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if cost.is_empty():
		btn.text = "Taverna no Nível Máximo (Elite)"
		btn.disabled = true
	else:
		btn.text = "Reformar: Nv %d → Nv %d (%d Ouro · %d Sucata)" % [cur_lvl, cur_lvl + 1, int(cost.get("gold", 0)), int(cost.get("scrap", 0))]
		btn.disabled = not SaveManager.can_afford(cost)
		if btn.disabled:
			box.add_child(UIKit.label("Faltam recursos — conquiste Ouro e Sucata na Dungeon.", 13, UIKit.C_RED, HORIZONTAL_ALIGNMENT_CENTER, 0))
	btn.pressed.connect(func(): tavern.call("_on_renovate_tavern"))
	box.add_child(btn)
	_add_close_button(tavern, box)
	if not btn.disabled:
		UIKit.safe_focus(btn)


static func _build_door_panel(tavern: Node, box: VBoxContainer) -> void:
	# Smoke invariant: o Button cujo texto começa com "Dificuldade:" DEVE ser filho direto de box!
	box.add_child(UIKit.label("Partir para a Dungeon", 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6))
	box.add_child(UIKit.label("Mapa atual: Cripta Sombria (Dungeon Base) · Escolha dificuldade e formato:", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0))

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
	b_diff.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	b_demo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_demo.pressed.connect(func(): tavern.call("enter_dungeon_now", "demo"))
	box.add_child(b_demo)
	var b_short := UIKit.button("Run Curta 5:30 (1 Chefe · Treino rápido)", 17, 430)
	b_short.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_short.pressed.connect(func(): tavern.call("enter_dungeon_now", "short"))
	box.add_child(b_short)
	var b_endless := UIKit.button("Modo Infinito (Chefes sem fim · Escalando)", 17, 430)
	b_endless.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_endless.pressed.connect(func(): tavern.call("enter_dungeon_now", "endless"))
	box.add_child(b_endless)
	_add_close_button(tavern, box, "Cancelar [Esc]")
	UIKit.safe_focus(b_demo)
